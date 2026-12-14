--!strict
local occlusion = require("../../src/client/world/WorkshopOcclusion")
-- Keep the measured partition at local Z=0. The CLI vector type supports
-- the same arithmetic as Vector3 without starting a graphics or physics engine.
local xyz = vector.create
local wall = {
	CFrame = {
		PointToObjectSpace = function(_, point)
			return point
		end,
	},
	Size = xyz(75, 22.714, 0.286),
}
local function view(eye, x, y, z, radius)
	local points = {}
	for _, i in { -radius, radius } do
		for _, j in { -radius, radius } do
			for _, k in { -radius, radius } do
				table.insert(points, xyz(x + i, y + j, z + k))
			end
		end
	end
	return occlusion.covers(wall, eye, points)
end
local eye = xyz(18.526, -8.15, 15.925)
assert(view(eye, 0, 0, -1000, 60))
assert(not view(xyz(80, 0, 16), 0, 0, -1000, 60), "the near facade moved out of the way")
assert(not view(xyz(0, 0, -1), 0, 0, -1000, 60), "viewer is behind the candidate wall")
assert(not view(xyz(0, 0, 16), 0, 0, 14, 15), "a corner in front must remain visible")
assert(not view(xyz(0, 0, 16), 230, 0, -100, 40), "one side peeks out")
assert(not view(xyz(0, 0, 16), 0, 48, -100, 32), "the top peeks out")
assert(not occlusion.covers(wall, eye, {}), "missing geometry")
print("PASS architectural occlusion: full coverage, roof and side visibility, depth, restoration")
