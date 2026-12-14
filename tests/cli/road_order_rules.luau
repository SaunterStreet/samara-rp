--!strict
-- Adversarial boundaries and persistent outcomes of the server rules.
local rules = require("../../src/server/game/RoadOrderRules")
local cfg = {
	Fees = { Speed = 300, Red = 600, Disobey = 1000, Documents = 350, Arrears = 200 },
	SpeedGraceKmh = 10,
	CameraCooldown = 30,
	WarningDebt = 600,
	MandatoryStopDebt = 1500,
	SuspensionDebt = 2800,
	DetentionDebt = 5000,
	SuspensionSeconds = 900,
	DetentionSeconds = 1800,
}
local function profile(): any
	return {
		RoadOrder = rules.new(),
		Civic = { Bank = true },
		Balance = 10000,
		Owned = { volna = true },
		SelectedCar = "volna",
		Garage = { Cars = { volna = { TowSerial = 2 } } },
	}
end
local function ticket(
	data: any,
	id: string,
	reason: string,
	station: string,
	at: number,
	amount: number?
): (boolean, string)
	return rules.issue(data, {
		Id = id,
		Reason = reason,
		Station = station,
		Place = "TestCity",
		At = at,
		Amount = amount,
	}, cfg, nil)
end
assert(rules.valid(nil) and rules.valid(rules.new()))
assert(not rules.valid(false))
for _, speed in { 0, 40, 60, 69.999, 70 } do
	assert(not rules.speeding(speed, 60, cfg))
end
assert(rules.speeding(70.001, 60, cfg))
assert(rules.crossed(-3, 3, -10, 10, -8, 8, 7))
assert(rules.crossed(-2, 0, 8, 4, 7, 7, 8))
assert(not rules.crossed(0, 0, 0, 0, 0, 0, 8))
assert(not rules.crossed(3, -3, 0, 0, 0, 0, 8))
assert(not rules.crossed(-1, 1, 4.01, 4.01, 0, 0, 8))
assert(not rules.crossed(-1, 1, 0, 0, 7.01, 7.01, 8))
local d = profile()
local r = d.RoadOrder
d.LicenseB = true
d.Civic.Passport = true
assert(rules.documentCheck(d, true, 100) == nil)
assert(ticket(d, "one", "Speed", "s", 100))
assert(rules.debt(r) == 300 and rules.tier(r, cfg) == 0)
assert(rules.documentCheck(d, true, 100) == "Arrears")
assert(not rules.mandatoryStop(rules.tier(r, cfg), 40, 40, cfg))
assert(rules.documentCheck(d, false, 100) == "Documents")
d.Civic.Passport = false
assert(rules.documentCheck(d, true, 100) == "Documents")
d.Civic.Passport = true
assert(not ticket(d, "one", "Speed", "s", 131))
assert(not ticket(d, "two", "Speed", "s", 129))
assert(ticket(d, "two", "Speed", "s", 130))
assert(rules.tier(r, cfg) == 1)
assert(not rules.pay(d, "foreign"))
d.Civic.Bank = false
assert(not rules.pay(d, "two") and d.Balance == 10000 and rules.debt(r) == 600)
d.Civic.Bank = true
d.Balance = 299
assert(not rules.pay(d, "two") and d.Balance == 299 and rules.debt(r) == 600)
d.Balance = 10000
assert(rules.pay(d, "two") and d.Balance == 9700)
assert(rules.pay(d, "two") and d.Balance == 9700 and rules.debt(r) == 300)
assert(not ticket(d, "three", "Speed", "s", 132))
assert(ticket(d, "a", "Practice", "dev", 150, 1199))
assert(rules.tier(r, cfg) == 1)
assert(ticket(d, "b", "Practice", "dev2", 151, 1))
assert(rules.tier(r, cfg) == 2 and r.PurchaseHold and not rules.travelBlocked(d, 151))
assert(rules.mandatoryStop(rules.tier(r, cfg), 40, 40, cfg))
assert(rules.pay(d, "a") and r.PurchaseHold)
assert(not rules.mandatoryStop(rules.tier(r, cfg), 50, 40, cfg))
assert(rules.mandatoryStop(rules.tier(r, cfg), 51, 40, cfg))
assert(rules.pay(d, "one") and r.PurchaseHold)
assert(rules.pay(d, "b") and not r.PurchaseHold and rules.debt(r) == 0)
assert(ticket(d, "c", "Practice", "dev3", 200, 2799))
assert(rules.tier(r, cfg) == 2 and not d.Garage.Cars.volna.Impounded)
assert(ticket(d, "d", "Practice", "dev4", 201, 1))
assert(rules.tier(r, cfg) == 3 and r.SuspendedUntil == 1101)
assert(rules.travelBlocked(d, 1100) and not rules.travelBlocked(d, 1101))
assert(d.Garage.Cars.volna.Impounded and d.Garage.Cars.volna.TowSerial == 3)
assert(ticket(d, "e", "Practice", "dev5", 205, 2199) and rules.tier(r, cfg) == 3)
assert(ticket(d, "f", "Practice", "dev6", 206, 1))
assert(rules.tier(r, cfg) == 4 and r.Remaining == 1800 and rules.valid(r))
assert(rules.travelBlocked(d, 100000000))
assert(not ticket(d, "g", "Red", "x", 300))
local before = d.Balance
assert(rules.credit(d, 100) and rules.debt(r) == 4900 and d.Balance == before)
assert(not rules.serve(d, 0) and not rules.serve(d, 0.5))
assert(rules.serve(d, 752) and r.Remaining == 1048)
local function clone(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, value in v do
		t[k] = clone(value)
	end
	return t
end
local loaded = clone(d)
assert(rules.valid(loaded.RoadOrder) and loaded.RoadOrder.Remaining == 1048)
assert(rules.serve(loaded, 1048) and loaded.RoadOrder.Remaining == 0)
assert(not rules.travelBlocked(loaded, 210) and not loaded.RoadOrder.PurchaseHold)
assert(rules.debt(loaded.RoadOrder) == 0 and loaded.Garage.Cars.volna.Impounded)
assert(not rules.serve(loaded, 1) and not rules.credit(loaded, 100))
local corrupt = clone(loaded.RoadOrder)
corrupt.Ledger[1].Due = -1
assert(not rules.valid(corrupt))
corrupt = clone(loaded.RoadOrder)
corrupt.Ledger[2].Id = corrupt.Ledger[1].Id
assert(not rules.valid(corrupt))
local postDriver = profile()
assert(ticket(postDriver, "post-a", "Arrears", "housing", 250))
assert(ticket(postDriver, "post-b", "Disobey", "housing", 263))
assert(not ticket(postDriver, "post-b2", "Disobey", "housing", 264))
local many = profile()
for i = 1, 101 do
	local id = tostring(i)
	assert(ticket(many, id, "Speed", "Camera", i * 30))
	assert(rules.pay(many, id))
	many.Balance = 10000
end
assert(
	#many.RoadOrder.Ledger == 96
		and many.RoadOrder.Ledger[1].Id == "6"
		and rules.valid(many.RoadOrder)
)
print(
	"PASS road order: directional crossing, speed grace, driver cooldown, ledger, payment, tiers, impound, sentence, work credit and rejoin"
)
