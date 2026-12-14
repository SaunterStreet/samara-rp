--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Public geometry only. Prices, eligibility and persisted rewards stay on the server.
local Registry = {}
-- Only author-placed city markers can become traversable entrances.
function Registry.interiorId(marker: Instance): string?
	if not marker:IsA("BasePart") or not string.match(marker.Name, "^TODO_.+_Entrance$") then
		return nil
	end
	local id = marker:GetAttribute("InteriorId")
	return if typeof(id) == "string" and id ~= "" then id else nil
end

local placeRooms = {
	Station = "Station",
	RailStation = "Station",
	Passport = "Station",
	Bank = "Bank",
	PhoneShop = "PhoneShop",
	Depot = "Pizzeria",
	Factory = "Workshop",
	Housing = "Dormitory",
}

function Registry.nearestEntrance(
	markers: { [BasePart]: any },
	id: string,
	position: Vector3?
): Vector3?
	local best: Vector3? = nil
	local distance = math.huge
	for marker in markers do
		if marker.Parent and Registry.interiorId(marker) == id then
			local d = if position
				then (marker.Position - position).Magnitude
				else marker.Position.Magnitude
			if d < distance then
				best, distance = marker.Position, d
			end
		end
	end
	return best
end

-- A small replicated directory keeps streamed-out doors visible to the city map.
local function followEntrances(result: any, directory: Instance)
	local function refresh()
		local entries: { [string]: Vector3 } = {}
		for _, v in directory:GetChildren() do
			if v:IsA("Vector3Value") then
				local last = entries[v.Name]
				if not last or last.Magnitude > v.Value.Magnitude then
					entries[v.Name] = v.Value
				end
			end
		end
		result.Entrances = entries
		for place, room in placeRooms do
			if result.Places[place] then
				result.Places[place].Entry = entries[room]
				result.Places[place].Approach = entries[room]
			end
			if result.Sites[place] then
				result.Sites[place].Entry = entries[room]
			end
		end
	end
	local function watch(v: Instance)
		if v:IsA("Vector3Value") then
			v.Changed:Connect(refresh)
		end
		refresh()
	end
	for _, v in directory:GetChildren() do
		watch(v)
	end
	directory.ChildAdded:Connect(watch)
	directory.ChildRemoved:Connect(refresh)
	refresh()
end

