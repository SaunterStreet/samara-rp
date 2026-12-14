--!strict
-- Rebuild public geography from the server snapshot, including outside the streaming radius.
local R = {}
local function xyz(v: Vector3): { number }
	return { v.X, v.Y, v.Z }
end
local function append(groups: any, key: string, value: any)
	groups[key] = groups[key] or {}
	table.insert(groups[key], value)
end
function R.build(data: any): any
	local r: any = {
		Manual = true,
		Revision = "HandBuilt",
		Places = {},
		Locations = {},
		Stations = {},
		Parking = {},
		SpawnFrames = {},
		JobHubs = {},
		Addresses = {},
		ServiceAddresses = {},
		Occupations = {},
		Dealer = { Circuit = {}, FuelApproach = {} },
		Exploration = {},
		MapPoints = {},
		Transit = { Routes = {}, Stops = {}, Fleet = { Bus = 0, Tram = 0, Trolley = 0 } },
		BoardingSupports = {},
		RoadGraph = data.graph or { nodes = {}, edges = {} },
		Roads = data.roads or {},
		RoadSegments = {},
		Sites = {},
		BaysById = {},
		PedestrianZones = {},
		Available = data.ready,
	}
	local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	local function bound(v: Vector3)
		local flat = Vector2.new(v.X, v.Z)
		low, high = low:Min(flat), high:Max(flat)
	end
	for i, road in r.Roads do
		table.insert(r.RoadSegments, {
			Id = "Road" .. i,
			A = road.Points[1],
			B = road.Points[2],
			Width = road.Width,
			Name = road.Name,
			Kind = "Street",
			SidewalkWidth = 0,
		})
	end
	local paths, stops = {}, {}
	for index, m in data.markers do
		local a, t, f = m.a, m.kind, CFrame.new(table.unpack(m.cf))
		local p = f.Position
		bound(p)
		if t == "Spawn" then
			r.Spawn, r.LookAt = p, p + f.LookVector
		elseif t == "Desk" or t == "Door" or t == "MapLabel" or t == "Stop" then
			local id = a.Id or (a.Route .. "_" .. a.Order)
			table.insert(r.MapPoints, {
				Id = t .. "_" .. id .. "_" .. index,
				Place = id,
				Kind = t,
				Title = a.Label or id,
				Position = p,
				Icon = if t == "Stop" then "Bus" else "Pin",
			})
			if t == "Desk" or t == "Door" then
				r.Places[id] =
					{ Id = id, Title = a.Label or id, Entry = p, Interact = p, Built = true }
				if t == "Desk" then
					r.Locations[id] = p
					r.JobHubs[id] = {
						Id = id,
						Name = a.Label or id,
						Position = xyz(p),
						TerminalApproach = xyz(p),
					}
				end
			elseif t == "Stop" then
				append(stops, a.Route, { p = p, a = a })
			end
		elseif t == "Station" then
			if a.Job == "Factory" then
				r.Stations[a.Id] = p
			end
			r.Occupations[string.lower(a.Job)] = r.Occupations[string.lower(a.Job)] or {}
			r.Occupations[string.lower(a.Job)][a.Id] = p
		elseif t == "Address" then
			local address = {
				Id = a.Id,
				Title = a.Label or a.Id,
				Position = p,
				Parking = if a.ParkingPosition
					then Vector3.new(table.unpack(a.ParkingPosition))
					else p,
			}
			append(r.ServiceAddresses, a.Job, address)
			if a.Job == "Depot" then
				table.insert(r.Addresses, address)
			end
		elseif t == "Parking" then
			append(r.SpawnFrames, a.Kind, f)
			r.Parking[a.Kind] = r.Parking[a.Kind] or p
		elseif t == "Waypoint" then
			append(paths, a.Route, f)
		elseif t == "PedestrianZone" then
			table.insert(r.PedestrianZones, m)
		end
	end
	for _, point in r.RoadGraph.nodes do
		bound(Vector3.new(point[1], 0, point[2]))
	end
	require(script.Parent.TransitLineRegistry).attach(r.Transit, data.transitNetwork)
	for _, line in r.Transit.Lines do
		for _, point in line.Points do
			bound(Vector3.new(point[1], 0, point[2]))
		end
	end
	if low.X == math.huge then
		low, high = Vector2.zero, Vector2.zero
	end
	low, high = low - Vector2.one * 24, high + Vector2.one * 24
	r.Bounds = { Min = low, Max = high }
	r.Map = { Districts = {}, Min = low, Span = math.max(high.X - low.X, high.Y - low.Y) }
	r.PersonalParking = {
		Bays = r.SpawnFrames.Personal or {},
		Impound = r.Locations.Impound,
		ImpoundSlots = r.SpawnFrames.Impound or {},
	}
	r.BaysById = r.SpawnFrames
	r.SpawnFrames.TestDrive = r.SpawnFrames.Dealer
	for _, id in { "Construction", "Mechanic", "Postal" } do
		local group = r.Occupations[string.lower(id)]
		if group then
			group.Hub = r.Locations[id]
			group.Entrances = r.ServiceAddresses[id]
		end
	end
	for id, path in paths do
		if #path < 2 then
			continue
		end
		if id == "School" then
			-- The practice state machine stops at waypoint 3, passes the light,
			-- then drives via waypoint 4 to the marked parking bay.
			if #path < 6 then
				continue
			end
			local last = path[#path]
			local stop, clearance = path[3].Position, path[4].Position
			local normal = (stop - path[2].Position) * Vector3.new(1, 0, 1)
			if normal.Magnitude < 0.05 then
				continue
			end
			normal = normal.Unit
			local school = {
				path = {},
				normal = xyz(normal),
				stopLine = xyz(stop + normal * 8),
				signalLine = xyz(stop:Lerp(clearance, 0.65)),
				signalExit = xyz(clearance),
				bay = xyz(last.Position),
				bayDirection = xyz(last.LookVector),
				baySize = { 12, 20 },
			}
			for _, f in path do
				table.insert(school.path, xyz(f.Position))
			end
			r.School = school
			continue
		end
		local points = {}
		for _, f in path do
			table.insert(points, { f.X, f.Z })
		end
		r.Transit.Routes[id] = {
			Id = id,
			Points = points,
			Loop = (path[1].Position - path[#path].Position).Magnitude < 0.1,
		}
		if r.Transit.Fleet[id] ~= nil and r.Transit.Routes[id].Loop and data.ready[id] then
			r.Transit.Fleet[id] = 1
		end
		for _, stop in stops[id] or {} do
			local best, dir, dist = nil, nil, math.huge
			for i = 2, #path do
				local start = path[i - 1].Position
				local d = path[i].Position - start
				if d.Magnitude < 0.05 then
					continue
				end
				local hit = start + d * math.clamp((stop.p - start):Dot(d) / d:Dot(d), 0, 1)
				if (hit - stop.p).Magnitude < dist then
					best, dir, dist = hit, d.Unit, (hit - stop.p).Magnitude
				end
			end
			if best and dir then
				table.insert(r.Transit.Stops, {
					Id = id .. "_" .. stop.a.Order,
					Name = stop.a.Label,
					Route = id,
					Position = xyz(stop.p),
					RoutePosition = xyz(best),
					Direction = dir,
					PlatformFrame = CFrame.lookAt(stop.p, stop.p + dir)
						* CFrame.Angles(0, math.pi / 2, 0),
					QueueBay = stop.p,
					PlatformWidth = 8,
					PlatformLength = stop.a.PlatformLength or 80,
					BoardingLength = stop.a.PlatformLength,
					DwellSeconds = 4,
				})
			end
		end
	end
	local dealer = r.Locations.Dealer or (r.Places.Dealer and r.Places.Dealer.Entry)
	if dealer then
		local v = Vector2.new(dealer.X, dealer.Z)
		r.Dealer.ShowroomMin, r.Dealer.ShowroomMax = v - Vector2.one * 12, v + Vector2.one * 12
		r.Dealer.Return = CFrame.new(dealer + Vector3.yAxis * 3)
	end
	local garage = r.Locations.Garage
	if garage then
		local v = Vector2.new(garage.X, garage.Z)
		r.Dealer.GarageMin, r.Dealer.GarageMax = v - Vector2.one * 12, v + Vector2.one * 12
	end
	local bays = r.SpawnFrames.Dealer
	if bays then
		r.Dealer.TestSpawn = bays[1]
		for _, f in bays do
			table.insert(r.Dealer.Circuit, f.Position)
		end
	end
	r.Dealer.TestMin, r.Dealer.TestMax = low, high
	r.Dealer.FuelPump = r.Locations.Fuel
	if r.Locations.Fuel then
		r.Dealer.FuelBay = CFrame.new(r.Locations.Fuel)
		r.Dealer.FuelApproach = { r.Locations.Fuel }
	end
	r.World = {
		Min = low,
		Max = high,
		Spawn = r.Spawn,
		SpawnLookAt = r.LookAt,
		Locations = r.Locations,
		Parking = r.Parking,
		Stations = r.Stations,
		Deliveries = r.Addresses,
		Roads = r.Roads,
		Course = {},
		Buildings = {},
		Landmarks = {},
		Districts = {},
		Courtyards = {},
		Coast = {},
		TrafficJunctions = {},
	}
	for _, item in data.districts or {} do
		table.insert(
			r.Map.Districts,
			{ Title = item.title, Position = Vector3.new(table.unpack(item.position)) }
		)
	end
	r.ProductionLayout = {
		Min = { low.X, low.Y },
		Max = { high.X, high.Y },
		Roads = r.RoadSegments,
		Routes = r.Transit.Routes,
		Stops = r.Transit.Stops,
		JobHubs = r.JobHubs,
		CivicHubs = {},
		ParkingAreas = {},
		Buildings = {},
		Districts = {},
		Coast = {},
		TramTracks = {},
		Crossings = {},
		OverheadSegments = {},
		OverheadPoles = {},
	}
	return r
end
return R
