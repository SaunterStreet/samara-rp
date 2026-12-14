--!strict
local R = require("../../src/server/game/WeeklyRankRules")
local Index = require("../../src/server/data/WeeklyOrderedIndex")
local Archive = require("../../src/server/game/WeeklyRankArchive")
local monday = 1772409600 -- 2026-03-02, UTC Monday 00:00.
assert(os.date("!%w", monday) == "1", "fixture starts on UTC Monday")
local week = R.week(monday)
assert(
	R.start(week) == monday
		and R.week(monday - 1) == week - 1
		and R.week(monday + 604799) == week
		and R.week(monday + 604800) == week + 1,
	"UTC week partitions at the next Monday"
)
local function profile(c: number, t: number): any
	return { Balance = 55, Career = { Operations = { Courier = c, Taxi = t, CarCourier = 2 } } }
end
local previous, data = profile(3, 7), profile(4, 8)
data.Career.Operations.CarCourier = 3
R.reconcile(data, previous, monday)
local scores = data.WeeklyRanking.Weeks[tostring(week)]
assert(
	scores.Couriers == 2 and scores.Taxi == 1 and data.Balance == 55,
	"only two courier and one taxi receipts posted"
)
R.reconcile(data, data, monday)
assert(scores.Couriers == 2 and scores.Taxi == 1, "confirmed counters replay safely")
assert(
	R.onTime("Tram", 400, 30) and not R.onTime("Tram", 400, 80) and not R.onTime("Bus", 0, 1),
	"length and arrival time determine punctuality"
)
R.driver(data, monday, 3, 3, 2)
local packed = R.encode(scores, "Drivers")
local row = R.row(123, packed, "Drivers")
assert(
	row.Passengers == 3 and row.Stops == 3 and row.OnTime == 2 and row.UserId == 123,
	"packed route metrics round trip"
)
assert(R.valid(nil) and R.valid(data.WeeklyRanking), "old profiles and complete counters validate")
local largest = { Passengers = 99999, OnTime = 99999, Stops = 99999 }
local max = R.row(123, R.encode(largest, "Drivers"), "Drivers")
assert(
	max.Passengers == 99999 and max.OnTime == 99999 and max.Stops == 99999,
	"maximum counters stay integer exact"
)
R.driver(data, monday + 604800, 1, 1, 0)
assert(
	data.WeeklyRanking.Weeks[tostring(week + 1)].Passengers == 1 and scores.Passengers == 3,
	"first receipt of new week leaves old counters intact"
)
local memory = Index.memory()
for uid = 1, 13 do
	memory.raise(week, "Couriers", uid, uid)
end
memory.raise(week, "Couriers", 12, 6)
memory.raise(week, "Couriers", 12, 12)
assert(
	#memory.top(week, "Couriers") == 10
		and memory.top(week, "Couriers")[1].UserId == 13
		and memory.top(week, "Couriers")[2].Value == 12,
	"only the best ten rank and duplicate projection cannot lower score"
)
assert(
	#memory.top(week + 1, "Couriers") == 0 and #memory.top(week, "Taxi") == 0,
	"each weekly category has an isolated page"
)
local values = {}
local journal: any = {}
function journal:get(k: string)
	return values[k]
end
function journal:update(k: string, f: any)
	values[k] = f(values[k])
	return values[k]
end
local inFlight = true
local a = Archive.new(memory, journal, R, function()
	return inFlight
end)
local offline = R.empty()
offline.Couriers = 12
assert(
	a:resolve(week, 12, offline) == nil and next(values) == nil,
	"a page with pending scores stays open"
)
inFlight = false
assert(a:resolve(week, 12, offline).Couriers, "absent player returns and claims")
local other = R.empty()
other.Couriers = 2
local b = Archive.new(memory, journal, R, function()
	return false
end)
assert(b:resolve(week, 2, other).Couriers == false, "separate server consults the same top ten")
R.award(data, week, { Couriers = true })
R.award(data, week, { Couriers = true })
assert(
	data.WeeklyRanking.Badges.Couriers == week
		and data.WeeklyRanking.Weeks[tostring(week)] == nil
		and data.WeeklyRanking.Weeks[tostring(week + 1)].Passengers == 1,
	"replayed grants preserve next week's results"
)
-- Server A settled winners before server B delivered a player's durable
-- receipt. The closed page must recover that player and displace tenth place.
local originalTenth = 4
assert(a:member(week, "Couriers", originalTenth), "original tenth qualifies on first server")
local lateScore = R.empty()
lateScore.Couriers = 99
assert(b:resolve(week, 77, lateScore).Couriers, "late returning player enters an existing top ten")
assert(
	b:resolve(week, 77, lateScore).Couriers and memory.top(week, "Couriers")[1].Value == 99,
	"replayed late receipt leaves projected score unchanged"
)
a:clear()
assert(
	a:member(week, "Couriers", 77) and not a:member(week, "Couriers", originalTenth),
	"old server reads revised winner and displaced player"
)
local displaced = profile(0, 0)
R.award(displaced, week - 1, { Couriers = true })
R.award(displaced, week, { Couriers = true, Taxi = true })
R.displace(displaced, week, "Couriers")
R.displace(displaced, week, "Couriers")
assert(
	displaced.WeeklyRanking.Badges.Couriers == week - 1
		and displaced.WeeklyRanking.Badges.Taxi == week,
	"earlier win and independent category survive displacement"
)
R.displace(displaced, week - 1, "Couriers")
assert(
	displaced.WeeklyRanking.Badges.Couriers == nil and R.valid(displaced.WeeklyRanking),
	"last displaced award is cleared"
)
-- Unknown commit outcome and restart: a retry merges the same absolute score.
local attempts = 0
local uncertain = {}
function uncertain:get(k)
	return journal:get(k)
end
function uncertain:update(k, transform)
	local v = journal:update(k, transform)
	attempts += 1
	if attempts == 1 then
		error("reply lost after writing winners")
	end
	return v
end
lateScore.Couriers = 102
local c = Archive.new(memory, uncertain, R, function()
	return false
end)
assert(not pcall(function()
	c:resolve(week, 88, lateScore)
end), "injected journal failure reached the caller")
assert(
	c:resolve(week, 88, lateScore).Couriers and c:member(week, "Couriers", 77),
	"retry observes the durable merged result"
)
local failRead = {
	raise = function() end,
	top = function()
		return {}
	end,
}
assert(
	Archive.new(failRead, journal, R, function()
		return false
	end):resolve(week + 1, 77, offline) == nil,
	"eventually consistent sorted read cannot seal an incomplete week"
)
local missing = R.empty()
missing.Taxi = 11
local delayed = Archive.new(
	{
		raise = function()
			error("stored outcome unknown")
		end,
		top = function()
			return {}
		end,
	},
	journal,
	R,
	function()
		return false
	end
)
assert(not pcall(function()
	delayed:resolve(week, 2, missing)
end), "failed global write protects the pending profile receipt")
assert(data.Balance == 55 and R.valid(data.WeeklyRanking), "settlement preserves money and schema")
print(
	"PASS weekly ranks: UTC Monday boundary, authoritative deltas, route punctuality, monotonic index, top ten, offline award recovery"
)
