--!strict
-- All fiscal changes take place inside the owning ProfileStore transaction.
local R = {}
local reasons =
	{ Speed = true, Red = true, Disobey = true, Documents = true, Arrears = true, Practice = true }
local function whole(n: any, min: number, max: number): boolean
	return type(n) == "number" and n % 1 == 0 and n >= min and n <= max
end
function R.new(): any
	return { Version = 1, Ledger = {}, SuspendedUntil = 0, Remaining = 0, Revision = 0 }
end
function R.valid(v: any): boolean
	if v == nil then
		return true
	end
	if
		type(v) ~= "table"
		or v.Version ~= 1
		or (v.PurchaseHold ~= nil and type(v.PurchaseHold) ~= "boolean")
		or not whole(v.Remaining, 0, 1800)
		or not whole(v.SuspendedUntil, 0, 1e11)
		or not whole(v.Revision, 0, 1e11)
		or type(v.Ledger) ~= "table"
		or #v.Ledger > 96
	then
		return false
	end
	local seen = {}
	for index, row in v.Ledger do
		if
			not whole(index, 1, #v.Ledger)
			or type(row) ~= "table"
			or type(row.Id) ~= "string"
			or #row.Id > 70
			or seen[row.Id]
			or not reasons[row.Reason]
			or type(row.Station) ~= "string"
			or #row.Station > 120
			or type(row.Place) ~= "string"
			or #row.Place > 180
			or not whole(row.At, 0, 1e11)
			or not whole(row.Amount, 1, 100000)
			or not whole(row.Due, 0, row.Amount)
			or (row.Limit ~= nil and not whole(row.Limit, 1, 400))
			or (row.Speed ~= nil and not whole(row.Speed, 0, 2000))
		then
			return false
		end
		seen[row.Id] = true
	end
	return true
end
function R.debt(v: any): number
	local total = 0
	if v then
		for _, f in v.Ledger do
			total += f.Due
		end
	end
	return total
end
function R.tier(v: any, cfg: any): number
	if not v then
		return 0
	end
	local d = R.debt(v)
	return if v.Remaining > 0 or d >= cfg.DetentionDebt
		then 4
		elseif d >= cfg.SuspensionDebt then 3
		elseif d >= cfg.MandatoryStopDebt then 2
		elseif d >= cfg.WarningDebt then 1
		else 0
end
function R.travelBlocked(data: any, now: number): boolean
	local v = data and data.RoadOrder
	return v ~= nil and (v.Remaining > 0 or v.SuspendedUntil > now)
end
function R.speeding(speed: number, limit: number, cfg: any): boolean
	return speed > limit + cfg.SpeedGraceKmh
end
function R.mandatoryStop(tier: number, speed: number, limit: number, cfg: any): boolean
	return tier >= 2 or R.speeding(speed, limit, cfg)
end
function R.documentCheck(data: any, registered: boolean, now: number): string?
	if
		not data.Civic.Passport
		or not data.LicenseB
		or not registered
		or R.travelBlocked(data, now)
	then
		return "Documents"
	end
	return if R.debt(data.RoadOrder) > 0 then "Arrears" else nil
end
-- Signed forward distances at consecutive server samples. Test the lane and height
-- at the interpolated crossing rather than at an arbitrary end of the segment.
function R.crossed(
	a: number,
	b: number,
	ax: number,
	bx: number,
	ay: number,
	by: number,
	width: number
): boolean
	if a >= 0 or b < 0 or b <= a then
		return false
	end
	local t = -a / (b - a)
	return math.abs(ax + (bx - ax) * t) <= width / 2 and math.abs(ay + (by - ay) * t) <= 7
end
function R.cooldownId(station: string, reason: string): string
	-- An earlier document check must not suppress a subsequent refusal to pull over.
	return if reason == "Speed" or reason == "Red" then station else station .. ":" .. reason
end
function R.issue(data: any, row: any, cfg: any, carId: string?): (boolean, string)
	local v = data.RoadOrder
	if v.Remaining > 0 then
		return false, "Detained"
	end
	local due = cfg.Fees[row.Reason] or row.Amount
	if not due or not reasons[row.Reason] or not whole(due, 1, 100000) then
		return false, "Invalid"
	end
	for _, prior in v.Ledger do
		if prior.Id == row.Id then
			return false, "Duplicate"
		end
		if
			row.At - prior.At < cfg.CameraCooldown
			and R.cooldownId(prior.Station, prior.Reason)
				== R.cooldownId(row.Station, row.Reason)
		then
			return false, "Cooldown"
		end
	end
	local oldTier = R.tier(v, cfg)
	if #v.Ledger >= 96 then
		local cleared = nil
		for i, r in v.Ledger do
			if r.Due == 0 then
				cleared = i
				break
			end
		end
		if not cleared then
			return false, "Full"
		end
		table.remove(v.Ledger, cleared)
	end
	table.insert(v.Ledger, {
		Id = row.Id,
		At = row.At,
		Station = row.Station,
		Place = row.Place,
		Reason = row.Reason,
		Limit = row.Limit,
		Speed = row.Speed,
		Amount = due,
		Due = due,
	})
	local tier = R.tier(v, cfg)
	if tier >= 2 then
		v.PurchaseHold = true
	end
	if tier >= 3 and oldTier < 3 then
		v.SuspendedUntil = math.max(v.SuspendedUntil, row.At + cfg.SuspensionSeconds)
		local id = carId or data.SelectedCar
		local car = data.Garage and data.Garage.Cars[id]
		if car and data.Owned[id] and not car.Impounded then
			car.Impounded, car.NeedsRecovery, car.TowSerial = true, nil, (car.TowSerial or 0) + 1
		end
	end
	if tier == 4 then
		v.Remaining = cfg.DetentionSeconds
	end
	v.Revision += 1
	return true, "Issued"
end
function R.pay(data: any, id: string): (boolean, string)
	local v = data.RoadOrder
	for _, row in v.Ledger do
		if row.Id ~= id then
			continue
		end
		if row.Due == 0 then
			return true, "Settled"
		end
		if not data.Civic.Bank then
			return false, "NoCard"
		end
		if data.Balance < row.Due then
			return false, "NoMoney"
		end
		data.Balance -= row.Due
		row.Due = 0
		if R.debt(v) == 0 then
			v.PurchaseHold = nil
		end
		v.Revision += 1
		return true, "Paid"
	end
	return false, "UnknownFine"
end
function R.credit(data: any, amount: number): (boolean, string)
	local v = data.RoadOrder
	if v.Remaining <= 0 or amount <= 0 then
		return false, "NoSentence"
	end
	for _, row in v.Ledger do
		local used = math.min(amount, row.Due)
		row.Due -= used
		amount -= used
		if amount <= 0 then
			break
		end
	end
	v.Revision += 1
	return true, "Worked"
end
function R.serve(data: any, seconds: number): (boolean, string)
	local v = data.RoadOrder
	if v.Remaining <= 0 or not whole(seconds, 1, 1800) then
		return false, "NoSentence"
	end
	v.Remaining = math.max(0, v.Remaining - seconds)
	if v.Remaining == 0 then
		for _, row in v.Ledger do
			row.Due = 0
		end
		v.SuspendedUntil = 0
		v.PurchaseHold = nil
	end
	v.Revision += 1
	return true, if v.Remaining == 0 then "Released" else "Serving"
end
return R
