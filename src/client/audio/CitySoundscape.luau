--!strict
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Replicated = game:GetService("ReplicatedStorage")
local Collection = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local Rules = require(Replicated.Shared.audio.SoundscapeRules)
local Audio = require(script.Parent.AudioController)
local Profiles = require(script.Parent.SoundscapeProfiles)
local Footsteps = require(script.Parent.SurfaceFootsteps)
local Room = require(script.Parent.RoomSoundscape)
local Layout = require(script.Parent.Parent.ui.HUDLayout)
local ModalState = require(script.Parent.Parent.ui.ModalState)
local Text = require(Replicated.Shared.localization.Text)
local Theme = require(script.Parent.Parent.ui.Theme)
local City = {}
local function nearest(part: BasePart, location: Vector3): Vector3
	local localPoint = part.CFrame:PointToObjectSpace(location)
	local half = part.Size / 2
	return part.CFrame:PointToWorldSpace(
		Vector3.new(
			math.clamp(localPoint.X, -half.X, half.X),
			0,
			math.clamp(localPoint.Z, -half.Z, half.Z)
		)
	)
end
local function lampClick(at: Vector3)
	local best: BasePart? = nil
	local distance = 38
	for _, item in Collection:GetTagged("SamaraStreetlight") do
		if item:IsA("BasePart") and item:IsDescendantOf(workspace) then
			local d = (item.Position - at).Magnitude
			if d < distance then
				best, distance = item, d
			end
		end
	end
	if best then
		Audio.play("LampClick", best, 0.62)
	end
end

