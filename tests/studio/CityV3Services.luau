--!strict
-- Read-only Edit integration test against the built city, after the city rooms
-- have been installed. Returns every failing check so one run covers all jobs.
return function(city: Instance, checked: any?): any
	local world = game:GetService("ReplicatedStorage").Shared.world
	local runner = game:GetService("ServerScriptService").Server.world
	local scan = checked or require(world.MarkerReader).read(city)
	local problems = table.clone(scan.issues)
	local counts = {
		doors = #scan.doors,
		markers = #scan.rows,
		bays = 0,
		roadLegs = 0,
		rooms = 0,
		routes = {},
	}
	local function check(ok: any, description: string)
		if not ok then
			table.insert(problems, description)
		end
	end
	for feature, ready in scan.ready do
		check(ready, "Incomplete feature " .. feature)
	end
	local data = require(runner.HandBuiltCity).snapshot(scan)
	data.roads, data.graph = require(runner.HandBuiltRoads).read(city:FindFirstChild("Roads"))
	local registry = require(world.HandBuiltRegistry).build(data)

	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, { city, workspace.Terrain }, true
	local function floor(p: Vector3): RaycastResult?
		return workspace:Raycast(p + Vector3.yAxis * 2, -Vector3.yAxis * 11, ray)
	end

	local rooms = {}
	for _, door in scan.doors do
		local room = door:GetAttribute("InteriorId")
		rooms[room] = true
		local outward = door.CFrame.LookVector * Vector3.new(1, 0, 1)
		check(outward.Magnitude > 0.98, "Door is tilted: " .. door.Name)
		for _, x in { -1.25, 0, 1.25 } do
			local start = door.Position + door.CFrame.RightVector * x
			local obstruction = workspace:Raycast(start, outward * 8, ray)
			check(
				not obstruction,
				"Approach obstructed: "
					.. door.Name
					.. " / "
					.. (if obstruction then obstruction.Instance:GetFullName() else "")
			)
		end
		local ground = floor(door.Position + outward * 4)
		check(ground and ground.Normal.Y > 0.7, "Missing floor for exit: " .. door.Name)
	end
	local templates = game:GetService("ServerStorage"):FindFirstChild("Interiors")
	for id in require(world.MarkerSchema).Rooms do
		check(rooms[id], "No entrance to " .. id)
		local room = templates and templates:FindFirstChild(id)
		check(room and room:IsA("Model"), "No room template " .. id)
		if room then
			counts.rooms += 1
			for _, marker in { "Origin", "SpawnIn", "Exit" } do
				local point = room:FindFirstChild(marker, true)
				check(point and point:IsA("BasePart"), id .. "/" .. marker)
			end
		end
	end

	for kind, frames in registry.SpawnFrames do
		if kind == "TestDrive" then
			continue
		end
		for i, frame in frames do
			counts.bays += 1
			local hit = floor(frame.Position)
			check(
				hit and hit.Normal.Y > 0.9 and hit.Material ~= Enum.Material.Water,
				string.format("No drivable surface at %s bay %d", kind, i)
			)
		end
	end

	for _, id in { "Bus", "Trolley", "Minibus", "Tram" } do
		local path = registry.Transit.Routes[id]
		if not path then
			check(false, "No transit path " .. id)
			continue
		end
		local count, last = 0, -math.huge
		for _, stop in registry.Transit.Stops do
			if stop.Route ~= id then
				continue
			end
			local platform = Vector3.new(table.unpack(stop.Position))
			local vehicle = Vector3.new(table.unpack(stop.RoutePosition))
			check((platform - vehicle).Magnitude <= 18, "Platform beyond door reach: " .. stop.Id)
			check(floor(platform) ~= nil, "No floor under platform: " .. stop.Id)
			local px, pz = vehicle.X, vehicle.Z
			local distance, best, previous = math.huge, 0, 0
			for i = 2, #path.Points do
				local a, b = path.Points[i - 1], path.Points[i]
				local line = Vector2.new(b[1] - a[1], b[2] - a[2])
				local offset = Vector2.new(px - a[1], pz - a[2])
				local along = math.clamp(offset:Dot(line.Unit), 0, line.Magnitude)
				local error = (offset - line.Unit * along).Magnitude
				if error < distance then
					distance, best = error, previous + along
				end
				previous += line.Magnitude
			end
			check(best > last, "Non-increasing stop order: " .. stop.Id)
			last, count = best, count + 1
		end
		counts.routes[id] = count
		check(count >= (if id == "Tram" then 8 else 2) and count <= 16, "Stop count " .. id)
	end

	local roadPath = require(world.CityRoadPath)
	for _, job in { "Taxi", "CarCourier", "Sanitation" } do
		local stops = table.clone(registry.ServiceAddresses[job] or {})
		local parking = registry.SpawnFrames[job] or {}
		local previous: Vector3? = if parking[1] then parking[1].Position else nil
		if job ~= "Taxi" and previous then
			table.insert(stops, { Id = "ReturnToDepot", Parking = previous })
		end
		for _, address in stops do
			if previous then
				local path, reason = roadPath.find(data.graph, previous, address.Parking)
				local connected = path
					and #path >= 2
					and (path[1] - previous).Magnitude <= 90
					and (path[#path] - address.Parking).Magnitude <= 25
				check(connected, job .. "/" .. address.Id .. " driving access: " .. reason)
				counts.roadLegs += 1
				if counts.roadLegs % 8 == 0 then
					task.wait()
				end
			end
			previous = address.Parking
		end
	end
	table.sort(problems)
	return { issues = problems, counts = counts }
end
