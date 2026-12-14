--!strict
-- Only streamed, nearby fixtures need a light source. A server-wide clock
-- changes illumination without creating hundreds of replicated PointLights.
local Collection = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Run = game:GetService("RunService")
local FacadeLights = require(script.Parent.FacadeLights)
local TAG = "SamaraStreetlight"
local MAX_LIGHTS = 12
local RADIUS = 175

local StreetLights = {}
function StreetLights.start(): () -> ()
	local active: { [BasePart]: Instance } = {}
	local night = false
	local facades = FacadeLights.new()
	local daylightAmbient, daylightOutdoor = Lighting.Ambient, Lighting.OutdoorAmbient
	local exposure = Lighting.ExposureCompensation
	-- Keep painted signs legible between lamp pools. Ease the change through dusk.
	local function adaptSky()
		local hour = Lighting.ClockTime
		local blend = math.clamp(if hour >= 12 then (hour - 18) / 1.5 else (6.5 - hour) / 1.5, 0, 1)
		Lighting.Ambient = daylightAmbient:Lerp(Color3.fromRGB(108, 119, 143), blend)
		Lighting.OutdoorAmbient = daylightOutdoor:Lerp(Color3.fromRGB(135, 148, 171), blend)
		Lighting.ExposureCompensation = exposure + blend * 0.16
	end
	local function clear()
		facades.clear()
		for marker, light in active do
			light:Destroy()
			active[marker] = nil
		end
	end
	local function refresh()
		if not night then
			return
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		facades.refresh(camera.CFrame.Position)
		local nearby = {}
		for _, marker in Collection:GetTagged(TAG) do
			if marker:IsA("BasePart") and marker:IsDescendantOf(workspace) then
				local distance = (marker.Position - camera.CFrame.Position).Magnitude
				if distance <= RADIUS then
					table.insert(nearby, { marker = marker, distance = distance })
				end
			end
		end
		table.sort(nearby, function(a, b)
			return a.distance < b.distance
		end)
		local selected: { [BasePart]: boolean } = {}
		for i = 1, math.min(#nearby, MAX_LIGHTS) do
			selected[nearby[i].marker] = true
		end
		for marker, light in active do
			if not selected[marker] then
				light:Destroy()
				active[marker] = nil
			end
		end
		for marker in selected do
			if not active[marker] then
				local emission: PointLight | SpotLight
				local mount: Instance = marker
				if marker:GetAttribute("FacadeCutoff") then
					local lens = Instance.new("Attachment")
					lens.Name = "StreetlightDownwardLens"
					lens.CFrame = marker.CFrame.Rotation:Inverse()
					lens.Parent = marker
					local spot = Instance.new("SpotLight")
					spot.Face = Enum.NormalId.Bottom
					spot.Angle = 112
					emission, mount = spot, lens
				else
					emission = Instance.new("PointLight")
				end
				emission.Name = "StreetlightGlow"
				emission.Range, emission.Brightness = 53, 2.15
				emission.Color, emission.Shadows = Color3.fromRGB(255, 225, 176), false
				emission.Parent = mount
				active[marker] = if mount == marker then emission else mount
			end
		end
	end
	local function clockChanged()
		adaptSky()
		local afterDark = Lighting.ClockTime >= 18 or Lighting.ClockTime < 6
		if afterDark ~= night then
			night = afterDark
			if night then
				refresh()
			else
				clear()
			end
		end
	end
	clockChanged()
	local changed = Lighting:GetPropertyChangedSignal("ClockTime"):Connect(clockChanged)
	local removed = Collection:GetInstanceRemovedSignal(TAG):Connect(function(marker)
		local light = active[marker :: BasePart]
		if light then
			light:Destroy()
			active[marker :: BasePart] = nil
		end
	end)
	local elapsed = 0
	local tick = Run.Heartbeat:Connect(function(dt)
		if not night then
			return
		end
		elapsed += dt
		if elapsed >= 1 then
			elapsed = 0
			refresh()
		end
	end)
	return function()
		Lighting.Ambient, Lighting.OutdoorAmbient, Lighting.ExposureCompensation =
			daylightAmbient, daylightOutdoor, exposure
		changed:Disconnect()
		removed:Disconnect()
		tick:Disconnect()
		clear()
	end
end
return table.freeze(StreetLights)
