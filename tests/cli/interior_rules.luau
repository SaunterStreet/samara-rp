--!strict
local Rules = require("../../src/server/game/InteriorRules")
assert(Rules.allowed(5, 5, 9, false, true))
assert(not Rules.allowed(4.99, 5, 0, false, true))
assert(not Rules.allowed(5, 5, 9.001, false, true))
assert(not Rules.allowed(5, 5, -1, false, true))
assert(not Rules.allowed(5, 5, 0, true, true))
assert(not Rules.allowed(5, 5, 0, false, false))
assert(not Rules.allowed(5, 5, 0 / 0, false, true))
assert(Rules.route(nil, "Bank", false))
assert(not Rules.route("Station", "Bank", false))
assert(not Rules.route(nil, "Bank", true))
assert(not Rules.route("Station", "Bank", true))
assert(Rules.route("Bank", "Bank", true))
assert(Rules.door(false, "North", "South") == "North")
assert(Rules.door(true, "SharedExit", "South") == "South")
assert(Rules.door(true, "SharedExit", nil) == nil)
-- Station and bank rooms sit far underneath the city. At every stage the HUD
-- points to the next reachable door or desk, including from a third interior.
local desk = 7800
local stationDoor = 18
local exit = 4
assert(Rules.nextWaypoint(nil, "Station", true, desk, stationDoor, nil) == stationDoor)
assert(Rules.nextWaypoint("Station", "Station", true, desk, stationDoor, exit) == desk)
assert(Rules.nextWaypoint("Workshop", "Station", true, desk, stationDoor, exit) == exit)
assert(Rules.nextWaypoint(nil, "Station", true, desk, nil, nil) == nil)
assert(Rules.nextWaypoint(nil, "Station", false, desk, nil, nil) == desk)
assert(Rules.mayMove(5, 5, 5, 0.31))
assert(not Rules.mayMove(5, 5, 5, 0.29))
assert(not Rules.mayMove(5, 4, 5, 0.5))
assert(not Rules.mayMove(nil, 5, 5, 0.5))
assert(not Rules.mayMove(6, 5, 5, 0.5))
assert(not Rules.mayMove(5, 5, 5, 7.01))
local now = 12
local ready = now + Rules.Cooldown
assert(not Rules.allowed(now, ready, 3, false, true))
assert(Rules.allowed(ready, ready, 3, false, true))
for _, case in { { 0, 1, 0, 4 }, { -1, 0, -4, 0 }, { 0, 0, 0, 4 }, { 3, 4, 2.4, 3.2 } } do
	local x, y, z = Rules.outsideOffset(case[1], case[2])
	assert(math.abs(x - case[3]) < 0.00001 and y == 0.8 and math.abs(z - case[4]) < 0.00001)
end
print("PASS interior distance, vehicle, cooldown, entry and exit rules")
