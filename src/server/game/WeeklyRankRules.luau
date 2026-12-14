--!strict
local Rules = {}
local WEEK = 7 * 86400
local BASE = 100000
Rules.categories = table.freeze({ "Drivers", "Couriers", "Taxi" })
local counters = { "Passengers", "OnTime", "Stops", "Couriers", "Taxi" }
function Rules.week(at: number): number
	return math.floor((at + 3 * 86400) / WEEK)
end
function Rules.start(week: number): number
	return week * WEEK - 3 * 86400
end
function Rules.category(k: any): boolean
	return k == "Drivers" or k == "Couriers" or k == "Taxi"
end
function Rules.empty(): any
	return { Passengers = 0, OnTime = 0, Stops = 0, Couriers = 0, Taxi = 0 }
end
local function ledger(data: any): any
	if not data.WeeklyRanking then
		data.WeeklyRanking = { Weeks = {}, Badges = {} }
	end
	return data.WeeklyRanking
end
local function bucket(data: any, at: number): any
	local book = ledger(data)
	local key = tostring(Rules.week(at))
	if not book.Weeks[key] then
		book.Weeks[key] = Rules.empty()
	end
	return book.Weeks[key]
end
function Rules.valid(book: any): boolean
	if book == nil then
		return true
	end
	if type(book) ~= "table" or type(book.Weeks) ~= "table" or type(book.Badges) ~= "table" then
		return false
	end
	for key, v in book.Weeks do
		if type(key) ~= "string" or not string.match(key, "^%d+$") or type(v) ~= "table" then
			return false
		end
		for _, name in counters do
			local n = v[name]
			if type(n) ~= "number" or n % 1 ~= 0 or n < 0 or n >= BASE then
				return false
			end
		end
		if v.OnTime > v.Stops then
			return false
		end
	end
	if book.Wins ~= nil then
		if type(book.Wins) ~= "table" then
			return false
		end
		for week, categories in book.Wins do
			if
				type(week) ~= "string"
				or not string.match(week, "^%d+$")
				or type(categories) ~= "table"
			then
				return false
			end
			for category, flag in categories do
				if not Rules.category(category) or flag ~= true then
					return false
				end
			end
		end
	end
	for category, week in book.Badges do
		if not Rules.category(category) or type(week) ~= "number" or week % 1 ~= 0 or week < 0 then
			return false
		end
	end
	return true
end
function Rules.reconcile(data: any, previous: any, at: number)
	local before = previous.Career and previous.Career.Operations
	local now = data.Career and data.Career.Operations
	if not before or not now then
		return
	end
	local couriers = math.max(0, (now.Courier or 0) - (before.Courier or 0))
		+ math.max(0, (now.CarCourier or 0) - (before.CarCourier or 0))
	local taxi = math.max(0, (now.Taxi or 0) - (before.Taxi or 0))
	if couriers + taxi <= 0 then
		return
	end
	local b = bucket(data, at)
	b.Couriers = math.min(BASE - 1, b.Couriers + couriers)
	b.Taxi = math.min(BASE - 1, b.Taxi + taxi)
end
-- Compare the validated arrival against an allowance for the source route length,
-- acceleration and intersections. The first stationary platform is never scored.
function Rules.onTime(kind: string, distance: number, seconds: number): boolean
	local target = distance / (if kind == "Tram" then 20 elseif kind == "Minibus" then 23 else 19)
	return distance >= 4 and seconds >= 0 and seconds <= target + math.max(20, target * 0.40)
end
function Rules.driver(data: any, at: number, passengers: number, stops: number, punctual: number)
	if stops <= 0 or punctual < 0 or punctual > stops or passengers < 0 then
		return
	end
	local b = bucket(data, at)
	b.Passengers = math.min(BASE - 1, b.Passengers + passengers)
	b.Stops = math.min(BASE - 1, b.Stops + stops)
	b.OnTime = math.min(b.Stops, b.OnTime + punctual)
end
function Rules.subtract(a: any?, b: any?): any
	local delta = Rules.empty()
	for _, k in counters do
		delta[k] = math.max(0, (a and a[k] or 0) - (b and b[k] or 0))
	end
	return delta
end
function Rules.add(current: any, delta: any)
	for _, k in counters do
		current[k] = math.min(BASE - 1, current[k] + delta[k])
	end
end
-- Three monotonic, independently recoverable integer counters fit within 50 bits.
function Rules.encode(t: any, category: string): number
	if category == "Drivers" then
		return (t.Passengers * BASE + t.OnTime) * BASE + t.Stops
	end
	return t[category]
end
function Rules.row(userId: number, value: number, category: string): any
	local p = if category == "Drivers" then math.floor(value / (BASE * BASE)) else 0
	local t = if category == "Drivers" then math.floor(value / BASE) % BASE else 0
	local s = if category == "Drivers" then value % BASE else 0
	return {
		UserId = userId,
		Passengers = p,
		OnTime = t,
		Stops = s,
		Trips = if category == "Drivers" then 0 else value,
		Score = if category == "Drivers" then p else value,
	}
end
function Rules.award(data: any, week: number, winners: any)
	local book = ledger(data)
	book.Wins = book.Wins or {}
	local w = tostring(week)
	for _, category in Rules.categories do
		if winners[category] then
			book.Wins[w] = book.Wins[w] or {}
			book.Wins[w][category] = true
			book.Badges[category] = math.max(week, book.Badges[category] or 0)
		end
	end
	book.Weeks[tostring(week)] = nil
end
function Rules.displace(data: any, week: number, category: string)
	local book = ledger(data)
	local wins = book.Wins or {}
	local w = tostring(week)
	if wins[w] then
		wins[w][category] = nil
		if next(wins[w]) == nil then
			wins[w] = nil
		end
	end
	if book.Badges[category] == week then
		local previous: number? = nil
		for key, categories in wins do
			if categories[category] then
				previous = math.max(previous or 0, tonumber(key) :: number)
			end
		end
		book.Badges[category] = previous
	end
end
return table.freeze(Rules)
