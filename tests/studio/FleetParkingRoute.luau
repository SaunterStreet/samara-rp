--!strict
return function()
	local road = require(game.ReplicatedStorage.Shared.world.CityRoadPath)
	local jobs = require(game.ServerScriptService.Server.game.TransportWorkService)
	local graph = {
		nodes = { { 0, 0 }, { 90, 0 }, { 0, 4 }, { 45, 4 } },
		edges = { { 1, 2 }, { 2, 1 }, { 3, 4 }, { 4, 3 } },
	}
	local function find(a: Vector3, b: Vector3)
		return road.find(graph, a, b)
	end
	local car = Vector3.new(12, 3, 4)
	local bay = Vector3.new(12, 3, 0)
	local destination = Vector3.new(78, 3, 0)
	local direct, reason = find(car, destination)
	assert(not direct and reason == "DisconnectedRoadAccess", "Parallel aisle must be disconnected")
	local path = jobs.findParkedRoute(find, car, bay, destination)
	assert(
		path and #path == 2 and path[1].X == 12 and path[1].Z == 0,
		"Use the marked apron when parked"
	)
	local good = jobs.findParkedRoute(find, bay, car, destination)
	assert(good and good[1] == path[1], "A connected physical route takes precedence")
	local far = jobs.findParkedRoute(find, car, Vector3.new(-45, 3, 0), destination)
	assert(not far, "Remote berth cannot substitute the vehicle position")
	local unreachable = jobs.findParkedRoute(find, car, bay, Vector3.new(450, 3, 0))
	assert(not unreachable, "A genuinely inaccessible destination must stay inaccessible")
	return true
end
