local First = require("../../src/server/game/FirstDelivery")
local rows = {
	{ Id = "A", radius = 100, road = 315 },
	{ Id = "B", radius = 113, road = 145 },
	{ Id = "C", radius = 150, road = 162 },
	{ Id = "D", radius = 90 },
}
local checked = {}
local function lower(r)
	return r.radius
end
local function dist(r)
	checked[r.Id] = true
	return r.road
end
assert(First.nearest(rows, lower, dist).Id == "B")
assert(checked.A and checked.B and checked.D and not checked.C)
assert(First.nearest({}, lower, dist) == nil)
assert(First.nearest({ rows[4] }, lower, dist) == nil)
assert(
	First.nearest(
		{ { Id = "B", radius = 5, road = 8 }, { Id = "A", radius = 8, road = 8 } },
		lower,
		dist
	).Id == "A"
)
print(
	"PASS nearest reachable first delivery by actual driving distance, tie and disconnected endpoints"
)
local regular = table.create(32)
for n = 1, 32 do
	regular[n] = "Porch" .. n
end
local calls = 0
local function workshop()
	calls += 1
	return "IntroWorkshop"
end
assert(First.forOrder(regular, 5, 0, workshop) == "IntroWorkshop")
assert(First.forOrder(regular, 5, 0, function()
	return nil
end) == "Porch6")
for ticket = 0, 63 do
	assert(First.forOrder(regular, ticket, 1, workshop) == regular[ticket % 32 + 1])
end
assert(First.forOrder(regular, 0, nil, workshop) == "Porch1" and calls == 1)
print(
	"PASS introduction is available only until the first committed operation; all 32 regular stops remain"
)
