--!strict
local R = require("../../src/server/game/RaceRules")
local path = {
	{ -653, 1, 929 },
	{ -684, 1, 929 },
	{ -714, 1, 929 },
	{ -757, 1, 929 },
	{ -757, 1, 978 },
	{
		-713,
		1,
		978,
	},
}
local course = assert(R.course(path), "Canonical school circuit is usable")
assert(
	#course.gates == 4 and course.perimeter == 306,
	"Four gates on the surveyed 306-stud perimeter"
)
assert(
	not R.course({}) and not R.course({ path[1], path[2], path[3], path[4], path[4], path[6] }),
	"Missing or degenerate school markers must disable racing"
)
local function lap(points: { { number } }, speed: number)
	local s, events, result = nil, {}, nil
	local t = 0
	for i, p in points do
		if i == 1 then
			s = R.sample(course, nil, { x = p[1], y = 3, z = p[2] }, t)
			continue
		end
		local prev = points[i - 1]
		local dx, dz = p[1] - prev[1], p[2] - prev[2]
		local dist = math.sqrt(dx * dx + dz * dz)
		local count = math.max(1, math.ceil(dist / 2))
		for j = 1, count do
			t += dist / speed / count
			local nextState, kind, time = R.sample(
				course,
				s,
				{ x = prev[1] + dx * j / count, y = 3, z = prev[2] + dz * j / count },
				t
			)
			s = nextState
			if kind then
				table.insert(events, kind)
			end
			if time then
				result = time
			end
		end
	end
	return events, result, s
end
local full =
	{ { -695, 929 }, { -757, 929 }, { -757, 978 }, { -653, 978 }, { -653, 929 }, { -708, 929 } }
local ok, t, s = lap(full, 15)
assert(
	table.concat(ok, ",") == "Start,Gate,Gate,Gate,Finish" and t == 20.4 and s.lap.next == 2,
	"A clean lap records physical elapsed time and starts a rolling retry"
)
local reverse = lap({ { -715, 929 }, { -695, 929 } }, 10)
assert(#reverse == 0, "Crossing backwards cannot start the stopwatch")
local skip, noLap = lap({ { -695, 929 }, { -709, 929 }, { -709, 978 }, { -680, 978 } }, 12)
assert(table.find(skip, "Reset") and not noLap, "Cutting across the infield resets the attempt")
local ray, noTime = lap(full, 180)
assert(not noTime and not table.find(ray, "Finish"), "Impossible speed cannot set a time")
local original = R.sample(course, nil, { x = -695, y = 3, z = 929 }, 0)
local forgery = R.sample(course, original, { x = -740, y = 3, z = 929 }, 0.05)
assert(not forgery.lap, "Teleporting across the start cannot open a lap")
local air = R.sample(course, original, { x = -710, y = 28, z = 929 }, 0.4)
assert(not air.lap, "Crossing above the arch cannot start a lap")
local lost, why = R.sample(course, s, { x = -710, y = 3, z = 929 }, s.time + 4)
assert(not lost.lap and why == "Reset", "A stale gap resets the current lap")
local best = {}
assert(
	R.record(best, 9, "Nine", 30)
		and not R.record(best, 9, "Nine", 32)
		and R.record(best, 9, "Nine", 28),
	"Only a faster lap replaces a previous best"
)
assert(
	R.record(best, 12, "Twelve", 28) and R.record(best, 10, "Ten", 26),
	"Distinct racers retain their own personal records"
)
local board = R.ranking(best)
assert(
	#board == 3 and board[1].id == 10 and board[2].id == 9 and board[3].id == 12,
	"Rank by time with a deterministic tie break"
)
local data = { Balance = 75, DailyQuests = {} }
assert(R.reward(data, 123) and data.Balance == 315, "First completion pays the fixed amount")
assert(R.reward(data, 123) and data.Balance == 315, "Repeat laps cannot collect a second prize")
local rich = { Balance = 1e9, DailyQuests = {} }
assert(
	not R.reward(rich, 123) and rich.DailyQuests.LastCityEvent == nil,
	"Reject overflow without marking the event paid"
)
print(
	"Weekend race: authored circuit, rolling laps, allowed direction, course and clock bounds, best scores and idempotent prize OK"
)
