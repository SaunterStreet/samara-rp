--!strict

local Players = game:GetService("Players")
local Storage = game:GetService("ServerStorage")
local Replicated = game:GetService("ReplicatedStorage")
local Registry = require(Replicated.Shared.world.CityRegistry)
local Rules = require(script.Parent.InteriorRules)
local Art = require(script.Parent.InteriorArt)
local Text = require(Replicated.Shared.localization.Text)
local stationNames = require(Replicated.Shared.localization.FactoryStationNames)
local Service = {}
local Schema = require(Replicated.Shared.world.MarkerSchema)
local QuarterArt = require(script.Parent.QuarterInteriorArt)
local Furniture = require(script.Parent.InteriorFurniture)
local Dressing = require(script.Parent.InteriorDressing)
local Stairwell = require(Replicated.Shared.world.Stairwell)
local StairwellRoom = require(script.Parent.StairwellRoom)
local destinations = {
	Passport = "Station",
	Bank = "Bank",
	PhoneShop = "PhoneShop",
	Depot = "Pizzeria",
	CourierLoading = "Pizzeria",
	Factory = "Workshop",
}

local function prompt(part: BasePart, name: string, action: string, door: boolean?): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ActionText, p.KeyboardKeyCode = name, action, Enum.KeyCode.E
	p.MaxActivationDistance, p.RequiresLineOfSight, p.ClickablePrompt = Rules.Range, false, true
	if door then
		p:SetAttribute("InteriorDoor", true)
	end
	p.Parent = part
	return p
end

local function point(room: Model, name: string): BasePart
	local p = room:FindFirstChild(name, true)
	assert(p and p:IsA("BasePart"), room.Name .. "/" .. name)
	return p
end

