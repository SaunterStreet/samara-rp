--!strict
local S = require("../../src/server/game/NightTramRules")
assert(
	S.completed(600, 2400, 1000, "PlatformA", "PlatformB", 45),
	"Complete distinct stops and a valid distance inside the event"
)
for _, p in { { 599, 50, "B" }, { 2400, 50, "B" }, { 1000, 39, "B" }, { 1000, 49, "A" } } do
	assert(
		not S.completed(600, 2400, p[1], "A", p[3], p[2]),
		"Invalid timing, distance or repeated stop rejected"
	)
end
local wallet = { Balance = 400 }
assert(S.pay(wallet, 600) and wallet.Balance == 560, "First completed night leg pays once")
local reloaded = table.clone(wallet)
assert(
	S.pay(reloaded, 600) and S.pay(reloaded, 30) and reloaded.Balance == 560,
	"Profile reload and past events do not pay twice"
)
reloaded.Balance = 1e9
assert(
	not S.pay(reloaded, 1300) and reloaded.LastNightTram == 600,
	"Wallet limit preserves the previous event stamp"
)
reloaded.Balance = 300
assert(S.pay(reloaded, 1300) and reloaded.Balance == 460, "Freed wallet accepts new event")
assert(
	S.valid(nil) and S.valid(600) and not S.valid(-1) and not S.valid(0 / 0),
	"Event stamp validation"
)
print("PASS real night-tram leg, UTC boundaries, per-event bonus, rejoin and wallet limit")

local function boarded(): any
	local human = { Health = 100 }
	return {
		kind = "Tram",
		record = { PlayerDriver = {}, currentStop = "B" },
		phase = "MarkingBoarded",
		seat = { Occupant = human },
		human = human,
		boardStop = "A",
		traveled = 10,
	}
end
local function ticket(balance: number): any
	return { Balance = balance, TransitReceipts = { first = { Kind = "Tram", State = "Boarded" } } }
end
local event = { start = 600, finish = 2400 }
local ride = boarded()
S.depart(ride, event, 601)
assert(
	ride.nightLeg and ride.nightLeg.from == "A",
	"A seated departure is recorded while boarding is saving"
)
ride.traveled = 49
assert(not S.observe(ride, event, 700), "A short leg cannot be banked")
ride.traveled = 51
assert(
	S.observe(ride, event, 710) and ride.nightEarned == 600 and not ride.nightLeg,
	"Successful arrival captures proof before initiating a write"
)
-- A stop and another departure can both precede completion of the boarding write.
S.depart(ride, event, 730)
assert(
	ride.nightEarned == 600 and not ride.nightLeg,
	"An ongoing boarding acknowledgement cannot erase earned proof"
)
for _, change in
	{
		function(r)
			r.phase = "Charging"
		end,
		function(r)
			r.phase = "Closing"
		end,
		function(r)
			r.record.PlayerDriver = nil
		end,
		function(r)
			r.seat.Occupant = nil
		end,
		function(r)
			r.human.Health = 0
		end,
		function(r)
			r.kind = "Bus"
		end,
	}
do
	local bad = boarded()
	change(bad)
	S.depart(bad, event, 610)
	assert(not bad.nightLeg, "Invalid rider, seat, vehicle or phase cannot start a leg")
end
for _, paidFirst in { false, true } do
	local data = ticket(600)
	if paidFirst then
		assert(S.payTicket(data, "first", 600), "Foreground payout uses a boarded ticket")
	end
	local closed, reason = S.closeReceipt(data, "first", "Complete", ride.nightEarned)
	assert(
		closed and reason == (if paidFirst then "TransitComplete" else "NightTramBonus"),
		"Close reports a bonus only if it performed the credit"
	)
	assert(
		not data.TransitReceipts.first and data.LastNightTram == 600 and data.Balance == 760,
		"Both write orders close the ticket and award the same amount"
	)
	assert(
		not S.payTicket(data, "first", 600) and data.Balance == 760,
		"A late foreground operation cannot pay against a closed ticket"
	)
	-- A new ticket or replay cannot earn a second bonus in the same event.
	data.TransitReceipts.second = { Kind = "Tram", State = "Boarded" }
	assert(
		S.closeReceipt(data, "second", "Complete", 600) and data.Balance == 760,
		"Second ticket in the same event cannot reward again"
	)
end
local maxed = ticket(1e9)
assert(not S.payTicket(maxed, "first", 600), "Full wallet rejects the foreground credit")
assert(
	S.closeReceipt(maxed, "first", "Complete", 600),
	"Full wallet does not block closing the boarded ticket"
)
assert(
	maxed.Balance == 1e9 and not maxed.TransitReceipts.first and not maxed.LastNightTram,
	"Capped balance and event stamp remain unchanged"
)
for _, mode in { "Refund", "Consume" } do
	local pending = ticket(430)
	pending.TransitReceipts.first.State = "Pending"
	assert(not S.payTicket(pending, "first", 600), "Unconfirmed ticket is ineligible")
	assert(
		S.closeReceipt(pending, "first", mode, 600) and pending.Balance == 430,
		"Cancelling an unconfirmed ticket does not pay"
	)
end
print(
	"PASS physical departure during fare write, competing settlement, payout replay and full-wallet exit"
)
