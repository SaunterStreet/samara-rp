--!strict
-- Run on a test server. These cases do not add any instances to the city.
return function()
	local shuttle = require(game.ServerScriptService.Server.game.WelcomeShuttle)
	local graph = {
		nodes = { { 0, 0 }, { 10, 0 }, { 0, 20 }, { 100, 20 }, { 100, 100 } },
		edges = {
			{ 1, 2, 10, 24, false },
			{ 2, 1, 10, 24, false },
			{ 3, 4, 100, 24, false },
			{ 4, 3, 100, 24, false },
			{ 4, 5, 80, 24, false },
			{ 5, 4, 80, 24, false },
		},
	}
	-- The plaza borders a disconnected 10-stud access road in front of the avenue.
	local plaza, quay = Vector3.new(1, 0, 0), Vector3.new(100, 0, 88)
	for _, pair in { { plaza, quay }, { quay, plaza } } do
		local path = shuttle.path(graph, pair[1], pair[2])
		assert(
			path and path.Length > 150 and path.Length < 170,
			"Route should follow the avenue and turn"
		)
		assert(
			#path.Points == #path.Ends and path.Ends[1] == 0,
			"Distances must align with route points"
		)
		for i = 2, #path.Ends do
			assert(path.Ends[i] > path.Ends[i - 1], "Distances must increase")
		end
	end
	assert(
		not shuttle.path(graph, plaza, Vector3.new(950, 0, 950)),
		"An unreachable stop must be rejected"
	)
	local p, direction = shuttle.waterfront(nil, quay)
	assert(p == quay and direction == -Vector3.zAxis, "Missing bridge uses the regular stop")
end
