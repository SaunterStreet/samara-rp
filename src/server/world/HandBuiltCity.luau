--!strict
local RS = game:GetService("ReplicatedStorage")
local World = RS.Shared.world
local Reader = require(World.MarkerReader)
local Labels = require(RS.Shared.localization.MarkerLabels)
local Text = require(RS.Shared.localization.Text)
local stationNames = require(RS.Shared.localization.FactoryStationNames)
local City = {}
local function prompt(part: BasePart, id: string, label: string): ProximityPrompt
	local p = Instance.new("ProximityPrompt")
	p.Name, p.ActionText, p.ObjectText = id, Labels.Use, label
	p.RequiresLineOfSight, p.MaxActivationDistance, p.Parent = false, 12, part
	return p
end
function City.snapshot(scan: any): any
	local markers = {}
	for _, row in scan.rows do
		if row.kind == "Streetlight" then
			continue -- clients discover streamed fixtures through CollectionService.
		end
		table.insert(markers, {
			kind = row.kind,
			a = row.a,
			cf = { row.part.CFrame:GetComponents() },
			size = { row.part.Size.X, row.part.Size.Y, row.part.Size.Z },
		})
	end
	for _, door in scan.doors do
		table.insert(markers, {
			kind = "Door",
			a = { Id = door:GetAttribute("InteriorId"), Label = door:GetAttribute("Label") },
			cf = { door.CFrame:GetComponents() },
		})
	end
	local districts = {}
	local city = workspace:FindFirstChild("City")
	local titles = {
		Center = Text.source("Text.48869a4d9405"),
		Historic = Text.source("Text.38b074760aa1"),
		Business = Text.source("Text.aa6318bd0765"),
		Residential = Text.source("Text.611f21b87e7e"),
		Industrial = Text.source("Text.26bba06a9108"),
		Private = Text.source("Text.7462874359ed"),
		Embankment = Text.source("Text.57eaa223c142"),
		Village = Text.source("Text.f4ef128da9bd"),
	}
	for id, title in titles do
		local district = city and city:FindFirstChild(id)
		local group = district and (district:FindFirstChild("CityV3") or district)
		if group then
			local sum, n = Vector3.zero, 0
			for _, object in group:GetChildren() do
				if object:IsA("Model") then
					sum += object:GetPivot().Position
					n += 1
				end
			end
			if n == 0 and id == "Center" then
				for _, row in scan.rows do
					if row.kind == "Spawn" then
						sum, n = row.part.Position, 1
						break
					end
				end
			end
			if n > 0 then
				local pos = sum / n
				table.insert(districts, { title = title, position = { pos.X, 0, pos.Z } })
			end
		end
	end
	return { markers = markers, ready = scan.ready, districts = districts }
