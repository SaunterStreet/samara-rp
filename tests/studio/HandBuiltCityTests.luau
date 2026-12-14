--!strict
-- Run in the separate fixture only. No authored instances, profiles or Terrain are mutated.
return function()
	local world = game.ReplicatedStorage.Shared.world
	local city = require(game.ServerScriptService.Server.world.HandBuiltCity)
	local registry = require(world.HandBuiltRegistry)
	local reader = require(world.MarkerReader)
	local source = workspace:FindFirstChild("City")
	assert(source and source:FindFirstChild("Ground"), "Use handbuilt-test.project.json")
	local scan = reader.read(source)
	for id, ready in scan.ready do
		assert(ready, "Incomplete fixture: " .. id)
	end
	assert(#scan.issues == 0, table.concat(scan.issues, "\n"))
	local snapshot = city.snapshot(scan)
	local reg = registry.build(snapshot)
	assert(reg.Manual and reg.Spawn == source.Markers.Spawn.StationSquare.Position, "spawn marker")
	assert(
		#reg.Addresses == 3 and #reg.PersonalParking.Bays == 1 and reg.Transit.Routes.Tram,
		"services"
	)
	assert(
		reg.SpawnFrames.Tram[1] == source.Markers.Parking.Tram.CFrame,
		"tram parking orientation"
	)
	local stops = {}
	for _, stop in reg.Transit.Stops do
		if stop.Route == "Tram" then
			table.insert(stops, stop.Id)
		end
	end
	assert(#stops == 2 and stops[1] == "Tram_1" and stops[2] == "Tram_2", "stop order")
	local empty = Instance.new("Folder")
	local partial = registry.build(city.snapshot(reader.read(empty)))
	assert(
		partial.Manual
			and not partial.Spawn
			and #partial.MapPoints == 0
			and #partial.PersonalParking.Bays == 0,
		"empty marker set"
	)
	local roads, graph =
		require(game.ServerScriptService.Server.world.HandBuiltRoads).read(source.Roads)
	assert(#roads >= 3 and #graph.edges > 0, "road topology")
	local p =
		require(world.CityRoadPath).find(graph, Vector3.new(-60, 0, 0), Vector3.new(60, 0, -90))
	assert(p and #p >= 2, "Disconnected fixture roads")
	local path = require(world.CityRoadPath)
	local straight = { nodes = { { 0, 0 }, { 100, 0 } }, edges = { { 1, 2, 100, 12, false } } }
	local left, right = Vector3.new(20, 0, 0), Vector3.new(75, 0, 0)
	assert(path.find(straight, left, right), "One-way street in its declared direction")
	assert(not path.find(straight, right, left), "No reverse travel on a one-way street")
	table.insert(straight.edges, { 2, 1, 100, 12, false })
	local direct = path.find(straight, right, left)
	assert(
		direct and #direct == 2 and direct[1].X == 75 and direct[2].X == 20,
		"No artificial U-turn on a two-way street"
	)
	empty:Destroy()
	print("PASS HandBuiltCity: complete/empty, authored transforms, stops, roads, parking")
end