function City.start(): () -> ()
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui")
	local random = Random.new()
	local conns: { RBXScriptConnection } = {}
	local root: Instance? = nil
	local zones: { BasePart } = {}
	local sources: { BasePart } = {}
	local clockSpec: string? = nil
	local startingHour, length, epoch = 0, 0, 0
	local indoors: string? = nil
	local night: boolean? = nil
	local state: { [string]: number } = {}
	local location: { [string]: Vector3 } = {}
	local target: { [string]: number } = {}
	local nearby: { [string]: BasePart } = {}
	local distances: { [string]: number } = {}
	local sourceOwners: { [string]: any } = {}
	local zoneOwners: { [string]: any } = {}
	local cricket = {}
	local signal: RBXScriptConnection? = nil
	local doors: RBXScriptConnection? = nil
	local boardGui: ScreenGui? = nil
	local boardText: TextLabel? = nil
	local boardCaption = ""
	local hideBoard, nextBoard, nextFlag, nextDetail = 0, 0, 0, 0
	local lastType: string? = nil
	local function announce(at: BasePart, text: string)
		local cam = workspace.CurrentCamera
		if text == "" or not cam or (cam.CFrame.Position - at.Position).Magnitude > 85 then
			return
		end
		Audio.play("BoardChime", at, 0.80)
		if not boardGui then
			local overlay = Instance.new("ScreenGui")
			overlay.Name, overlay.ResetOnSpawn, overlay.DisplayOrder =
				"StationAnnouncement", false, 3
			overlay.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
			local t = Instance.new("TextLabel")
			t.Name, t.AnchorPoint = "Timetable", Vector2.new(0.5, 0)
			t.Size, t.TextSize, t.FontFace = UDim2.fromOffset(264, 66), 14, Theme.Fonts.Strong
			t.BackgroundColor3, t.TextColor3, t.BackgroundTransparency =
				Color3.fromRGB(33, 49, 53), Color3.fromRGB(232, 230, 197), 0.1
			t.BorderSizePixel, t.TextWrapped, t.Parent = 0, true, overlay
			local corner = Instance.new("UICorner")
			corner.CornerRadius, corner.Parent = UDim.new(0, 8), t
			overlay.Parent = gui
			boardGui, boardText = overlay, t
		end
		if boardText and boardGui then
			boardCaption = text
			boardText.Text = Text.display(boardCaption)
		end
		hideBoard = os.clock() + 5
	end
	local room = Room.new(random, announce)
	local function clearOutdoor()
		for _, owner in zoneOwners do
			Audio.stop(owner)
		end
		for _, owner in sourceOwners do
			Audio.stop(owner)
		end
		Audio.stop(cricket)
		table.clear(state)
		table.clear(location)
		lastType = nil
	end
	local function loadLayout(layout: Instance?)
		clearOutdoor()
		if signal then
			signal:Disconnect()
			signal = nil
		end
		root, clockSpec, night = layout, nil, nil
		table.clear(zones)
		table.clear(sources)
		if not layout then
			return
		end
		local z, s = layout:FindFirstChild("Zones"), layout:FindFirstChild("Sources")
		if z then
			for _, p in z:GetChildren() do
				if p:IsA("BasePart") and (Profiles.Zones :: any)[p.Name] then
					table.insert(zones, p)
				end
			end
		end
		if s then
			for _, p in s:GetChildren() do
				if not p:IsA("BasePart") then
					continue
				end
				table.insert(sources, p)
				if p.Name == "ImpoundGate" then
					signal = p:GetAttributeChangedSignal("OpenedAt"):Connect(function()
						local stamp = p:GetAttribute("OpenedAt")
						if
							typeof(stamp) == "number"
							and math.abs(workspace:GetServerTimeNow() - stamp) < 2
						then
							Audio.play("GateMotor", p)
						end
					end)
				end
			end
		end
	end
	local function bindDoor(event: Instance)
		if doors or event.Name ~= "InteriorTransition" or not event:IsA("RemoteEvent") then
			return
		end
		local previous: string? = nil
		doors = event.OnClientEvent:Connect(
			function(stage: string, _token: number, arrived: CFrame?, exitFocus: Vector3?)
				if stage == "Fade" then
					previous = player:GetAttribute("InteriorId")
				elseif stage == "Reveal" and arrived then
					local id = previous or player:GetAttribute("InteriorId")
					local key = if id and (Profiles.ShopDoors :: any)[id]
						then "ShopDoor"
						else "RoomDoor"
					local source = exitFocus or arrived.Position
					-- The visual Reveal listener restores the camera in this same event. Wait for the
					-- destination to become the listener before the spatial pool checks its distance.
					task.defer(function()
						for _ = 1, 12 do
							local camera = workspace.CurrentCamera
							if camera and (camera.CFrame.Position - source).Magnitude < 32 then
								Audio.play(key, source, 0.83, random:NextNumber(0.97, 1.04))
								return
							end
							Run.RenderStepped:Wait()
						end
					end)
				end
			end
		)
	end
	local existing = Replicated:FindFirstChild("InteriorTransition")
	if existing then
		bindDoor(existing)
	end
	table.insert(conns, Replicated.ChildAdded:Connect(bindDoor))
	local tickAt = 0
	local stopSteps = Footsteps.start()
	table.insert(
		conns,
		Run.Heartbeat:Connect(function(dt)
			tickAt += dt
			if tickAt < 0.24 then
				return
			end
			local elapsed = math.min(tickAt, 1)
			tickAt = 0
			local city = workspace:FindFirstChild("City")
			local audio = city and city:FindFirstChild("Audio")
			local layout = audio and (audio:FindFirstChild("Soundscape") or audio)
			if root ~= layout then
				loadLayout(layout)
			end
			if not layout then
				return
			end
			local now = os.clock()
			if boardGui and boardText then
				boardGui.Enabled = now < hideBoard
					and not ModalState.blocked(gui)
					and gui:GetAttribute("DrivingActive") ~= true
				if boardGui.Enabled then
					local size = boardGui.AbsoluteSize
					local l = Layout.measure(
						size.X,
						size.Y,
						game:GetService("UserInputService").TouchEnabled
					)
					local top = if l.portrait
						then l.mapY + l.mapSize + l.gap
						else l.questY + l.questH + l.gap
					boardText.Position = UDim2.new(0.5, 0, 0, top)
					boardText.Text = Text.display(boardCaption)
				end
			end
			local intro = gui:GetAttribute("ArrivalActive") == true
			local spec = layout:GetAttribute("DayClock")
			if typeof(spec) == "string" and spec ~= clockSpec then
				local fields = string.split(spec, ",")
				startingHour, length, epoch =
					tonumber(fields[1]) or Lighting.ClockTime,
					tonumber(fields[2]) or 0,
					tonumber(fields[3]) or 0
				clockSpec = spec
			end
			if clockSpec and not intro then
				Lighting.ClockTime =
					Rules.hour(startingHour, length, epoch, workspace:GetServerTimeNow())
			end
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local hour, at = Lighting.ClockTime, cam.CFrame.Position
			local day = Rules.daylight(hour)
			local id = if player:GetAttribute("RoadDetained") == true
				then "Detention"
				else player:GetAttribute("InteriorId")
			if id ~= indoors then
				room.reset()
				clearOutdoor()
				if boardGui then
					boardGui.Enabled = false
				end
				Audio.setInterior(id ~= nil)
				indoors = id
			end
			local isNight = hour >= 18 or hour < 6
			if not intro and not id and night == false and isNight then
				lampClick(at)
			end
			night = if intro then nil else isNight
			if id then
				room.update(id, now, day)
				return
			end
			table.clear(target)
			local bestType: string? = nil
			local total, bestScore = 0, 0
			for _, p in zones do
				local kind = p.Name
				local closest = nearest(p, at)
				local weight = Rules.falloff(
					(at - closest).Magnitude,
					(Profiles.Zones :: any)[kind].reach
				) * (Profiles.Priority :: any)[kind]
				if weight > (target[kind] or 0) then
					target[kind], location[kind] = weight, closest
				end
			end
			for kind, amount in target do
				total += amount
				if amount > bestScore then
					bestType, bestScore = kind, amount
				end
			end
			for kind, p in Profiles.Zones :: any do
				local weight = (target[kind] or 0) / math.max(1, total)
				local daytime = if kind == "River" or kind == "Private"
					then 0.68 + day * 0.32
					else 0.20 + 0.8 * day
				if kind == "Residential" then
					daytime = day
				end
				local value = (state[kind] or 0)
					+ (weight * daytime - (state[kind] or 0)) * (1 - math.exp(-elapsed / 1.25))
				state[kind] = value
				local owner = zoneOwners[kind]
				if value > 0.018 and location[kind] then
					if not owner then
						owner = {}
						zoneOwners[kind] = owner
					end
					-- Keep a subtle directional bed at the edge of a large zone; the shoreline stays at the water.
					local source = location[kind]
					if kind ~= "River" then
						source = at + (source - at) * 0.12 + Vector3.new(3, 1, -4)
					end
					Audio.loop(owner, p.bed, source, value * p.gain, 1)
				elseif owner then
					Audio.stop(owner)
				end
			end
			local quiet = math.max(
				target.Private or 0,
				target.Residential or 0,
				(target.River or 0) * 0.56,
				(target.Center or 0) * 0.2
			)
			Audio.loop(
				cricket,
				"NightCrickets",
				at + Vector3.new(-7, 0, 5),
				math.min(1, quiet) * (1 - day) * 0.8
			)
			if bestType ~= lastType then
				lastType = bestType
				nextDetail = now + random:NextNumber(3, 8)
			end
			if bestType and bestScore > 0.12 and now >= nextDetail then
				nextDetail = now + random:NextNumber(12, 24)
				local options = (Profiles.Zones :: any)[bestType].details
				local key = options[random:NextInteger(1, #options)]
				if Rules.dayDetail(key, hour) then
					local theta, radius =
						random:NextNumber(0, math.pi * 2), random:NextNumber(12, 24)
					local pos = at
						+ Vector3.new(math.cos(theta) * radius, 0, math.sin(theta) * radius)
					Audio.play(key, pos, random:NextNumber(0.5, 0.8), random:NextNumber(0.92, 1.06))
				end
			end
			table.clear(nearby)
			table.clear(distances)
			local board: BasePart? = nil
			for _, p in sources do
				local k, d = p.Name, (p.Position - at).Magnitude
				if k == "StationBoard" then
					if d < 70 then
						board = p
					end
				elseif k == "Awning" then
					if d < 43 and now >= nextFlag then
						nextFlag = now + random:NextNumber(14, 29)
						Audio.play("FabricFlap", p, 0.63, random:NextNumber(0.94, 1.04))
					end
				elseif k ~= "ImpoundGate" and d < 90 and d < (distances[k] or math.huge) then
					nearby[k], distances[k] = p, d
				end
			end
			for key, _ in sourceOwners do
				if not nearby[key] then
					Audio.stop(sourceOwners[key])
				end
			end
			for key, p in nearby do
				if not sourceOwners[key] then
					sourceOwners[key] = {}
				end
				Audio.loop(sourceOwners[key], key, p, if key == "FountainWater" then 1.05 else 0.66)
			end
			if board and not intro and now >= nextBoard then
				nextBoard = now + 67
				local text = board:GetAttribute("Caption")
				if typeof(text) == "string" then
					announce(board, text)
				end
			end
		end)
	)
	return function()
		for _, c in conns do
			c:Disconnect()
		end
		if doors then
			doors:Disconnect()
		end
		if signal then
			signal:Disconnect()
		end
		if boardGui then
			boardGui:Destroy()
		end
		stopSteps()
		room.reset()
		clearOutdoor()
		Audio.setInterior(false)
	end
end
return table.freeze(City)
