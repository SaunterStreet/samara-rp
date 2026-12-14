--!strict
local Rules = {}
Rules.Bonus = 160
function Rules.valid(last: any): boolean
	return last == nil or (type(last) == "number" and last >= 0 and last < 4e9 and last % 1 == 0)
end
function Rules.completed(
	start: number,
	finish: number,
	now: number,
	from: string?,
	to: string?,
	travelled: number
): boolean
	return now >= start
		and now < finish
		and from ~= nil
		and to ~= nil
		and from ~= to
		and travelled >= 40
end
-- A physical departure can precede the durable "Boarded" acknowledgement.
function Rules.depart(ride: any, event: any, now: number)
	if
		ride.kind ~= "Tram"
		or not ride.record.PlayerDriver
		or ride.closingMode
		or (ride.phase ~= "Riding" and ride.phase ~= "MarkingBoarded" and ride.phase ~= "Boarding")
		or ride.seat.Occupant ~= ride.human
		or ride.human.Health <= 0
		or now < event.start
		or now >= event.finish
		or ride.nightPaid == event.start
		or (ride.nightEarned and ride.nightPaid ~= ride.nightEarned)
	then
		return
	end
	ride.nightLeg =
		{ start = event.start, from = ride.nightStop or ride.boardStop, distance = ride.traveled }
end
-- Called only after the passenger service confirms a live, stationary arrival
-- with the same seated rider. Keep the proof if the profile is still busy.
function Rules.observe(ride: any, event: any, now: number): boolean
	local leg = ride.nightLeg
	if
		not leg
		or leg.start ~= event.start
		or not Rules.completed(
			leg.start,
			event.finish,
			now,
			leg.from,
			ride.record.currentStop,
			ride.traveled - leg.distance
		)
	then
		return false
	end
	ride.nightEarned = leg.start
	ride.nightLeg = nil
	return true
end
function Rules.pay(data: any, start: number): (boolean, string)
	if (data.LastNightTram or 0) >= start then
		return true, "AlreadyRode"
	end
	if data.Balance > 1e9 - Rules.Bonus then
		return false, "MoneyLimit"
	end
	data.Balance += Rules.Bonus
	data.LastNightTram = start
	return true, "NightTramBonus"
end
-- Foreground payout requires a durable ticket. Close and payout share the
-- event stamp, even though their profile operation IDs are different.
function Rules.payTicket(data: any, id: string, start: number): (boolean, string)
	local receipt = data.TransitReceipts and data.TransitReceipts[id]
	if not receipt or receipt.Kind ~= "Tram" or receipt.State ~= "Boarded" then
		return false, "NoBoardedTram"
	end
	return Rules.pay(data, start)
end
function Rules.closeReceipt(data: any, id: string, mode: string, earned: number?): (boolean, string)
	local paid = false
	if earned and mode ~= "Refund" then
		local _, why = Rules.payTicket(data, id, earned)
		paid = why == "NightTramBonus"
	end
	data.TransitReceipts[id] = nil
	return true, if paid then "NightTramBonus" else "Transit" .. mode
end
return table.freeze(Rules)
