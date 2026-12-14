--!strict
-- Run as a Studio command; this fixture is outside the Rojo bootstrap.
local union = require(game.ServerScriptService.Server.world.PavingUnion)
local cases = {
	{ Input = {}, Area = 0 },
	{
		Input = { { x0 = 0, x1 = 4, z0 = 0, z1 = 2 }, { x0 = 1, x1 = 3, z0 = -1, z1 = 3 } },
		Area = 12,
	},
	{
		Input = { { x0 = 0, x1 = 2, z0 = 0, z1 = 2 }, { x0 = 0, x1 = 2, z0 = 0, z1 = 2 } },
		Area = 4,
	},
}
for _, case in cases do
	local output = union.rectangles(case.Input)
	local area = 0
	for i, r in output do
		area += (r.x1 - r.x0) * (r.z1 - r.z0)
		for j = 1, i - 1 do
			local q = output[j]
			assert(
				math.min(r.x1, q.x1) <= math.max(r.x0, q.x0)
					or math.min(r.z1, q.z1) <= math.max(r.z0, q.z0),
				"Overlapping union interiors"
			)
		end
	end
	assert(math.abs(area - case.Area) < 0.00001, "Incorrect union area")
end
return "3 paving union cases passed"