end
function City.create(root: Instance): any
	require(script.Parent.CityDetailTags).start(root)
	require(script.Parent.CityAudioMarkers).start(root)
	local scan = Reader.read(root)
	if next(scan.missing) or #scan.issues > 0 then
		warn("[HandBuiltCity] " .. Labels.report(scan))
	end
	local data = City.snapshot(scan)
	local network = root:FindFirstChild("TransitNetwork")
	local schedule = network and network:FindFirstChild("ServicePlan")
	if schedule and schedule:IsA("StringValue") then
		local ok, decoded = pcall(
			game:GetService("HttpService").JSONDecode,
			game:GetService("HttpService"),
			schedule.Value
		)
		if ok then
			data.transitNetwork = decoded
		else
			warn("[HandBuiltCity] TransitNetwork.ServicePlan: invalid JSON")
		end
	end
	data.roads, data.graph =
		require(script.Parent.HandBuiltRoads).read(root:FindFirstChild("Roads"))
	local json = game:GetService("HttpService"):JSONEncode(data)
	local directory = Instance.new("Folder")
	directory.Name = "HandBuiltSnapshot"
	local i = 1
	local count = 0
	while i <= #json do
		local last = math.min(#json, i + 47999)
		-- Split between UTF-8 code points so Russian labels round-trip through replication.
		while
			last < #json
			and string.byte(json, last + 1) >= 128
			and string.byte(json, last + 1) < 192
		do
			last -= 1
		end
		count += 1
		local chunk = Instance.new("StringValue")
		chunk.Name, chunk.Value, chunk.Parent = tostring(count), json:sub(i, last), directory
		i = last + 1
	end
	directory:SetAttribute("Chunks", count)
	directory.Parent = RS
	local reg = require(World.CityRegistry).active()
	local runtime = Instance.new("Model")
	runtime.Name, runtime.Parent = "HandBuiltGameplay", root
	if scan.ready.School and reg.School then
		require(script.Parent.DrivingSchoolScene).create(
			runtime,
			reg.School,
			root:FindFirstChild("Roads")
		)
	end
	local city: any = {
		manual = true,
		model = runtime,
		registry = reg,
		features = scan.ready,
		arrival = reg.Spawn,
		locations = table.clone(reg.Locations),
		stations = table.clone(reg.Stations),
		deliveries = reg.Addresses,
		course = {},
		occupations = {},
		occupationVisuals = runtime,
		prompts = {},
		stationPrompts = {},
		deliveryPrompts = {},
		jobPrompts = {},
		transportPrompts = {},
		transportWork = {},
		roomDoors = {},
		civicScene = { Platform = reg.Spawn, Exit = reg.Spawn },
	}
	for _, d in scan.doors do
		city.roomDoors[d:GetAttribute("InteriorId")] = true
	end
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, { root }, true
	for _, stop in reg.Transit.Stops do
		local pos = Vector3.new(table.unpack(stop.Position))
		local floor = workspace:Raycast(pos + 4 * Vector3.yAxis, -12 * Vector3.yAxis, ray)
		if floor and floor.Instance:IsA("BasePart") and floor.Normal.Y > 0.8 then
			local surface = floor.Instance
			local anchor = Instance.new("Attachment")
			anchor.Name, anchor.Position, anchor.Parent =
				"Board_" .. stop.Id,
				surface.CFrame:PointToObjectSpace(floor.Position + 2 * Vector3.yAxis),
				surface
			stop.PlatformFrame = stop.PlatformFrame + (floor.Position - pos)
			reg.BoardingSupports[stop.Id] =
				{ Part = surface, Parts = { [surface] = true }, Anchor = anchor }
		end
	end
	local route = require(World.TransitRoutes)
	for _, r in scan.rows do
		local a, p = r.a, r.part
		if r.kind == "Spawn" then
			local spawn = Instance.new("SpawnLocation")
			spawn.Name, spawn.Anchored, spawn.Transparency, spawn.CanCollide, spawn.CanTouch, spawn.CanQuery =
				"CitySpawn", true, 1, false, false, false
			spawn.Duration, spawn.Neutral, spawn.Size, spawn.CFrame, spawn.Parent =
				0, true, Vector3.new(4, 0.2, 4), p.CFrame, runtime
			local doorway: BasePart? = nil
			local nearest = math.huge
			for _, door in scan.doors do
				local d = (door.Position - p.Position).Magnitude
				if door:GetAttribute("InteriorId") == "Station" and d < nearest then
					doorway, nearest = door, d
				end
			end
			if doorway then
				local direction = (doorway.Position - p.Position) * Vector3.new(1, 0, 1)
				if direction.Magnitude > 0.05 then
					spawn.CFrame = CFrame.lookAt(p.Position, p.Position + direction)
				end
			end
			local function assign(player: Player)
				player.RespawnLocation = spawn
			end
			game:GetService("Players").PlayerAdded:Connect(assign)
			for _, player in game:GetService("Players"):GetPlayers() do
				assign(player)
			end
		elseif r.kind == "Desk" then
			local id = a.Id
			local feature = if id == "Depot" or id == "CourierLoading" then "Courier" else id
			if not scan.ready[feature] then
				continue
			end
			local pr = prompt(p, id, a.Label or id)
			if id == "Postal" or id == "Construction" or id == "Mechanic" then
				city.occupations[string.lower(id)] = reg.Occupations[string.lower(id)]
				city.jobPrompts[id] = pr
			elseif id == "CarCourier" or id == "Sanitation" or reg.Transit.Routes[id] then
				local depot = reg.SpawnFrames[id][1].Position
				city.transportPrompts[id] = pr
				city.transportWork[id] = {
					Hub = p.Position,
					Depot = depot,
					Loading = depot,
					RiderParent = runtime,
					RouteId = id,
					Deliveries = reg.ServiceAddresses[id],
					Bins = reg.ServiceAddresses[id],
				}
			elseif id == "Housing" then
				local seat = Instance.new("Seat")
				seat.Name, seat.Anchored, seat.Transparency, seat.CanCollide, seat.CanTouch, seat.CFrame, seat.Parent =
					"RestSeat", true, 1, false, false, p.CFrame, runtime
				pr.Triggered:Connect(function(player)
					local char = player.Character
					local h = char and char:FindFirstChildOfClass("Humanoid")
					local body = char and char:FindFirstChild("HumanoidRootPart")
					if
						h
						and h.Health > 0
						and not h.SeatPart
						and not seat.Occupant
						and body
						and body:IsA("BasePart")
						and (body.Position - p.Position).Magnitude <= 12
					then
						seat:Sit(h)
					end
				end)
			elseif id == "Fuel" then
				city.dealer = city.dealer or { Model = runtime, Displays = {}, Prompts = {} }
				city.dealer.FuelPrompt = pr
				local socket = Instance.new("Attachment")
				socket.Name, socket.Parent = "HoseSocket", p
				city.dealer.HoseSocket = socket
			else
				city.prompts[id] = pr
			end
		elseif r.kind == "Station" and a.Job == "Factory" and scan.ready.Factory then
			local key = stationNames[a.Id]
			if not key then
				continue
			end
			local label = if type(a.Label) == "string"
					and a.Label ~= ""
					and a.Label ~= a.Id
				then a.Label
				else Text.source(key)
			local station = prompt(p, "FactoryStation", label)
			station.ActionText = Text.source("Text.43f6f62a3ae6")
			city.stationPrompts[a.Id] = station
		elseif r.kind == "Station" and a.Job == "Dealer" and scan.ready.Dealer then
			city.dealer = city.dealer or { Model = runtime, Displays = {}, Prompts = {} }
			city.dealer.Displays[a.Id] = p.Position
			city.dealer.Prompts[a.Id] = prompt(p, "DisplayCar", a.Label or a.Id)
		elseif
			r.kind == "Address"
			and (a.Job == "Depot" or a.Job == "DepotIntro")
			and scan.ready.Courier
		then
			city.deliveryPrompts[a.Id] = prompt(p, a.Id, a.Label or a.Id)
		end
	end
	if scan.ready.Taxi then
		local addresses = reg.ServiceAddresses.Taxi
		-- The phone supports 24 destinations and the NPC dispatcher 16 pickup sites.
		-- Sample across the complete sorted city address book, including the last district.
		local destinations, pickups = {}, {}
		local function pick(slot: number, limit: number)
			local n = math.min(limit, #addresses)
			return addresses[1 + math.floor((slot - 1) * (#addresses - 1) / math.max(1, n - 1))]
		end
		-- Every named place on the map (station, bank, shops, offices) is a taxi stop,
		-- dropped at the nearest kerb in front of its door; homes fill the other slots.
		local function kerb(door: BasePart): Vector3?
			local p = door.Position
			local at = Vector2.new(p.X, p.Z)
			local facing = Vector2.new(door.CFrame.LookVector.X, door.CFrame.LookVector.Z)
			local front, frontRange, any, anyRange = nil, 300, nil, 300
			for _, edge in reg.RoadGraph.edges do
				if edge[5] then
					continue
				end
				local a, b =
					Vector2.new(table.unpack(reg.RoadGraph.nodes[edge[1]])),
					Vector2.new(table.unpack(reg.RoadGraph.nodes[edge[2]]))
				local d = b - a
				local q = a + d * math.clamp((at - a):Dot(d) / math.max(0.001, d:Dot(d)), 0, 1)
				local range = (q - at).Magnitude
				if range < anyRange then
					any, anyRange = q, range
				end
				if range < frontRange and (q - at):Dot(facing) >= 0 then
					front, frontRange = q, range
				end
			end
			local best = front or any
			return if best then Vector3.new(best.X, p.Y, best.Y) else nil
		end
		local priority = {
			"Station",
			"Bank",
			"CityHall",
			"Pizzeria",
			"Grocery",
			"PhoneShop",
			"Clinic",
			"Police",
			"PostOffice",
			"Cafe",
			"Dealer",
			"DrivingSchool",
			"Mechanic",
			"FuelShop",
			"Dormitory",
			"Workshop",
			"FreightOffice",
			"DispatchOffice",
			"YardOffice",
		}
		local doorFor = {}
		for _, door in scan.doors do
			local id, label = door:GetAttribute("InteriorId"), door:GetAttribute("Label")
			if
				type(id) == "string"
				and type(label) == "string"
				and label ~= ""
				and not doorFor[id]
				and not string.match(door.Name, "Porch")
			then
				doorFor[id] = door
			end
		end
		for _, id in priority do
			local door = doorFor[id]
			local at = door and kerb(door)
			if door and at and #destinations < 19 then
				table.insert(
					destinations,
					{ Id = "Place_" .. id, Title = door:GetAttribute("Label"), Position = at }
				)
			end
		end
		local homes = math.min(24 - #destinations, #addresses)
		for slot = 1, homes do
			table.insert(destinations, pick(slot, homes))
		end
		for slot = 1, math.min(16, #addresses) do
			table.insert(pickups, pick(slot, 16).Position)
		end
		city.taxi = {
			Hub = reg.Locations.Taxi,
			Destinations = destinations,
			NpcPickups = pickups,
			Route = route.drivingPath,
			RiderParent = runtime,
		}
	end
	local walks = {}
	local collection = game:GetService("CollectionService")
	for _, m in scan.rows do
		if m.kind == "Streetlight" then
			collection:AddTag(m.part, "SamaraStreetlight")
		elseif m.kind == "PedestrianZone" and #walks < 9 then
			local f, size = m.part.CFrame, m.part.Size * 0.35
			table.insert(walks, {
				f:PointToWorldSpace(Vector3.new(-size.X, 3, -size.Z)),
				f:PointToWorldSpace(Vector3.new(size.X, 3, size.Z)),
			})
		end
	end
	city.startPedestrians = function()
		if #walks > 0 then
			require(script.Parent.PedestrianService).start(runtime, walks)
		end
	end
	city.workParking = function()
		local bays = {}
		for _, frame in reg.SpawnFrames.Work or {} do
			local nearest, range = nil, math.huge
			local at = Vector2.new(frame.X, frame.Z)
			for _, edge in reg.RoadGraph.edges do
				if edge[5] or edge[4] < 16 then
					continue
				end
				local a, b =
					Vector2.new(table.unpack(reg.RoadGraph.nodes[edge[1]])),
					Vector2.new(table.unpack(reg.RoadGraph.nodes[edge[2]]))
				local d = b - a
				local q = a + d * math.clamp((at - a):Dot(d) / math.max(0.001, d:Dot(d)), 0, 1)
				if (q - at).Magnitude < range then
					nearest, range = q, (q - at).Magnitude
				end
			end
			table.insert(
				bays,
				if nearest
						and range > 0.8
						and range < 85
					then CFrame.lookAt(frame.Position, Vector3.new(nearest.X, frame.Y, nearest.Y))
					else frame
			)
		end
		return bays
	end
	return city
end
return City
