--!strict
local R = require("../../src/server/game/TodayRules")
local data: any = { Balance = 100, Career = { Earned = 0, Operations = {} } }
assert(R.valid(nil) and not R.claim(data, 40) and not data.Today, "no award before first wage")
data.Career.Earned = 742
assert(R.claim(data, 40) and data.Balance == 300, "first visit grants 200")
assert(
	not R.claim(data, 40) and not R.claim(data, 39) and data.Balance == 300,
	"same or older day cannot pay"
)
assert(R.snapshot(data, 44).Slot == 2, "skipped visits preserve the next slot")
for day = 44, 49 do
	assert(R.claim(data, day), "subsequent visit accepted")
end
assert(
	data.Today.Visits == 7 and data.Today.Equipped == "Calendar",
	"day seven issues a wearable edition"
)
assert(
	R.snapshot(data, 49).Slot == 7 and R.snapshot(data, 49).Cycle == 1,
	"claimed cycle remains in view"
)
assert(
	R.snapshot(data, 50).Slot == 1 and R.snapshot(data, 50).Amounts[1] == 225,
	"next cycle offers a new reward"
)
assert(not R.equip(data, "Explorer"), "unearned badge cannot be equipped")
data.Career.Operations.Courier = 10
R.transit(data, 49, 98, "Tram1")
data.Career.Operations.Taxi = 2
for _, id in { "Tram2", "Tram3", "Tram4", "Injected" } do
	R.transit(data, 49, 0, id)
end
R.host(data, 49)
R.reconcile(data, { Career = { Operations = {} } }, 49 * 86400)
assert(
	R.valid(data.Today)
		and data.Today.Marks.Host
		and data.Today.Marks.TramNetwork
		and data.Today.Marks.Passengers100
		and data.Today.Marks.DailyTen
		and R.equip(data, "FirstWage"),
	"server observations unlock the matching badges"
)
assert(
	data.Today.Passengers == 100,
	"two completed taxi fares count alongside confirmed transit passengers"
)
assert(not data.Today.Lines.Injected, "unregistered tram line ignored")
for day = 50, 56 do
	assert(R.claim(data, day), "second week gift")
end
assert(
	data.Today.Edition == 2 and R.equip(data, "Calendar:1") and data.Today.Edition == 1,
	"both editions remain wearable"
)
assert(not R.canEquip(data, "Calendar:3"), "future edition is locked")
assert(not R.equip(data, "WeeklyCouriers"), "unearned weekly badge is locked")
data.WeeklyRanking = { Badges = { Couriers = 2 } }
R.reconcile(data, data, 56 * 86400)
assert(
	R.equip(data, "WeeklyCouriers")
		and R.valid(data.Today)
		and R.snapshot(data, 56).Marks.WeeklyCouriers
)
data.WeeklyRanking.Badges.Couriers = nil
R.reconcile(data, data, 56 * 86400)
assert(
	data.Today.Equipped == nil and not R.canEquip(data, "WeeklyCouriers"),
	"removed award cannot remain displayed"
)
data.Today.Marks.Injected = true
assert(not R.valid(data.Today), "unknown badge rejected on load")
print("PASS daily calendar, milestones, retries, skipped days, cycles and equipment")
