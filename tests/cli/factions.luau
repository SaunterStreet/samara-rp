--!strict
local R = require("../../src/server/game/FactionRules")
local f = R.new(1000)
assert(R.valid(f) and R.protected(f, 10000))
assert(not R.apply(f, "DPS", 2, 0, 1500) and not R.apply(f, "DPS", 10, 4, 1500))
assert(R.apply(f, "DPS", 3, 3, 1010) and R.protected(f, 1599) and not R.protected(f, 1600))
assert(not R.canStop(f, 1600, false, true, 3) and not R.canStop(f, 1600, true, false, 3))
local ev = { At = 1600, Reason = "Speed" }
assert(
	not R.fine(f, 1600, ev, false, true, true, 2) and not R.fine(f, 1600, nil, true, true, true, 2)
)
assert(R.fine(f, 1600, ev, true, true, true, 2) and not R.fine(f, 1601, ev, true, true, true, 2))
assert(
	not R.fine(f, 1900, ev, true, true, true, 2)
		and R.fine(f, 1900, { At = 1900, Reason = "Red" }, true, true, true, 2)
)
local d = { Faction = f, Balance = 0, Career = { XP = 0, Earned = 0 } }
assert(
	R.reward(d, "job:1", -1, 1730, 1.5, "DPS") and not R.reward(d, "job:1", -1, 1731, 1.5, "DPS")
)
assert(d.Balance == 51 and d.Career.Earned == 51 and d.Career.XP == 5)
assert(R.rank(4) == 1 and R.rank(5) == 2 and R.rank(15) == 3 and R.rank(35) == 4)
assert(not R.report(f, "foreign", -1, 1801))
assert(
	R.note(f, "contact", "Stopped", -1, 1800)
		and R.report(f, "contact", -1, 1801)
		and not R.report(f, "contact", -1, 1802)
)
assert(
	f.Strikes == 0 and not R.strike(f, "wrong:1", -1, 1803) and not R.strike(f, "wrong:1", -1, 1803)
)
assert(not R.strike(f, "wrong:2", -1, 1804) and R.strike(f, "wrong:3", -1, 1805) and f.Role == "")
assert(not R.apply(f, "Clerk", 8, 0, 1806) and R.apply(f, "Clerk", 8, 0, 3606))
assert(
	R.crash(50, 3, 0.3, true)
		and not R.crash(65, 38, 0.4, false)
		and not R.crash(40, 27, 0.25, true)
)
assert(
	R.delivered(5, 9, 80, true, true)
		and not R.delivered(5, 8, 5, true, true)
		and not R.delivered(5, 15, 75, true, false)
)
local reporter = R.new(0)
assert(R.note(reporter, "case", "ByStopped", 99, 1200))
assert(R.note(reporter, "case:docs", "ByInspected", 99, 1201))
assert(#R.reportable(reporter, 1300) == 1 and R.file(reporter, "case:docs", 1300))
assert(#R.reportable(reporter, 1301) == 0 and not R.file(reporter, "case", 1302))
local legacy = R.new(0)
R.note(legacy, "case", "ByStopped", 99, 1200)
R.note(legacy, "filed:case:docs", "Filed", 99, 1250)
assert(#R.reportable(legacy, 1300) == 0)
assert(R.valid(f))
print(
	"Faction rules: consent, seniority, caps, wages, enforcement, verified reports, rescue passed"
)
