--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Calendar = require(Replicated.Shared.world.WeekendCalendar)
local Text = require(Replicated.Shared.localization.Text)
local Collection = game:GetService("CollectionService")
local Activities = {}
local palette =
	{ Color3.fromRGB(218, 132, 74), Color3.fromRGB(114, 162, 121), Color3.fromRGB(229, 187, 84) }
local function part(
	parent: Instance,
	name: string,
	pos: Vector3,
	size: Vector3,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = name, true, false, false, false
	p.Size, p.Position, p.Color, p.Material = size, pos, color, Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end
local function board(parent: Instance, base: Vector3)
	local m = Instance.new("Model")
	m.Name, m.Parent = "CityEventsBoard", parent
	for _, x in { -4.5, 4.5 } do
		part(
			m,
			"Post",
			base + Vector3.new(x, 3, 0),
			Vector3.new(0.35, 6, 0.35),
			Color3.fromRGB(62, 78, 76)
		)
	end
	local face = part(
		m,
		"Schedule",
		base + Vector3.new(0, 5.7, 0),
		Vector3.new(10.8, 4.5, 0.28),
		Color3.fromRGB(25, 52, 53)
	)
	Collection:AddTag(face, "SamaraEventBoard")
end
local function station(city: any): Vector3?
	local r = city.registry
	return r and r.Spawn
end
local function surface(pos: Vector3): Vector3
	local hit = workspace:Raycast(pos + Vector3.yAxis * 6, -Vector3.yAxis * 28)
	return if hit and hit.Normal.Y > 0.75 then hit.Position else pos
end
-- Place the clean-up along the outward side of the actual dormitory door.
-- A fixed world-space offset can put all three objects inside the facade collider.
local function cleanupPoints(door: BasePart): { Vector3 }
	local ground = RaycastParams.new()
	ground.RespectCanCollide = true
	local space = OverlapParams.new()
	space.RespectCanCollide = true
	local points = {}
	for _, along in { -16, 0, 16 } do
		for _, outward in { 8, 6, 10, 12 } do
			local near = door.CFrame:PointToWorldSpace(Vector3.new(along, 0, -outward))
			local hit = workspace:Raycast(near + Vector3.yAxis * 5, -Vector3.yAxis * 16, ground)
			if not hit or hit.Normal.Y < 0.75 or math.abs(hit.Position.Y - door.Position.Y) > 5 then
				continue
			end
			local clear = workspace:GetPartBoundsInBox(
				CFrame.new(hit.Position + Vector3.yAxis * 3),
				Vector3.new(3, 5, 3),
				space
			)
			if #clear == 0 then
				table.insert(points, hit.Position)
				break
			end
		end
	end
	return points
end
local function positions(city: any, id: string, spawn: Vector3): { Vector3 }
	if id == "Clean" then
		local root = workspace:FindFirstChild("City")
		local doors = root and root:FindFirstChild("Doors")
		for _, door in if doors then doors:GetDescendants() else {} do
			if door:IsA("BasePart") and door:GetAttribute("InteriorId") == "Dormitory" then
				local points = cleanupPoints(door)
				if #points == 3 then
					return points
				end
			end
		end
	end
	local anchor = spawn
	if id == "Night" then
		local out = {}
		local route = city.taxi and city.taxi.Destinations
		for _, p in route or {} do
			if
				typeof(p.Position) == "Vector3"
				and (#out == 0 or (out[#out] - p.Position).Magnitude > 100)
			then
				table.insert(out, surface(p.Position))
			end
			if #out == 3 then
				break
			end
		end
		return out
	end
	return {
		surface(anchor + Vector3.new(12, 0, 9)),
		surface(anchor + Vector3.new(24, 0, 13)),
		surface(anchor + Vector3.new(35, 0, 8)),
	}
end
local function item(parent: Instance, id: string, i: number, base: Vector3): BasePart
	local dark = Color3.fromRGB(104, 83, 65)
	local name = id .. i
	if id == "Fair" then
		local top = part(parent, name, base + Vector3.yAxis * 2.1, Vector3.new(6, 0.32, 3), dark)
		for _, x in { -2.5, 2.5 } do
			part(
				parent,
				"Upright",
				base + Vector3.new(x, 2.6, 0),
				Vector3.new(0.18, 5.2, 0.22),
				dark
			)
		end
		part(parent, "Canopy", base + Vector3.yAxis * 5.2, Vector3.new(6.8, 0.35, 3.8), palette[i])
		local count = math.random(2, 5)
		top:SetAttribute("ProduceCount", count)
		for x = 1, count do
			local fruit = part(
				parent,
				"Produce",
				base + Vector3.new((x - (count + 1) / 2) * 1.01, 2.55, 0),
				Vector3.new(0.8, 0.65, 0.75),
				palette[i]
			)
			fruit.Shape = Enum.PartType.Ball
		end
		return top
	elseif id == "Clean" then
		local p = part(
			parent,
			name,
			base + Vector3.yAxis * 0.4,
			Vector3.new(1.45, 0.75, 0.85),
			palette[i]
		)
		p.CFrame *= CFrame.Angles(0, math.rad(28 * i), 0.2)
		part(
			parent,
			"RecycleStripe",
			p.Position + Vector3.yAxis * 0.34,
			Vector3.new(0.46, 0.09, 0.75),
			Color3.fromRGB(231, 236, 215)
		)
		return p
	else
		local p =
			part(parent, name, base + Vector3.yAxis * 0.16, Vector3.new(8, 0.10, 2), palette[i])
		p.Material = Enum.Material.Neon
		return p
	end
end
function Activities.start(city: any, profiles: any, publish: any)
	local spawn = station(city)
	if not city.manual or not spawn then
		return
	end
	local fair = Instance.new("RemoteEvent")
	fair.Name, fair.Parent = "FairBasket", Replicated
	local opportunities: { [Player]: { submit: (number) -> (), token: string, expires: number } } =
		{}
	fair.OnServerEvent:Connect(function(player, token, quantity)
		local entry = opportunities[player]
		if
			not entry
			or token ~= entry.token
			or os.clock() >= entry.expires
			or typeof(quantity) ~= "number"
			or quantity % 1 ~= 0
			or quantity < 2
			or quantity > 5
		then
			return
		end
		opportunities[player] = nil
		entry.submit(quantity)
	end)
	local root = Instance.new("Folder")
	root.Name, root.Parent = "WeekendActivities", city.model
	board(root, surface(spawn + Vector3.new(34, 0, -9)))
	local rooms = workspace:FindFirstChild("Interiors")
	local waitingRoom = rooms and rooms:FindFirstChild("Station")
	local origin = waitingRoom and waitingRoom:FindFirstChild("Origin")
	if origin and origin:IsA("BasePart") then
		-- Inside the entrance, alongside the waiting-room wall and clear of the exit plaque.
		local plaque = part(
			waitingRoom,
			"WeekendDepartures",
			Vector3.zero,
			Vector3.new(10.8, 4.5, 0.21),
			Color3.fromRGB(25, 52, 53)
		)
		plaque.CFrame = origin.CFrame * CFrame.new(-11, 7.1, 17.28)
		Collection:AddTag(plaque, "SamaraEventBoard")
	end
	local art: Folder? = nil
	local lastKey = ""
	local done: { [Player]: number } = {}
	local busy: { [Player]: boolean } = {}
	local function tick()
		local event, phase = Calendar.state(Calendar.now())
		local key = tostring(event.start) .. phase
		if key == lastKey then
			return
		end
		lastKey = key
		if art then
			art:Destroy()
			art = nil
		end
		table.clear(done)
		table.clear(opportunities)
		for _, player in Players:GetPlayers() do
			player:SetAttribute("WeekendSteps", nil)
		end
		for i = 1, 3 do
			root:SetAttribute("Stop" .. i, nil)
		end
		root:SetAttribute("EventId", event.id)
		root:SetAttribute("EventStart", event.start)
		root:SetAttribute("Phase", phase)
		if phase ~= "Active" then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name, folder.Parent = "Active" .. event.id, root
		art = folder
		if event.id == "Race" or event.id == "NightTram" then
			local activity = if event.id == "Race"
				then require(script.Parent.WeekendRace)
				else require(script.Parent.NightTram)
			root:SetAttribute("Stop1", activity.start(folder, city, profiles, publish, event))
			return
		end
		local points = positions(city, event.id, spawn)
		if #points ~= 3 then
			return
		end
		if event.id == "Fair" then
			require(script.Parent.FairAttractions).start(folder, city, profiles, publish, event)
		end
		for i, where in points do
			local target = item(folder, event.id, i, where)
			root:SetAttribute("Stop" .. i, target.Position)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "EventCheckpoint"
			prompt:SetAttribute("WeekendStep", i)
			prompt.ActionText = Text.source(
				"PX."
					.. ({ Fair = "Market", Clean = "Clean", Night = "Night" })[event.id]
					.. "Action"
			)
			prompt.ObjectText = Text.source("PX." .. event.id) .. " · " .. i .. "/3"
			prompt.MaxActivationDistance = if event.id == "Night" then 17 else 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = target
			local function visit(player: Player, answer: number?)
				local now = Calendar.now()
				if
					now < event.start
					or now >= event.finish
					or art ~= folder
					or busy[player]
					or player:GetAttribute("InteriorId")
				then
					return
				end
				local c = player.Character
				local hrp = c and c:FindFirstChild("HumanoidRootPart")
				local human = c and c:FindFirstChildOfClass("Humanoid")
				if
					not hrp
					or not hrp:IsA("BasePart")
					or not human
					or human.Health <= 0
					or (hrp.Position - target.Position).Magnitude
						> prompt.MaxActivationDistance + 2
				then
					return
				end
				if
					event.id == "Night"
					and (
						not human.SeatPart
						or not human.SeatPart:IsA("VehicleSeat")
							and human.SeatPart.Name ~= "DriverSeat"
					)
				then
					publish(player, Text.source("PX.EventCar"))
					return
				end
				if i ~= (done[player] or 0) + 1 then
					publish(
						player,
						if i <= (done[player] or 0)
							then Text.source("PX.EventRepeat")
							else Text.format(
								"PX.EventOrder",
								{ count = (done[player] or 0) + 1 }
							)
					)
					return
				end
				if event.id == "Fair" then
					if answer == nil then
						local token = game:GetService("HttpService"):GenerateGUID(false)
						opportunities[player] = {
							token = token,
							expires = os.clock() + 45,
							submit = function(quantity)
								visit(player, quantity)
							end,
						}
						fair:FireClient(player, token, i)
						return
					end
					if answer ~= target:GetAttribute("ProduceCount") then
						publish(player, Text.source("PX.CountAgain"))
						return
					end
				end
				if i < 3 then
					done[player] = i
					player:SetAttribute("WeekendSteps", i)
					publish(player, Text.format("PX.EventStep", { count = i }))
					return
				end
				busy[player] = true
				local reward = 240
				local ok, reason = profiles:apply(
					player.UserId,
					"weekend:" .. event.start,
					function(data)
						if
							data.DailyQuests
							and (data.DailyQuests.LastCityEvent or 0) >= event.start
						then
							return true, "WeekendAlreadyPaid"
						end
						if data.Balance + reward > 1e9 then
							return false, "MoneyLimit"
						end
						if not data.DailyQuests then
							return false, "ProfileBusy"
						end
						data.DailyQuests.LastCityEvent = event.start
						data.Balance += reward
						return true, "WeekendCompleted"
					end
				)
				busy[player] = nil
				if ok and art == folder then
					done[player] = 3
					player:SetAttribute("WeekendSteps", 3)
					publish(
						player,
						if reason == "WeekendAlreadyPaid" or reason == "Replayed"
							then Text.source("PX.EventRepeat")
							else Text.format("PX.EventDone", { amount = Text.money(reward) })
					)
				end
			end
			prompt.Triggered:Connect(visit)
			if event.id == "Night" then
				task.spawn(function()
					while folder.Parent and Calendar.now() < event.finish do
						for _, p in Players:GetPlayers() do
							local c = p.Character
							local h = c and c:FindFirstChildOfClass("Humanoid")
							if
								(done[p] or 0) + 1 == i
								and h
								and h.SeatPart
								and (
									h.SeatPart:IsA("VehicleSeat")
									or h.SeatPart.Name == "DriverSeat"
								)
							then
								visit(p)
							end
						end
						task.wait(0.35)
					end
				end)
			end
		end
	end
	tick()
	task.spawn(function()
		while root.Parent do
			task.wait(5)
			if root.Parent then
				tick()
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		done[player], busy[player], opportunities[player] = nil, nil, nil
	end)
end
return Activities
