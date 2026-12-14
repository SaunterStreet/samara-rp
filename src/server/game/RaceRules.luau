--!strict
-- Distances are in studs. The clock is authoritative elapsed seconds, independent of the event calendar.
export type Point = { x: number, y: number, z: number }
export type Gate = { x: number, y: number, z: number, dx: number, dz: number, span: number }
export type Course = { corners: { Point }, gates: { Gate }, perimeter: number }
export type Run = { start: number, next: number, distance: number }
export type Sample = { point: Point, time: number, lap: Run? }
export type Entry = { id: number, name: string, time: number }
local Rules = {}
local function point(row: any): Point?
	if type(row) ~= "table" then
		return nil
	end
	for i = 1, 3 do
		local n = row[i]
		if type(n) ~= "number" or not (math.abs(n) < 1e6) then
			return nil
		end
	end
	return { x = row[1], y = row[2], z = row[3] }
end
local function distance(a: Point, b: Point): number
	return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2)
end
-- The school markers describe a straight, its turn and the return parking lane.
-- Close that rectangle along the opposite aisle of the same training yard.
function Rules.course(path: any): Course?
	if type(path) ~= "table" or #path < 6 then
		return nil
	end
	local a, b, c = point(path[1]), point(path[4]), point(path[5])
	if not a or not b or not c then
		return nil
	end
	local ab, bc = distance(a, b), distance(b, c)
	if
		ab < 55
		or bc < 32
		or math.abs((b.x - a.x) * (c.x - b.x) + (b.z - a.z) * (c.z - b.z)) / (ab * bc) > 0.35
	then
		return nil
	end
	local corners = { a, b, c, { x = c.x + a.x - b.x, y = c.y + a.y - b.y, z = c.z + a.z - b.z } }
	local gates: { Gate } = {}
	for i, p in corners do
		local q = corners[i % #corners + 1]
		local len = distance(p, q)
		table.insert(gates, {
			x = (p.x + q.x) / 2,
			y = (p.y + q.y) / 2,
			z = (p.z + q.z) / 2,
			dx = (q.x - p.x) / len,
			dz = (q.z - p.z) / len,
			span = 11,
		})
	end
	return { corners = corners, gates = gates, perimeter = 2 * (ab + bc) }
end
local function alongCourse(course: Course, p: Point): boolean
	for i, a in course.corners do
		local b = course.corners[i % #course.corners + 1]
		local x, z = b.x - a.x, b.z - a.z
		local t = math.clamp(((p.x - a.x) * x + (p.z - a.z) * z) / (x * x + z * z), 0, 1)
		if
			(p.x - a.x - t * x) ^ 2 + (p.z - a.z - t * z) ^ 2 <= 18 ^ 2
			and math.abs(p.y - a.y - t * (b.y - a.y)) <= 8
		then
			return true
		end
	end
	return false
end
local function crossing(g: Gate, a: Point, b: Point): number?
	local before = (a.x - g.x) * g.dx + (a.z - g.z) * g.dz
	local after = (b.x - g.x) * g.dx + (b.z - g.z) * g.dz
	if before >= 0 or after < 0 then
		return nil
	end
	local t = -before / (after - before)
	local side = -(a.x + (b.x - a.x) * t - g.x) * g.dz + (a.z + (b.z - a.z) * t - g.z) * g.dx
	if math.abs(side) > g.span or math.abs(a.y + (b.y - a.y) * t - g.y) > 8 then
		return nil
	end
	return t
end
function Rules.sample(
	course: Course,
	old: Sample?,
	p: Point,
	now: number
): (Sample, string?, number?)
	local state: Sample = { point = p, time = now, lap = nil }
	if not old then
		return state, nil, nil
	end
	local dt, moved = now - old.time, distance(old.point, p)
	local run = old.lap
	if
		dt <= 0
		or dt > 2
		or moved > dt * 95 + 4
		or not alongCourse(course, p)
		or (run and now - run.start > 240)
	then
		return state, if run then "Reset" else nil, nil
	end
	local expected = if run then run.next else 1
	local fraction = crossing(course.gates[expected], old.point, p)
	if run then
		for i, g in course.gates do
			if i ~= expected and crossing(g, old.point, p) then
				return state, "Reset", nil
			end
		end
	end
	if not fraction then
		if run then
			run.distance += moved
			state.lap = run
		end
		return state, nil, nil
	end
	local at = old.time + dt * fraction
	if not run then
		state.lap = { start = at, next = 2, distance = moved * (1 - fraction) }
		return state, "Start", nil
	elseif expected ~= 1 then
		run.next = expected % #course.gates + 1
		run.distance += moved
		state.lap = run
		return state, "Gate", nil
	end
	local elapsed = at - run.start
	if
		run.distance + moved * fraction < course.perimeter * 0.63
		or elapsed < course.perimeter / 83
	then
		return state, "Reset", nil
	end
	state.lap = { start = at, next = 2, distance = moved * (1 - fraction) }
	return state, "Finish", math.round(elapsed * 100) / 100
end
function Rules.record(best: { [number]: Entry }, id: number, name: string, time: number): boolean
	local previous = best[id]
	if previous and previous.time <= time then
		return false
	end
	best[id] = { id = id, name = name, time = time }
	return true
end
function Rules.ranking(best: { [number]: Entry }): { Entry }
	local list = {}
	for _, row in best do
		table.insert(list, row)
	end
	table.sort(list, function(a, b)
		return a.time < b.time or (a.time == b.time and a.id < b.id)
	end)
	return list
end
function Rules.reward(data: any, eventStart: number): (boolean, string)
	if not data.DailyQuests then
		return false, "ProfileBusy"
	end
	if (data.DailyQuests.LastCityEvent or 0) >= eventStart then
		return true, "WeekendAlreadyPaid"
	end
	if data.Balance + 240 > 1e9 then
		return false, "MoneyLimit"
	end
	data.DailyQuests.LastCityEvent = eventStart
	data.Balance += 240
	return true, "WeekendCompleted"
end
return table.freeze(Rules)
