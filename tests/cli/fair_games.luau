--!strict
local P = require("../../src/shared/world/FairPlay")
local B = require("../../src/server/game/BusinessRules")
assert(
	P.hit("Rings", 2, nil, 0.8) and not P.hit("Rings", 2, nil, 0),
	"centre peg only scores inside its window"
)
assert(
	not P.hit("Rings", 1, nil, -0.1)
		and P.hit("Balloons", 3, 3, 0.3)
		and not P.hit("Balloons", 3, 5, 0.3),
	"release time and selected balloon are validated"
)
local d: any = { Balance = 240 }
local won, result = B.fairPrize(d, "Rings", 1700000000)
assert(won and result == "Won" and d.Balance == 300, "fixed ring reward")
local _, retry = B.fairPrize(d, "Rings", 1700000000)
assert(retry == "Practice" and d.Balance == 300, "no duplicate reward")
assert(
	B.fairPrize(d, "Balloons", 1700000000) and d.Balance == 370,
	"other attraction pays its own prize"
)
B.fairPrize(d, "Rings", 1699000000)
assert(d.Balance == 370 and B.validProfile(d.Business), "older fair cannot pay after reconnect")
assert(B.fairPrize(d, "Rings", 1700600000) and d.Balance == 430, "a later fair has a fresh prize")
local restored = { Balance = 100 }
B.retainSerial(d, restored)
assert(
	B.validProfile(restored.Business)
		and select(2, B.fairPrize(restored, "Rings", 1700600000)) == "Practice",
	"old saves cannot replay finished fair awards"
)
local full = { Balance = 1000000000 }
assert(
	not B.fairPrize(full, "Rings", 1700000000) and not full.Business.FairAwards,
	"full wallet leaves the prize redeemable"
)
print(
	"PASS fair ring timing, balloon choices, per-attraction fixed prizes, repeat/rejoin, old awards and wallet limit"
)