function Registry.fromLayout(layout: any): any
	local config = layout.cluster
	assert(config and #config.sites == 5, "Missing reviewed newcomer cluster")
	local function vec(a: any): Vector3
		return Vector3.new(a[1], a[2], a[3])
	end
	local sites: { [string]: any } = {}
	for _, row in config.sites do
		local frame = CFrame.new(vec(row.center)) * CFrame.Angles(0, math.rad(row.yaw), 0)
		local size = vec(row.size)
		local desk = Vector3.new(0, 0.2, 0)
		if row.id == "Bank" then
			desk = Vector3.new(-12, 0.2, -5)
		elseif row.id == "PhoneShop" then
			desk = Vector3.new(0, 0.2, 4)
		elseif row.id == "Depot" then
			desk = Vector3.new(0, 0.2, -6)
		end
		sites[row.id] = table.freeze({
			Id = row.id,
			Frame = frame,
			Size = size,
			Template = row.template,
			Title = row.title,
			Color = vec(row.color),
			Entry = frame:PointToWorldSpace(Vector3.new(row.doorX or 0, 0.2, -size.Z / 2 - 3)),
			DoorX = row.doorX or 0,
			Desk = frame:PointToWorldSpace(desk),
		})
	end
	local result: any = {
		Version = 2,
		Sites = table.freeze(sites),
		Spawn = vec(config.spawn),
		LookAt = vec(config.look),
		-- Parking data is the settled chassis datum. The existing spawn-space
		-- check needs its initial clearance volume above the .8-stud curb.
		WorkParking = CFrame.lookAt(
			vec(config.workParking) + Vector3.new(0, 2, 0),
			vec(config.workLook) + Vector3.new(0, 2, 0)
		),
		Square = config.square,
		NPCCount = config.npcCount,
		NPCWaypoints = {},
	}
	for _, v in config.npcWaypoints do
		table.insert(result.NPCWaypoints, vec(v))
	end
	function result.inside(id: string, position: Vector3): boolean
		local site = sites[id]
		if not site then
			return false
		end
		local p = site.Frame:PointToObjectSpace(position)
		return math.abs(p.X) < site.Size.X / 2 - 0.5
			and math.abs(p.Z) < site.Size.Z / 2 - 0.5
			and p.Y > -1
			and p.Y < 14
	end
	return table.freeze(result)
end

local function vector(a: any): Vector3
	return Vector3.new(a[1], a[2], a[3])
end
local function raw(v: Vector3): { number }
	return { v.X, v.Y, v.Z }
end
local function offset(p: Vector3, x: number, z: number): Vector3
	return p + Vector3.new(x, 0, z)
end

function Registry.fromCity(layout: any, network: any, gameplay: any, overrides: any?): any
	local result = table.clone(Registry.fromLayout(layout))
	result.Version, result.Revision = "city-v2", gameplay.revision .. ":" .. network.revision
	result.Bounds = {
		Min = Vector2.new(layout.bounds[1], layout.bounds[2]),
		Max = Vector2.new(layout.bounds[3], layout.bounds[4]),
	}
	result.Places, result.Sites = {}, table.clone(result.Sites)
	result.Aliases = gameplay.aliases
	local markers = table.clone(overrides or {})
	local authoring = workspace:FindFirstChild("City")
	if authoring then
		local found = {}
		for _, part in authoring:GetDescendants() do
			if part:IsA("BasePart") and Registry.interiorId(part) then
				found[part] = true
			end
		end
		for place, id in placeRooms do
			local pos = Registry.nearestEntrance(found, id, nil)
			if pos then
				markers["TODO_" .. place .. "_Entrance"] = raw(pos)
			end
		end
	end
	local function marker(name: string, fallback: Vector3): Vector3
		local value = markers["TODO_" .. name]
		return if value then vector(value) else fallback
	end
	for id, original in result.Sites do
		local site = table.clone(original)
		local entry = marker(id .. "_Entrance", site.Entry)
		local delta = entry - site.Entry
		site.Entry, site.Frame = entry, site.Frame + delta
		site.Desk = marker(id .. "_Interact", marker(id .. "_Desk", site.Desk + delta))
		result.Sites[id] = site
		result.Places[id] = {
			Id = id,
			Title = site.Title,
			Entry = entry,
			Interact = site.Desk,
			Approach = entry,
			Frame = site.Frame,
			Built = true,
		}
	end
	for id, row in gameplay.places do
		local position = marker(id .. "_Entrance", vector(row.position))
		local interact = marker(id .. "_Interact", position)
		result.Places[id] = {
			Id = id,
			Title = row.title,
			Entry = position,
			Interact = interact,
			Approach = position,
			Frame = CFrame.new(position),
			ParcelId = row.parcel,
			ParkingId = row.parking,
			Built = markers["TODO_" .. id .. "_Entrance"] ~= nil,
		}
	end
	result.Places.RailStation = result.Places.Station
	result.Civic = {
		Photo = marker(
			"Passport_Photo",
			result.Sites.Passport.Desk
				+ result.Sites.Passport.Frame:VectorToWorldSpace(Vector3.new(0, 0, 4))
		),
		Operator = marker(
			"Bank_Operator",
			result.Sites.Bank.Desk
				+ result.Sites.Bank.Frame:VectorToWorldSpace(Vector3.new(6, 0, 14))
		),
		ATM = marker(
			"Bank_ATM",
			result.Sites.Bank.Frame:PointToWorldSpace(Vector3.new(-24, 0, -28))
		),
	}
	result.Spawn = marker("Spawn_Entrance", result.Spawn)
	result.WorkParking = CFrame.new(marker("Depot_WorkBay", result.WorkParking.Position))
		* result.WorkParking.Rotation
	function result.inside(id: string, position: Vector3): boolean
		local site = result.Sites[id]
		if not site then
			return false
		end
		local p = site.Frame:PointToObjectSpace(position)
		return math.abs(p.X) < site.Size.X / 2 - 0.5
			and math.abs(p.Z) < site.Size.Z / 2 - 0.5
			and p.Y > -1
			and p.Y < 14
	end
	function result.resolve(kind: string, id: string): string?
		local aliases = result.Aliases[kind]
		return aliases and aliases[id]
	end
	result.Roads, result.RoadSegments = {}, {}
	for _, road in network.roads do
		table.insert(result.Roads, {
			Id = road.id,
			Name = road.id,
			Points = road.points,
			Width = road.width,
			OneWay = road.oneway,
			Pedestrian = false,
		})
		for i = 2, #road.points do
			table.insert(result.RoadSegments, {
				Id = road.id .. ":" .. i,
				A = road.points[i - 1],
				B = road.points[i],
				Width = road.width,
				SidewalkWidth = 10,
				Kind = "Street",
				Name = road.id,
				OneWay = road.oneway,
			})
		end
	end
	result.RoadGraph = gameplay.graph
	result.Transit = { Routes = {}, Stops = {}, Fleet = {} }
	for id, route in gameplay.routes do
		result.Transit.Routes[id] = { Id = id, Points = route.points, Loop = true }
		result.Transit.Fleet[id] = route.fleet
	end
	for _, stop in gameplay.stops do
		local boarding, routePosition, direction =
			vector(stop.position), vector(stop.routePosition), vector(stop.direction)
		local platformFrame = CFrame.lookAt(boarding, routePosition)
		-- The visible platform remains fixed. Queue on its outer half so a
		-- waiting avatar's arms do not enter the approaching bus safety probe.
		local away = (boarding - routePosition) * Vector3.new(1, 0, 1)
		if away.Magnitude > 0.01 then
			boarding += away.Unit * 3.25
		end
		table.insert(result.Transit.Stops, {
			Id = stop.id,
			Name = stop.name,
			Route = stop.kind,
			Position = raw(boarding),
			RoutePosition = raw(routePosition),
			Direction = direction,
			LaneId = stop.laneId,
			PlatformLength = 80,
			PlatformWidth = 10,
			DwellSeconds = 12,
			PlatformFrame = platformFrame,
			QueueBay = boarding,
			AuthoredBoard = stop.authoredBoard
				and Vector3.new(stop.authoredBoard[1], 0, stop.authoredBoard[2]),
		})
	end
	result.ParkingAreas, result.ParkingBays, result.BaysById = {}, {}, {}
	local jobsByLot =
		{ BusDepot = "Bus", TrolleyDepot = "Trolley", Courier = "Work", School = "Training" }
	for _, area in network.parking do
		local center = Vector3.new(area.center[1], 3.3, area.center[2])
		local access = Vector3.new(area.access[1][1], center.Y, area.access[1][2])
		local frame = CFrame.lookAt(center, Vector3.new(center.X, center.Y, center.Z - 1))
		local slots = {}
		local count = math.min(4, math.floor(area.size[1] / area.slot[1]))
		for row = -1, 1, 2 do
			for i = 1, count do
				table.insert(
					slots,
					frame
						* CFrame.new(
							(i - (count + 1) / 2) * area.slot[1],
							0,
							row * (area.aisle / 2 + area.slot[2] / 2)
						)
				)
			end
		end
		result.BaysById[area.id] = slots
		if area.kind ~= "Heavy" and area.kind ~= "Moped" and area.id ~= "Impound" then
			for _, bay in slots do
				table.insert(result.ParkingBays, bay)
			end
		end
		table.insert(result.ParkingAreas, {
			Name = area.id,
			X = center.X,
			Z = center.Z,
			W = area.size[1],
			D = area.size[2],
			Job = jobsByLot[area.id] or area.id,
			Entrance = { access.X, access.Z },
			Spaces = area.spaces,
			Slot = area.slot,
		})
	end
	local depot, factory, school, dealer =
		result.Places.Depot.Interact,
		result.Places.Factory.Interact,
		result.Places.School.Interact,
		result.Places.Dealer.Interact
	result.Locations = {
		Depot = depot,
		Factory = factory,
		School = school,
		Dealer = dealer,
		Garage = dealer,
		Fuel = result.Places.Fuel.Interact,
	}
	result.Locations.CourierLoading = marker(
		"Depot_Loading",
		Vector3.new(result.WorkParking.Position.X + 15, 0.8, result.WorkParking.Position.Z + 18)
	)
	for _, id in { "Passport", "Bank", "PhoneShop" } do
		result.Locations[id] = result.Places[id].Interact
	end
	result.Stations = {}
	for i, id in { "SortA", "SortB", "Blank", "Fold", "Seal", "Dispatch" } do
		result.Stations[id] = marker("Factory_" .. id, offset(factory, (i - 3.5) * 9, 15))
	end
	result.Addresses = {}
	for _, address in gameplay.addresses do
		table.insert(result.Addresses, {
			Id = address.id,
			Title = address.title,
			Position = marker("Address_" .. address.id, vector(address.position)),
			Parking = CFrame.new(vector(address.bay)),
		})
	end
	result.ServiceAddresses = {}
	for kind, addresses in gameplay.services do
		local rows = {}
		for _, address in addresses do
			table.insert(rows, {
				Id = address.id,
				Title = address.title,
				Position = marker("Address_" .. address.id, vector(address.position)),
				Parking = vector(address.bay),
			})
		end
		result.ServiceAddresses[kind] = rows
	end
	local c, p, m =
		result.Places.Construction.Interact,
		result.Places.Postal.Interact,
		result.Places.Mechanic.Interact
	result.Occupations = {
		construction = {
			Hub = c,
			Materials = marker("Construction_Materials", offset(c, -20, 0)),
			Assembly = marker("Construction_Assembly", offset(c, -20, 24)),
			Inspection = marker("Construction_Inspection", offset(c, 4, 24)),
		},
		postal = {
			Hub = p,
			Sorting = marker("Postal_Sorting", offset(p, -14, 0)),
			Registry = marker("Postal_Registry", offset(p, 14, 0)),
			Entrances = result.ServiceAddresses.Postal,
		},
		mechanic = {
			Hub = m,
			Diagnostic = marker("Mechanic_Diagnostic", offset(m, -20, 0)),
			Parts = marker("Mechanic_Parts", offset(m, -20, -24)),
			Repair = marker("Mechanic_Repair", offset(m, 4, -24)),
		},
	}
	result.JobHubs = {}
	local names = {
		MopedCourier = L10n.text("Text.ff1c533c616f"),
		Factory = L10n.text("Text.375a930de738"),
		Construction = L10n.text("Text.76528d25af5a"),
		CarCourier = L10n.text("Text.6e6be42c9d97"),
		Sanitation = L10n.text("Text.8de278a534da"),
		Taxi = L10n.text("Text.d9368186be17"),
		Bus = L10n.text("Text.7210c3bccbad"),
		Postal = L10n.text("Text.abd894bf06fd"),
		Mechanic = L10n.text("Text.9abcba300b4c"),
		Tram = L10n.text("Text.0f3896cbf7b0"),
		Trolley = L10n.text("Text.4945dacba4c7"),
	}
	for id, name in names do
		local pos = if id == "MopedCourier" then depot else result.Places[id].Interact
		result.JobHubs[id] =
			{ Id = id, Name = name, Position = raw(pos), TerminalApproach = raw(pos) }
	end
	local training = result.BaysById.School[1]
	-- Start in the parking aisle facing its authored street access. The final
	-- exam parking bay still faces north; its direction is not a spawn heading.
	local trainingSpawn = training
	for _, area in network.parking do
		if area.id == "School" then
			local position = Vector3.new(area.center[1], training.Y, area.center[2])
			local first = gameplay.school.path[1]
			trainingSpawn = CFrame.lookAt(position, Vector3.new(first[1], position.Y, first[3]))
			break
		end
	end
	result.Parking = {
		Work = result.WorkParking.Position,
		Training = trainingSpawn.Position,
		Personal = result.BaysById.Dealer[1].Position,
	}
	result.SpawnFrames = { Work = { result.WorkParking }, Training = { trainingSpawn } }
	local fuel = result.Places.Fuel.Interact
	local dealerLot: any = nil
	for _, area in result.ParkingAreas do
		if area.Name == "Dealer" then
			dealerLot = area
			break
		end
	end
	assert(dealerLot, "Dealer test drive needs its authored parking parcel")
	local testCenter = Vector3.new(dealerLot.X, 3.3, dealerLot.Z)
	local testRadius = math.min(dealerLot.W, dealerLot.D) / 2 - 16
	assert(testRadius >= 20, "Dealer test circuit needs room for a beginner turn")
	local testStart = testCenter - Vector3.xAxis * testRadius
	result.Dealer = {
		Return = CFrame.new(dealer + Vector3.yAxis * 3),
		ShowroomMin = Vector2.new(dealer.X - 50, dealer.Z - 35),
		ShowroomMax = Vector2.new(dealer.X + 50, dealer.Z + 35),
		GarageMin = Vector2.new(dealer.X - 80, dealer.Z - 100),
		GarageMax = Vector2.new(dealer.X + 80, dealer.Z + 50),
		TestMin = Vector2.new(dealerLot.X - dealerLot.W / 2, dealerLot.Z - dealerLot.D / 2),
		TestMax = Vector2.new(dealerLot.X + dealerLot.W / 2, dealerLot.Z + dealerLot.D / 2),
		TestSpawn = CFrame.lookAt(testStart, testStart - Vector3.zAxis),
		Circuit = {
			testCenter - Vector3.zAxis * testRadius,
			testCenter + Vector3.xAxis * testRadius,
			testCenter + Vector3.zAxis * testRadius,
			testStart,
		},
		FuelPump = fuel,
		FuelBay = CFrame.new(fuel + Vector3.new(-13, 2.5, 0)),
		FuelApproach = { result.BaysById.Fuel[1].Position, fuel + Vector3.new(-13, 2.5, 0) },
	}
	result.Dealer.DisplayPositions = {}
	for i = 1, 10 do
		table.insert(
			result.Dealer.DisplayPositions,
			dealer + Vector3.new(((i - 1) % 5 - 2) * 9, 0, -10 - math.floor((i - 1) / 5) * 12)
		)
	end
	result.WorkStations = {}
	for _, kind in { "CarCourier", "Sanitation" } do
		result.WorkStations[kind] = {
			Loading = marker(
				kind .. "_Loading",
				result.Places[kind].Interact + Vector3.new(0, 0, -12)
			),
			Depot = result.BaysById[kind][1].Position,
		}
	end
	result.PersonalParking = {
		Bays = result.ParkingBays,
		Impound = result.Places.Impound.Interact,
		ImpoundSlots = result.BaysById.Impound,
	}
	result.School = gameplay.school
	result.Exploration = {}
	for _, pair in
		{
			{ "RailStation", "ExploreStation", L10n.text("Text.fcef50ca070b") },
			{ "Soyuz", "ExploreSoyuz", L10n.text("Text.81bf7d8e462d") },
			{ "Opera", "ExploreOpera", L10n.text("Text.c30f187a6a5a") },
		}
	do
		table.insert(result.Exploration, {
			Id = pair[1],
			Fact = pair[2],
			Title = pair[3],
			Position = result.Places[pair[1]].Entry,
			Radius = 18,
		})
	end
	result.Map = {
		Min = result.Bounds.Min,
		Span = math.max(
			result.Bounds.Max.X - result.Bounds.Min.X,
			result.Bounds.Max.Y - result.Bounds.Min.Y
		),
	}
	result.DistrictMap = {
		Min = result.Bounds.Min,
		Max = result.Bounds.Max,
		Spawn = result.Spawn,
		SpawnLookAt = result.LookAt,
		Locations = result.Locations,
		Parking = result.Parking,
		Stations = result.Stations,
		Deliveries = result.Addresses,
		Roads = result.Roads,
		Course = {},
		Buildings = {},
		Landmarks = {},
		Districts = {},
		Coast = {},
		TrafficJunctions = {},
	}
	require(script.Parent.MinibusRegistry).configure(result, markers)
	result.ProductionLayout = {
		Revision = result.Revision,
		Min = { result.Bounds.Min.X, result.Bounds.Min.Y },
		Max = { result.Bounds.Max.X, result.Bounds.Max.Y },
		Roads = result.RoadSegments,
		JobHubs = result.JobHubs,
		CivicHubs = {},
		Occupations = result.Occupations,
		ParkingAreas = result.ParkingAreas,
		Routes = result.Transit.Routes,
		Stops = result.Transit.Stops,
		Buildings = {},
		Districts = {},
		Coast = {},
		Metrics = {},
		TramTracks = {},
		Crossings = {},
		OverheadSegments = {},
		OverheadPoles = {},
	}
	for _, id in { "Passport", "Bank", "PhoneShop" } do
		result.ProductionLayout.CivicHubs[id] = { Position = raw(result.Places[id].Interact) }
	end
	return result
end

local active: any = nil
function Registry.active(): any?
	local rs = game:GetService("ReplicatedStorage")
	local manual = rs:GetAttribute("HandBuiltMode")
	if manual == nil and game:GetService("RunService"):IsRunning() then
		if game:GetService("RunService"):IsServer() then
			-- Another server script may import gameplay modules before the main bootstrap runs.
			manual = workspace:FindFirstChild("City") ~= nil
		else
			-- The city itself may be streamed out. A legacy preview announces readiness with GameState.
			while manual == nil and not rs:FindFirstChild("GameState") do
				task.wait()
				manual = rs:GetAttribute("HandBuiltMode")
			end
		end
	end
	if manual then
		-- ModuleScript caching gives every concurrent caller the very same registry,
		-- including server-side platform anchors populated after the snapshot is read.
		return require(script.Parent.PublishedHandBuiltRegistry)
	end
	if active then
		return active
	end
	local gameplay = rs:FindFirstChild("CityV2Gameplay")
	if not gameplay then
		return nil
	end
	local overrides = rs:FindFirstChild("CityV2ManualOverrides")
	active = Registry.fromCity(
		require(rs.CityV2Config),
		require(rs.CityV2Network),
		require(gameplay),
		if overrides
			then game:GetService("HttpService"):JSONDecode((overrides :: StringValue).Value)
			else {}
	)
	local directory = rs:FindFirstChild("InteriorEntrances")
	if directory then
		followEntrances(active, directory)
	else
		rs.ChildAdded:Connect(function(v)
			if v.Name == "InteriorEntrances" then
				followEntrances(active, v)
			end
		end)
	end
	return active
end
return Registry
