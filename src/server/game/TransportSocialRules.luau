--!strict
-- Durable one-at-a-time outbox. Receiver watermarks are never evicted.
local Rules = { DailyTipLimit = 600, ReceiverLimit = 512 }
local function int(n: any, lo: number, hi: number): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n >= lo and n <= hi
end
local function uid(n: any): boolean
	return int(n, -1e12, 1e12) and n ~= 0
end
function Rules.new(): any
	return { Day = 0, Spent = 0, Next = 0, Pairs = {}, Received = {} }
end
function Rules.valid(s: any): boolean
	if s == nil then
		return true
	end
	if
		type(s) ~= "table"
		or not int(s.Day, 0, 1e8)
		or not int(s.Spent, 0, 600)
		or not int(s.Next, 0, 1e9)
	then
		return false
	end
	for _, field in { "Pairs", "Received" } do
		if type(s[field]) ~= "table" then
			return false
		end
		local count = 0
		for id, value in s[field] do
			count += 1
			if
				count > (if field == "Pairs" then 12 else Rules.ReceiverLimit)
				or type(id) ~= "string"
				or not uid(tonumber(id))
				or not int(value, 1, 1e9)
			then
				return false
			end
		end
	end
	local r = s.Ride
	if
		r ~= nil
		and (
			type(r) ~= "table"
			or type(r.Id) ~= "string"
			or #r.Id > 80
			or not uid(r.Driver)
			or type(r.Tipped) ~= "boolean"
		)
	then
		return false
	end
	local o = s.Outbox
	if
		o ~= nil
		and (
			type(o) ~= "table"
			or not uid(o.Driver)
			or not int(o.Serial, 1, s.Next)
			or not int(o.Amount, 0, 1000000)
			or type(o.Tip) ~= "boolean"
		)
	then
		return false
	end
	return true
end
function Rules.finish(data: any, id: string, driver: number, bonus: number): (boolean, string)
	data.TransportSocial = data.TransportSocial or Rules.new()
	local s = data.TransportSocial
	if s.Ride and s.Ride.Id == id then
		return true, "RideRecorded"
	end
	if bonus > 0 and (s.Outbox or s.Next >= 1e9) then
		return false, "SocialSettlementPending"
	end
	s.Ride = { Id = id, Driver = driver, Tipped = false }
	if bonus > 0 then
		s.Next += 1
		s.Outbox = { Driver = driver, Serial = s.Next, Amount = bonus, Tip = false }
	end
	return true, "RideRecorded"
end
function Rules.tip(data: any, id: string, amount: number, day: number): (boolean, string)
	local s = data.TransportSocial
	if not s or not s.Ride or s.Ride.Id ~= id then
		return false, "NoCompletedRide"
	end
	if s.Ride.Tipped then
		return true, "TipAlreadySent"
	end
	if s.Outbox or s.Next >= 1e9 then
		return false, "SocialSettlementPending"
	end
	if amount ~= 50 and amount ~= 100 and amount ~= 200 then
		return false, "InvalidTip"
	end
	if s.Day ~= day then
		s.Day, s.Spent, s.Pairs = day, 0, {}
	end
	local key = tostring(s.Ride.Driver)
	if s.Pairs[key] or s.Spent + amount > Rules.DailyTipLimit then
		return false, "DailyTipLimit"
	end
	if data.Balance < amount then
		return false, "TipInsufficientFunds"
	end
	data.Balance -= amount
	s.Spent += amount
	s.Next += 1
	s.Pairs[key] = 1
	s.Ride.Tipped = true
	s.Outbox = { Driver = s.Ride.Driver, Serial = s.Next, Amount = amount, Tip = true }
	return true, "TipQueued"
end
function Rules.credit(data: any, sender: number, item: any): (boolean, string)
	data.TransportSocial = data.TransportSocial or Rules.new()
	local s, key = data.TransportSocial, tostring(sender)
	if (s.Received[key] or 0) >= item.Serial then
		return true, "SocialAlreadyCredited"
	end
	if s.Received[key] == nil then
		local count = 0
		for _ in s.Received do
			count += 1
		end
		if count >= Rules.ReceiverLimit then
			return false, "SocialReceiptLimit"
		end
	end
	if
		data.Balance + item.Amount > 1e9
		or (not item.Tip and data.Career.Earned + item.Amount > 1e9)
	then
		return false, "MoneyLimit"
	end
	if not item.Tip then
		if data.Career.XP + math.floor(item.Amount / 250) > 1e9 then
			return false, "XPLimit"
		end
		data.Career.Earned += item.Amount
		data.Career.XP += math.floor(item.Amount / 250)
	end
	data.Balance += item.Amount
	s.Received[key] = item.Serial
	return true, "SocialCredited"
end
return table.freeze(Rules)
