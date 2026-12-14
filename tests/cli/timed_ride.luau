--!strict
local taxiFare = require("../../src/server/game/TaxiFare")
local liveRate = { Base = 80, Maximum = 200, StudsPerRuble = 12 }
assert(taxiFare.quote(0, liveRate) == 80)
assert(taxiFare.quote(11.999, liveRate) == 80 and taxiFare.quote(12, liveRate) == 81)
assert(taxiFare.quote(650, liveRate) == 134, "Two-player Sadovaya fare regression")
assert(taxiFare.quote(1440, liveRate) == 200 and taxiFare.quote(10000, liveRate) == 200)
assert(taxiFare.quote(36, { Base = 20, Maximum = 90, StudsPerRuble = 6 }) == 26)
local rules = require("../../src/server/game/TimedRideRules")
local line = { Stops = { { Id = "a" }, { Id = "b" }, { Id = "c" } } }
assert(not rules.destination(line, "c", "a"), "Reverse travel past the terminus must be rejected")
assert(rules.destination(line, "a", "b") == line.Stops[2], "Expected the downstream stop")
assert(
	not rules.destination(line, "a", "a")
		and not rules.destination(line, "z", "b")
		and not rules.destination(nil, "a", "c"),
	"Invalid origin or destination"
)
local work = {
	stop = 2,
	progress = 240,
	stops = {
		{ Id = "a", Progress = 0, Dwell = 4 },
		{ Id = "b", Progress = 300, Dwell = 5 },
		{ Id = "c", Progress = 600, Dwell = 6 },
	},
}
assert(rules.approach(work, "a") == nil, "This driver has already passed the rider")
local distance, seconds = rules.approach(work, "c")
assert(distance == 360 and seconds == 20, "Wait time must include the intermediate stop")
work.progress = 301
local atStop, waiting = rules.approach(work, "b")
assert(atStop == 0 and waiting == 0, "Doors at this platform mean no remaining travel time")
assert(
	rules.step(41, 40, true, true) == "Live" and rules.step(40, 40, false, false) == "Cancel",
	"Driver availability and cancellation have priority"
)
assert(
	rules.step(39.9, 40, true, false) == "Wait" and rules.step(40, 40, true, false) == "Depart",
	"A fallback may depart only after its timer"
)
assert(rules.available({}, false, 15, false, false), "Player at the platform should be eligible")
for _, key in
	{
		"job",
		"factoryJob",
		"occupation",
		"transportJob",
		"taxiShift",
		"transitRide",
		"exam",
		"testDrive",
		"refuel",
		"profileChanging",
		"arrivalActive",
	}
do
	assert(
		not rules.available({ [key] = true }, false, 0, false, false),
		"An active activity must block booking"
	)
end
assert(
	not rules.available({}, true, 1, false, false)
		and not rules.available({}, false, 15.1, false, false),
	"Debt or leaving the platform must block booking"
)
assert(
	not rules.available({}, false, 0, true, false)
		and not rules.available({}, false, 0, false, true),
	"Seats and interiors must block booking"
)
local wallet: any = { Balance = 120, TransitReceipts = {} }
local target = { Name = "Литейная", X = 10.2, Y = 1.78, Z = -65.5 }
local invalid = table.clone(target)
invalid.Y = -500
assert(not rules.purchase(wallet, "taxi-test", "Taxi", 120, invalid) and wallet.Balance == 120)
invalid.Y = 0 / 0
assert(not rules.validDestination(invalid))
assert(not rules.purchase(wallet, "taxi-test", "Taxi", 121, target) and not rules.arrival(wallet))
assert(rules.purchase(wallet, "taxi-test", "Taxi", 120, target) and wallet.Balance == 0)
assert(rules.purchase(wallet, "taxi-test", "Taxi", 120, target) and wallet.Balance == 0)
assert(not rules.purchase(wallet, "taxi-test", "Bus", 25, target))
assert(
	not rules.purchase(wallet, "other-id", "Bus", 25, target),
	"One outstanding delivery per person"
)
-- Simulate restoring a saved profile after the debit is committed but before movement,
-- or before the server receives the reply to its acknowledgement.
local saved = { Balance = wallet.Balance, TransitReceipts = table.clone(wallet.TransitReceipts) }
local id, receipt = rules.arrival(saved)
assert(id == "taxi-test" and receipt.Target.X == 10.2 and receipt.Amount == 120)
saved.TransitReceipts["old-ride"] = { Kind = "Bus", Amount = 40, State = "Pending" }
assert(not rules.acknowledge(saved, "old-ride"), "Normal fare recovery owns legacy holds")
assert(rules.acknowledge(saved, id :: string) and rules.acknowledge(saved, id :: string))
assert(saved.Balance == 0 and not rules.arrival(saved) and saved.TransitReceipts["old-ride"])
local full: any = { Balance = 200, TransitReceipts = {} }
for n = 1, 16 do
	full.TransitReceipts[tostring(n)] = { Kind = "Bus", Amount = 25, State = "Pending" }
end
assert(not rules.purchase(full, "fare-test", "Tram", 25, target) and full.Balance == 200)
print(
	"PASS timed ride destinations, driver priority, departure, restrictions, atomic fare purchase and recoverable delivery"
)
