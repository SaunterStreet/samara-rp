--!strict
-- Local bounded light pool. Templates/props/NPCs are authored on the server.
local Run = game:GetService("RunService")
local Collection = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Life = {}
function Life.start(): () -> ()
	local stopScenic = require(script.Parent.ScenicResidents).start()
	local stopPostcards = require(script.Parent.PostcardSigns).start()
	local lights: { [BasePart]: PointLight } = {}
	local windows: { [BasePart]: { material: Enum.Material, color: Color3 } } = {}
	local nightState: boolean? = nil
	local function windowAdd(instance: Instance)
		if instance:IsA("BasePart") then
			windows[instance] = { material = instance.Material, color = instance.Color }
			nightState = nil
		end
	end
	local function windowRemove(instance: Instance)
		if instance:IsA("BasePart") then
			local original = windows[instance]
			if original then
				instance.Material, instance.Color = original.material, original.color
			end
			windows[instance] = nil
		end
	end
	local windowAdded = Collection:GetInstanceAddedSignal("SamaraArtWindow"):Connect(windowAdd)
	local windowRemoved = Collection:GetInstanceRemovedSignal("SamaraArtWindow")
		:Connect(windowRemove)
	for _, instance in Collection:GetTagged("SamaraArtWindow") do
		windowAdd(instance)
	end
	local function add(instance: Instance)
		if not instance:IsA("BasePart") or lights[instance] then
			return
		end
		local light = Instance.new("PointLight")
		light.Name, light.Range, light.Brightness = "LocalArtLight", 24, 1.2
		light.Color, light.Shadows, light.Enabled = Color3.fromRGB(255, 226, 188), false, false
		light.Parent = instance
		lights[instance] = light
	end
	local function remove(instance: Instance)
		if instance:IsA("BasePart") then
			local light = lights[instance]
			if light then
				light:Destroy()
				lights[instance] = nil
			end
		end
	end
	local added = Collection:GetInstanceAddedSignal("SamaraArtLamp"):Connect(add)
	local removed = Collection:GetInstanceRemovedSignal("SamaraArtLamp"):Connect(remove)
	for _, instance in Collection:GetTagged("SamaraArtLamp") do
		add(instance)
	end
	local elapsed = 0
	local update = Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.5 then
			return
		end
		elapsed = 0
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local night = Lighting.ClockTime < 7 or Lighting.ClockTime > 18
		if nightState ~= night then
			nightState = night
			for part, original in windows do
				part.Material = if night then Enum.Material.Neon else original.material
				part.Color = if night then Color3.fromRGB(255, 216, 150) else original.color
			end
		end
		for anchor, light in lights do
			light.Enabled = root ~= nil
				and root:IsA("BasePart")
				and (root.Position - anchor.Position).Magnitude < 90
				and (night or anchor:GetAttribute("IndoorLight") == true)
		end
	end)
	return function()
		stopScenic()
		stopPostcards()
		update:Disconnect()
		added:Disconnect()
		removed:Disconnect()
		windowAdded:Disconnect()
		windowRemoved:Disconnect()
		for part, original in windows do
			if part.Parent then
				part.Material, part.Color = original.material, original.color
			end
		end
		table.clear(windows)
		for _, light in lights do
			light:Destroy()
		end
		table.clear(lights)
	end
end
return Life
