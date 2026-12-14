--!strict
-- UTC and all award decisions belong to the server. Old profiles have no Today field.
local R = {}
local limit = 1000000000
local cash = { 200, 250, 300, 350, 400, 450 }
local milestones = if game
	then require(game.ReplicatedStorage.Shared.civic.WorkBadges)
	else require("../../shared/civic/WorkBadges")
local known = {}
for _, id in milestones do
	known[id] = true
end
local categories = if game
	then require(game.ReplicatedStorage.Shared.civic.WeeklyCategories)
	else require("../../shared/civic/WeeklyCategories")
local weekly = {}
for _, category in categories do
	local id = "Weekly" .. category
	known[id], weekly[id] = true, category
end
local tramLines = { Tram1 = true, Tram2 = true, Tram3 = true, Tram4 = true }
local jobs = {
	Factory = "FactorySort",
	Builder = "construction",
	PostWorker = "postal",
	Mechanic = "mechanic",
	TaxiDriver = "Taxi",
	BusDriver = "Bus",
	TramDriver = "Tram",
	MinibusDriver = "Minibus",
	TrolleyDriver = "Trolley",
	Cleaner = "Sanitation",
	Freight = "CarCourier",
}
local function integer(value: any, low: number, high: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end
local function count(values: any): number
	local n = 0
	for _, yes in values or {} do
		if yes then
			n += 1
		end
	end
	return n
end
local function flags(values: any, allowed: any): boolean
	if type(values) ~= "table" then
		return false
	end
	for id, yes in values do
		if not allowed[id] or yes ~= true then
			return false
		end
	end
	return true
end
function R.unlocked(data: any): boolean
	return data ~= nil and data.Career ~= nil and (data.Career.Earned or 0) > 0
end
local function state(data: any, day: number): any
	if not data.Today then
		data.Today = {
			Visits = 0,
			LastClaim = -1,
			Since = day,
			Marks = {},
			Lines = {},
			Passengers = 0,
			Deliveries = 0,
			DeliveryDay = -1,
			Hosted = false,
		}
	end
	return data.Today
end
function R.valid(v: any): boolean
	if v == nil then
		return true
	end
	return type(v) == "table"
		and integer(v.Visits, 0, limit)
		and integer(v.LastClaim, -1, 1e8)
		and (v.Visits == 0) == (v.LastClaim == -1)
		and integer(v.Since, 0, 1e8)
		and flags(v.Marks, known)
		and flags(v.Lines, tramLines)
		and integer(v.Passengers, 0, 100)
		and integer(v.Deliveries, 0, 10)
		and integer(v.DeliveryDay, -1, 1e8)
		and type(v.Hosted) == "boolean"
		and (v.Edition == nil or integer(v.Edition, 1, math.floor(v.Visits / 7)))
		and (
			v.Equipped == nil
			or v.Marks[v.Equipped] == true
			or (v.Equipped == "Calendar" and v.Visits >= 7)
		)
end
function R.amount(visits: number, slot: number): number
	return (cash[slot] or 0) + (if slot < 7 then math.min(math.floor(visits / 7), 10) * 25 else 0)
end
function R.claim(data: any, day: number): (boolean, string)
	if not R.unlocked(data) then
		return false, "Locked"
	end
	local v = state(data, day)
	if v.LastClaim >= day then
		return false, "Already"
	end
	local slot = v.Visits % 7 + 1
	local reward = R.amount(v.Visits, slot)
	if data.Balance + reward > limit or v.Visits >= limit then
		return false, "Limit"
	end
	data.Balance += reward
	v.LastClaim, v.Visits = day, v.Visits + 1
	if slot == 7 then
		v.Equipped, v.Edition = "Calendar", math.floor(v.Visits / 7)
	end
	return true, "Claimed"
end
function R.host(data: any, day: number)
	state(data, day).Hosted = true
end
function R.transit(data: any, day: number, passengers: number, line: string?)
	local v = state(data, day)
	v.Passengers = math.min(100, v.Passengers + passengers)
	if line and tramLines[line] then
		v.Lines[line] = true
	end
end
function R.reconcile(data: any, previous: any, at: number)
	if not R.unlocked(data) then
		return
	end
	local day = math.floor(at / 86400)
	local v = state(data, day)
	local ops = data.Career.Operations or {}
	local previousOps = previous.Career and previous.Career.Operations or {}
	local taxis = ops.Taxi or 0
	local newFares = math.max(0, taxis - (previousOps.Taxi or 0))
	v.Passengers = math.min(100, math.max(taxis, v.Passengers + newFares))
	local delivered = math.max(0, (ops.Courier or 0) - (previousOps.Courier or 0))
	if delivered > 0 and day >= v.DeliveryDay then
		v.Deliveries = math.min(10, (if v.DeliveryDay == day then v.Deliveries else 0) + delivered)
		v.DeliveryDay = day
	end
	local function mark(id: string, yes: boolean)
		if yes then
			v.Marks[id] = true
		end
	end
	for id, category in weekly do
		local earned = data.WeeklyRanking and data.WeeklyRanking.Badges[category] ~= nil
		v.Marks[id] = if earned then true else nil
		if v.Equipped == id and not earned then
			v.Equipped = nil
		end
	end
	mark("FirstWage", true)
	mark("TenDeliveries", (ops.Courier or 0) >= 10)
	mark("DailyTen", v.Deliveries >= 10)
	local used = if (ops.Courier or 0) > 0 then 1 else 0
	for id, op in jobs do
		local n = (ops[op] or 0) + (if id == "Factory" then ops.FactoryPack or 0 else 0)
		if n > 0 then
			used += 1
			mark(id, true)
		end
	end
	mark("ThreeJobs", used >= 3)
	mark("SixJobs", used >= 6)
	mark("Passengers100", v.Passengers >= 100)
	mark("TramNetwork", count(v.Lines) == 4)
	local lastFine = v.Since
	for _, fine in (data.RoadOrder and data.RoadOrder.Ledger) or {} do
		lastFine = math.max(lastFine, math.floor(fine.At / 86400))
	end
	local daily = data.DailyQuests or {}
	mark("SafeWeek", day - lastFine >= 7 and (daily.LoginDays or 0) >= 7 and count(data.Owned) > 0)
	mark("FirstCar", count(data.Owned) >= 1)
	mark("TwoCars", count(data.Owned) >= 2)
	local home = data.Household and data.Household.Home
	mark("NewHome", home ~= nil and home.Tenure ~= "None")
	mark("Decorator", home ~= nil and count(home.Items) >= 5)
	mark("Host", v.Hosted)
	mark("Collector", count(data.Postcards) >= 5)
	mark("Explorer", count(data.Postcards) >= 20)
	mark("PaydayWeek", (daily.DaysCompleted or 0) >= 7)
	mark("FirstWeek", v.Visits >= 7)
end
function R.canEquip(data: any, id: string): boolean
	local v = data and data.Today
	if not v then
		return false
	end
	local edition = tonumber(id:match("^Calendar:(%d+)$"))
	return v.Marks[id] == true
		or (edition ~= nil and integer(edition, 1, math.floor(v.Visits / 7)))
		or (id == "Calendar" and v.Visits >= 7)
end
function R.equip(data: any, id: string): (boolean, string)
	if not R.canEquip(data, id) then
		return false, "Locked"
	end
	local v = data.Today
	if v.Marks[id] then
		v.Equipped = id
	else
		v.Equipped, v.Edition =
			"Calendar", tonumber(id:match("^Calendar:(%d+)$")) or math.floor(v.Visits / 7)
	end
	return true, "Equipped"
end
function R.snapshot(data: any, day: number): any?
	if not R.unlocked(data) then
		return nil
	end
	local v = data.Today
	local visits = if v then v.Visits else 0
	local ready = v == nil or v.LastClaim < day
	local base = if ready then visits else visits - 1
	local amounts = {}
	for slot = 1, 7 do
		amounts[slot] = R.amount(base, slot)
	end
	local marks = if v then table.clone(v.Marks) else {}
	return {
		Day = day,
		Slot = base % 7 + 1,
		Cycle = math.floor(base / 7) + 1,
		Amounts = amounts,
		Ready = ready,
		Marks = marks,
		MarkCount = count(marks),
		Equipped = if v then v.Equipped else nil,
		Editions = math.floor(visits / 7),
		Edition = v and v.Edition,
	}
end
return table.freeze(R)