function Service.start(city: any, changed: (Player) -> ())
	local templates = Storage:WaitForChild("Interiors")
	local phones = Storage:FindFirstChild("CivicPhoneModels")
	if city.manual and phones and not Replicated:FindFirstChild(phones.Name) then
		phones:Clone().Parent = Replicated
	end
	local container = Instance.new("Folder")
	container.Name, container.Parent = "Interiors", workspace
	local remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = "InteriorTransition", Replicated
	local rooms: { [string]: Model } = {}
	local ids = {}
	for _, template in templates:GetChildren() do
		if template:IsA("Model") and (Schema.Rooms :: any)[template.Name] then
			table.insert(ids, template.Name)
		end
	end
	table.sort(ids)
	for i, id in ids do
		local room = templates[id]:Clone() :: Model
		room.PrimaryPart = point(room, "Origin")
		if room:FindFirstChild("QuarterInterior") then
			QuarterArt.apply(room, city.palette or workspace:FindFirstChild("Palette"))
		else
			Art.apply(room, Storage:FindFirstChild("InteriorArt"))
		end
		Furniture.apply(room)
		Dressing.apply(room)
		room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		room:PivotTo(
			CFrame.new(
				(i - 1) * 1024,
				math.max(-500, workspace.FallenPartsDestroyHeight + 32),
				4096
			)
		)
		room.Parent = container
		rooms[id] = room
	end
	-- Every apartment porch opens into one shared, code-built stairwell; flats are behind
	-- numbered doors upstairs, so a courier climbs to the right door like a real one.
	do
		local stairwell = StairwellRoom.build()
		stairwell.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		stairwell:PivotTo(
			CFrame.new(#ids * 1024, math.max(-500, workspace.FallenPartsDestroyHeight + 32), 4096)
		)
		stairwell.Parent = container
		rooms[Stairwell.RoomId] = stairwell
	end
	-- Porch doors keep their original apartment id (used by housing); the stairwell
	-- is where they physically lead.
	local function roomFor(door: Instance): string?
		local id = Registry.interiorId(door)
		if id and Stairwell.porch(door.Name) and id:match("^Apartment") then
			return Stairwell.RoomId
		end
		return id
	end
	-- Storeys of the building behind a porch door, from its roof height.
	local storeyCache: { [Instance]: number } = {}
	local function storeys(door: BasePart): number
		local cached = storeyCache[door]
		if cached then
			return cached
		end
		local look = door.CFrame.LookVector * Vector3.new(1, 0, 1)
		local height: number? = nil
		if look.Magnitude > 0.01 then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { container }
			local from = door.Position - look.Unit * 8 + Vector3.new(0, 150, 0)
			local hit = workspace:Raycast(from, Vector3.new(0, -160, 0), params)
			height = if hit then hit.Position.Y - door.Position.Y else nil
		end
		local floors = Stairwell.floors(height, Registry.interiorId(door))
		storeyCache[door] = floors
		return floors
	end

	local current: { [Player]: BasePart } = {}
	local roomOf: { [Player]: string } = {}
	local active: { [Player]: number } = {}
	local ready: { [Player]: number } = {}
	local savedOutside: { [Player]: CFrame } = {}
	local interaction = Instance.new("RemoteEvent")
	interaction.Name, interaction.Parent = "InteriorInteraction", Replicated
	local lastIntent: { [Player]: number } = {}
	local sequence = 0
	local faded: { [Player]: number } = {}
	remote.OnServerEvent:Connect(function(player, id)
		if typeof(id) == "number" and active[player] == id then
			faded[player] = id
		end
	end)
	local function clear(player: Player)
		current[player], roomOf[player], active[player], ready[player] = nil, nil, nil, nil
		savedOutside[player] = nil
		faded[player] = nil
		player:SetAttribute("InteriorId", nil)
		player:SetAttribute("InteriorEntrancePosition", nil)
		player:SetAttribute("InteriorExitPosition", nil)
		player:SetAttribute("StairwellPorch", nil)
		player:SetAttribute("StairwellHouse", nil)
		player:SetAttribute("StairwellFloors", nil)
		lastIntent[player] = nil
	end
	city.leaveForDrive = function(player: Player): CFrame?
		if roomOf[player] ~= "Dealer" then
			return nil
		end
		local door = current[player]
		local outside = if door and door:IsDescendantOf(workspace)
			then door.CFrame
			else savedOutside[player]
		clear(player)
		return outside
	end
	local function watch(player: Player)
		player.CharacterRemoving:Connect(function()
			clear(player)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(clear)
	for _, p in Players:GetPlayers() do
		watch(p)
	end

	local function move(
		player: Player,
		source: BasePart,
		id: string,
		exiting: boolean,
		menuExit: boolean?
	)
		if player:GetAttribute("RoadDetained") == true then
			return
		end
		local character = player.Character
		local human = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if not character or not human or not root or not root:IsA("BasePart") or active[player] then
			return
		end
		local outdoor = Rules.door(exiting, source, current[player])
		if not outdoor then
			return
		end
		local function valid(): boolean
			local cityRoot = workspace:FindFirstChild("City")
			local distance = (root.Position - source.Position).Magnitude
			if menuExit and exiting then
				-- A menu exit is allowed anywhere in this player's current room.
				local bounds, size = rooms[id]:GetBoundingBox()
				local relative = bounds:PointToObjectSpace(root.Position):Abs()
				if
					relative.X <= size.X / 2 + 5
					and relative.Y <= size.Y / 2 + 8
					and relative.Z <= size.Z / 2 + 5
				then
					distance = 0
				end
			end
			return player:GetAttribute("RoadDetained") ~= true
				and player.Character == character
				and human.Parent == character
				and root.Parent == character
				and cityRoot ~= nil
				and (exiting or (outdoor:IsDescendantOf(cityRoot) and roomFor(outdoor) == id))
				and source:IsDescendantOf(workspace)
				and Rules.route(roomOf[player], id, exiting)
				and Rules.allowed(
					os.clock(),
					ready[player] or 0,
					distance,
					human.Sit or human.SeatPart ~= nil,
					human.Health > 0
				)
		end
		if not valid() then
			return
		end
		local function destination(): CFrame
			if not exiting then
				local spawn = point(rooms[id], "SpawnIn")
				local target = point(rooms[id], "Exit").Position
				-- Face into the room (away from the door the player just used).
				local direction = (spawn.Position - target) * Vector3.new(1, 0, 1)
				return if direction.Magnitude > 0.05
					then CFrame.lookAt(spawn.Position, spawn.Position + direction)
					else spawn.CFrame
			end
			local observed = if outdoor:IsDescendantOf(workspace)
					and roomFor(outdoor) == id
				then outdoor.CFrame
				else savedOutside[player]
			local look = observed.LookVector * Vector3.new(1, 0, 1)
			if look.Magnitude < 0.01 then
				look = Vector3.zAxis
			end
			local dx, dy, dz = Rules.outsideOffset(look.X, look.Z)
			local pos = observed.Position + Vector3.new(dx, dy, dz)
			return CFrame.lookAt(pos, pos + look.Unit)
		end
		sequence += 1
		local token = sequence
		active[player] = token
		remote:FireClient(player, "Fade", token)
		local began = os.clock()
		local arrived: CFrame? = nil
		local exitFocus: Vector3? = nil
		local ok, issue = pcall(function()
			if workspace.StreamingEnabled then
				player:RequestStreamAroundAsync(destination().Position, 5)
			end
			while
				active[player] == token
				and (faded[player] ~= token or os.clock() - began < 0.3)
				and os.clock() - began < 7
			do
				task.wait(0.04)
			end
			if
				not Rules.mayMove(active[player], faded[player], token, os.clock() - began)
				or not valid()
			then
				return
			end
			local dest = destination()
			character:PivotTo(dest * root.CFrame:ToObjectSpace(character:GetPivot()))
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
			savedOutside[player] = if exiting then nil else outdoor.CFrame
			arrived = dest
			exitFocus = if exiting then nil else point(rooms[id], "Exit").Position
			current[player] = if exiting then nil else outdoor
			roomOf[player] = if exiting then nil else id
			player:SetAttribute(
				"InteriorEntrancePosition",
				if exiting then nil else outdoor.Position
			)
			player:SetAttribute("InteriorExitPosition", exitFocus)
			player:SetAttribute("InteriorId", roomOf[player])
			local porch = if exiting or id ~= Stairwell.RoomId
				then nil
				else Stairwell.porch(outdoor.Name)
			player:SetAttribute("StairwellPorch", porch)
			player:SetAttribute(
				"StairwellHouse",
				if porch then Registry.interiorId(outdoor) else nil
			)
			player:SetAttribute(
				"StairwellFloors",
				if porch and outdoor:IsA("BasePart") then storeys(outdoor) else nil
			)
			ready[player] = os.clock() + Rules.Cooldown
			changed(player)
		end)
		if active[player] == token then
			active[player] = nil
			ready[player] = os.clock() + Rules.Cooldown
			if not ok then
				warn("Interior transition failed", issue)
			end
		end
		if player.Parent == Players then
			remote:FireClient(player, "Reveal", token, arrived, exitFocus)
		end
	end

	local cityRoot = workspace:FindFirstChild("City")
	if not cityRoot then
		cityRoot = Instance.new("Folder")
		cityRoot.Name, cityRoot.Parent = "City", workspace
	end
	local doors: { [BasePart]: ProximityPrompt } = {}
	local directory = Instance.new("Folder")
	directory.Name = "InteriorEntrances"
	local public: { [BasePart]: Vector3Value } = {}
	local exitPrompts: { [string]: ProximityPrompt } = {}
	local positions: { [BasePart]: RBXScriptConnection } = {}
	local function bind(instance: Instance)
		local id = roomFor(instance)
		if not instance:IsA("BasePart") or not id or not rooms[id] or doors[instance] then
			return
		end
		local label = instance:GetAttribute("Label")
		local p = prompt(instance, "InteriorDoor", Text.source("Text.8fc9ab2eeb38"), true)
		local address = if type(label) == "string" and label ~= "" then label else id
		p.ObjectText = if id:match("^Apartment") or id == Stairwell.RoomId
			then Text.source("Text.fa969c728c73") .. " · " .. address
			else address
		doors[instance] = p
		local entry = Instance.new("Vector3Value")
		entry.Name, entry.Value = Registry.interiorId(instance) or id, instance.Position
		entry.Parent = directory
		public[instance] = entry
		positions[instance] = instance:GetPropertyChangedSignal("CFrame"):Connect(function()
			entry.Value = instance.Position
		end)
		p.Triggered:Connect(function(player)
			move(player, instance, id, false)
		end)
	end
	for _, d in cityRoot:GetDescendants() do
		bind(d)
	end
	directory.Parent = Replicated
	cityRoot.DescendantAdded:Connect(bind)
	cityRoot.DescendantRemoving:Connect(function(d)
		if d:IsA("BasePart") and doors[d] then
			positions[d]:Disconnect()
			positions[d] = nil
			public[d]:Destroy()
			public[d] = nil
			doors[d]:Destroy()
			doors[d] = nil
		end
	end)
	for id, room in rooms do
		local door = point(room, "Exit")
		local exit = prompt(door, "InteriorExit", Text.source("Text.5690c2e63b9d"), true)
		exitPrompts[id] = exit
		exit.ObjectText = Text.source("Text.29ac06d87dcc")
		exit.Triggered:Connect(function(p)
			move(p, door, id, true)
		end)
	end
	local stairwell = rooms[Stairwell.RoomId]
	local flatDoors: { [string]: BasePart } = {}
	for _, leaf in stairwell:GetDescendants() do
		local level, slot = leaf:GetAttribute("Level"), leaf:GetAttribute("Slot")
		if leaf:IsA("BasePart") and type(level) == "number" and type(slot) == "number" then
			flatDoors[level .. ":" .. slot] = leaf
			local bell = prompt(leaf, "RingDoor", Text.source("PX.RingDoor"))
			bell.MaxActivationDistance = 4.5
			bell.Triggered:Connect(function(player)
				local porch = player:GetAttribute("StairwellPorch")
				local char = player.Character
				local root = char and char:FindFirstChild("HumanoidRootPart")
				if
					roomOf[player] ~= Stairwell.RoomId
					or type(porch) ~= "string"
					or not root
					or not root:IsA("BasePart")
					or not city.onApartmentDoor
				then
					return
				end
				-- Neighbouring doors share a landing: ring the one the courier stands at.
				local best, distance = leaf, (root.Position - leaf.Position).Magnitude
				for _, other in flatDoors do
					local d = (root.Position - other.Position).Magnitude
					if d < distance then
						best, distance = other, d
					end
				end
				if distance <= Rules.Range then
					city.onApartmentDoor(
						player,
						porch,
						best:GetAttribute("Level"),
						best:GetAttribute("Slot")
					)
				end
			end)
		end
	end
	-- World position of a flat door, for the courier GPS inside the stairwell.
	city.flatDoor = function(level: number, slot: number): Vector3?
		local leaf = flatDoors[level .. ":" .. slot]
		return if leaf then leaf.Position else nil
	end
	-- Storeys of a porch's building, or nil when the porch has no stairwell door.
	city.stairwellFloors = function(porch: string): number?
		for door in doors do
			if
				door.Parent
				and door:IsA("BasePart")
				and Stairwell.porch(door.Name) == porch
				and roomFor(door) == Stairwell.RoomId
			then
				return storeys(door)
			end
		end
		return nil
	end
	city.hasStairwell = function(porch: string): boolean
		for door in doors do
			if
				door.Parent
				and Stairwell.porch(door.Name) == porch
				and roomFor(door) == Stairwell.RoomId
			then
				return true
			end
		end
		return false
	end
	for address, delivery in city.deliveryPrompts or {} do
		delivery:SetAttribute("CourierDelivery", address)
	end
	interaction.OnServerEvent:Connect(function(player: Player, action: unknown, target: unknown)
		local now = os.clock()
		if now - (lastIntent[player] or -math.huge) < 0.18 then
			return
		end
		lastIntent[player] = now
		if action == "LeaveRoom" and player:GetAttribute("HomeOwnerId") ~= nil then
			if player:GetAttribute("RoadDetained") ~= true and city.exitPrivateHome then
				city.exitPrivateHome(player)
			end
			return
		end
		local id = roomOf[player]
		if id and exitPrompts[id] then
			local exit = exitPrompts[id]
			if action == "LeaveRoom" or (action == "UseDoor" and target == exit) then
				move(player, exit.Parent :: BasePart, id, true, action == "LeaveRoom")
			end
		elseif
			action == "UseDoor"
			and typeof(target) == "Instance"
			and target:IsA("ProximityPrompt")
		then
			local door = target.Parent
			if door and door:IsA("BasePart") and doors[door] == target and target.Enabled then
				local dest = roomFor(door)
				if dest then
					move(player, door, dest, false)
				end
			end
		end
	end)
	city.entryFor = function(id: string, player: Player?): Vector3?
		local preferred = if player then current[player] else nil
		if
			preferred
			and preferred:IsDescendantOf(workspace)
			and Registry.interiorId(preferred) == id
		then
			return preferred.Position
		end
		local root = if player and player.Character
			then player.Character:FindFirstChild("HumanoidRootPart")
			else nil
		return Registry.nearestEntrance(
			doors,
			id,
			if root and root:IsA("BasePart") then root.Position else nil
		)
	end
	city.workParking = city.workParking
		or function(player: Player): { CFrame }
			local pos = city.entryFor("Pizzeria", player)
			if not pos then
				return {}
			end
			for marker in doors do
				if marker.Position == pos and Registry.interiorId(marker) == "Pizzeria" then
					local forward = marker.CFrame.LookVector * Vector3.new(1, 0, 1)
					if forward.Magnitude < 0.01 then
						return {}
					end
					local at = pos + forward.Unit * 13 + Vector3.yAxis * 1.5
					local curb =
						CFrame.lookAt(at, at + marker.CFrame.RightVector * Vector3.new(1, 0, 1))
					return { curb, curb * CFrame.new(0, 0, 19), curb * CFrame.new(0, 0, -19) }
				end
			end
			return {}
		end
	city.destinationFor = function(player: Player, id: string, inside: Vector3?): Vector3?
		if not inside then
			return nil
		end
		local currentRoom = roomOf[player]
		local hasDoor = not city.manual or city.roomDoors[id] == true
		local entrance = if not currentRoom and hasDoor then city.entryFor(id, player) else nil
		local exit = if currentRoom and currentRoom ~= id
			then point(rooms[currentRoom], "Exit").Position
			else nil
		return Rules.nextWaypoint(currentRoom, id, hasDoor, inside, entrance, exit)
	end
	city.locations = table.clone(city.locations)
	for action, id in destinations do
		if city.manual and (city.prompts[action] or not city.roomDoors[id]) then
			continue
		end
		local marker = point(rooms[id], action)
		city.locations[action] = marker.Position
		local existing = city.prompts[action]
		if existing then
			existing.Parent = marker
		else
			city.prompts[action] = prompt(marker, action, Text.source("Text.0340882f8137"))
		end
	end
	if city.manual then
		for id, action in
			{
				Dealer = "Dealer",
				DrivingSchool = "School",
				PostOffice = "Postal",
				Mechanic = "Mechanic",
			}
		do
			local room = rooms[id]
			if not room or not city.roomDoors[id] or not city.features[action] then
				continue
			end
			local desk = point(room, action)
			city.locations[action] = desk.Position
			local job = action == "Postal" or action == "Mechanic"
			local prompts = if job then city.jobPrompts else city.prompts
			local existing = prompts[action]
			if existing then
				existing.Parent = desk
			else
				prompts[action] = prompt(desk, action, Text.source("Text.0340882f8137"))
			end
			if job then
				local group: any =
					{ Hub = desk.Position, Entrances = city.registry.ServiceAddresses[action] }
				for _, name in (Schema.RoomStations :: any)[id].Ids do
					group[name] = point(room, name).Position
				end
				city.occupations[string.lower(action)] = group
			elseif id == "Dealer" then
				city.dealer = city.dealer or { Model = room, Displays = {}, Prompts = {} }
				for _, vehicle in Schema.RoomStations.Dealer.Ids do
					local stand = point(room, "Show_" .. vehicle)
					local existingStand = city.dealer.Prompts[vehicle]
					if existingStand then
						existingStand.Parent = stand
					else
						city.dealer.Prompts[vehicle] =
							prompt(stand, "DisplayCar", Text.source("Text.d0d892022cc1"))
					end
					city.dealer.Displays[vehicle] = stand.Position
				end
			end
		end
	end
	city.stations = table.clone(city.stations)
	if city.manual and city.roomDoors.Workshop then
		for _, id in require(Replicated.Shared.world.MarkerSchema).Stations.Factory do
			if not city.stationPrompts[id] then
				local marker = point(rooms.Workshop, id)
				city.stations[id] = marker.Position
				local station = prompt(marker, "FactoryStation", Text.source("Text.43f6f62a3ae6"))
				station.ObjectText = Text.source(stationNames[id])
				city.stationPrompts[id] = station
			end
		end
	end
	for id, p in city.stationPrompts do
		if city.manual then
			continue
		end
		local marker = point(rooms.Workshop, id)
		p.Parent = marker
		city.stations[id] = marker.Position
	end
	local bank = rooms.Bank
	local old = city.civicScene
	local arrivalScene = old or require(script.Parent.Parent.world.CivicScenes).create(city, true)
	local function banking(action: string, name: string, text: string): ProximityPrompt
		local marker = point(bank, name)
		local p = old and old[action]
		if p then
			p.Parent = marker
			return p
		end
		return prompt(marker, name, text)
	end
	local bankDesk = city.manual and city.prompts.Bank and city.prompts.Bank.Parent
	local passportDesk = city.manual and city.prompts.Passport and city.prompts.Passport.Parent
	local board = bank:FindFirstChild("QueueBoard", true)
	assert(board and board:IsA("TextLabel"), "Bank/QueueBoard")
	local spawn = if city.manual then nil else workspace:FindFirstChild("CitySpawn", true)
	local arrival = city.arrival
		or (if spawn and spawn:IsA("BasePart") then spawn.Position else city.locations.Arrival)
	assert(city.manual or typeof(arrival) == "Vector3", "Missing city arrival")
	city.arrival = arrival
	city.civicScene = {
		Platform = arrivalScene.Platform,
		Exit = arrivalScene.Exit,
		Photo = point(rooms.Station, "Photo").Position,
		Operator = point(bank, "BankOperator").Position,
		ATM = point(bank, "ATM").Position,
		OperatorPrompt = banking(
			"OperatorPrompt",
			"BankOperator",
			Text.source("Text.8a833397999f")
		),
		ATMPrompt = banking("ATMPrompt", "ATM", Text.source("Text.04973c471dd5")),
		Board = board,
	}
	if bankDesk and not city.roomDoors.Bank then
		city.civicScene.Operator, city.civicScene.ATM = bankDesk.Position, bankDesk.Position
		city.civicScene.OperatorPrompt.Parent, city.civicScene.ATMPrompt.Parent = bankDesk, bankDesk
	end
	if passportDesk and not city.roomDoors.Station then
		city.civicScene.Photo = passportDesk.Position
	end
	local bed = point(rooms.Dormitory, "Housing")
	local seat = Instance.new("Seat")
	seat.Name, seat.Transparency, seat.Anchored, seat.CanCollide, seat.CanTouch =
		"BedSeat", 1, true, false, false
	seat.Size = Vector3.new(2, 0.25, 2)
	local frame = rooms.Dormitory:FindFirstChild("Origin") :: BasePart
	local anchor = rooms.Dormitory:FindFirstChild("BedSeatAnchor")
	seat.CFrame = if anchor and anchor:IsA("BasePart")
		then anchor.CFrame
		else frame.CFrame * CFrame.new(19, 2.65, -8.2)
	seat.Parent = rooms.Dormitory
	prompt(bed, "Rest", Text.source("Text.5f07c5591322")).Triggered:Connect(function(player)
		local char = player.Character
		local h = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if
			roomOf[player] == "Dormitory"
			and h
			and h.Health > 0
			and not h.SeatPart
			and not seat.Occupant
			and root
			and root:IsA("BasePart")
			and (root.Position - bed.Position).Magnitude <= Rules.Range
		then
			seat:Sit(h)
		end
	end)
end
return Service
