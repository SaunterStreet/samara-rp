--!strict
-- All prices, stock and tax arithmetic use integer game roubles.
local R = {}
local MAX = 1000000000
R.products = {
	Bun = { base = 24, cost = 9 },
	Pie = { base = 36, cost = 15 },
	Tea = { base = 28, cost = 11 },
	Juice = { base = 42, cost = 18 },
	Postcard = { base = 55, cost = 22 },
	Magnet = { base = 80, cost = 34 },
}
R.actions = {
	Rent = true,
	Buy = true,
	Purchase = true,
	Withdraw = true,
	Restock = true,
	List = true,
	Sign = true,
}
R.fairPrizes = { Rings = 60, Balloons = 70 }
R.sites = { "Station", "Market", "Quay", "School", "Beach", "Estate" }
R.rent, R.buy, R.pack, R.term = 750, 6500, 5, 7 * 86400
function R.site(id: any): boolean
	return type(id) == "string" and table.find(R.sites, id) ~= nil
end
local function integer(v: any, a: number, b: number): boolean
	return type(v) == "number" and v % 1 == 0 and v >= a and v <= b
end
function R.bounds(product: string): (number, number)
	local p = R.products[product]
	return math.ceil(p.base * 0.75), math.floor(p.base * 1.5)
end
function R.wallet(d: any): any
	if not d.Business then
		d.Business = { Serial = 0, Goods = {}, Credit = 0 }
	end
	return d.Business
end
-- DEV reset/restore may rewind progress, but a public till's committed receipt numbers remain in use.
function R.retainSerial(current: any, replacement: any)
	if current.Business then
		local b = R.wallet(replacement)
		b.Serial = math.max(current.Business.Serial, b.Serial)
		if current.Business.FairAwards then
			b.FairAwards = b.FairAwards or {}
			for kind, start in current.Business.FairAwards do
				b.FairAwards[kind] = math.max(b.FairAwards[kind] or 0, start)
			end
		end
	end
end
-- Operation IDs in the general journal are bounded; the high-water mark prevents a second
-- prize even after that journal rotates, or the winning resident rejoins another server.
function R.fairPrize(d: any, kind: string, started: number): (boolean, string)
	local amount = R.fairPrizes[kind]
	if not amount or not integer(started, 1, 4e9) then
		return false, "Invalid"
	end
	local b = R.wallet(d)
	local awards = b.FairAwards or {}
	if (awards[kind] or 0) >= started then
		return true, "Practice"
	end
	if d.Balance > MAX - amount then
		return false, "Full"
	end
	awards[kind] = started
	b.FairAwards = awards
	d.Balance += amount
	return true, "Won"
end
function R.fresh(): any
	return {
		Revision = 0,
		Owner = 0,
		Expires = 0,
		Permanent = false,
		Product = "Bun",
		Price = 24,
		Stock = {},
		Title = "",
	}
end
function R.occupied(s: any, now: number): boolean
	return s.Owner ~= 0 and (s.Permanent or s.Expires > now)
end
function R.offer(s: any, online: boolean): number
	return if online then s.Price else R.products[s.Product].base
end
function R.validProfile(b: any): boolean
	if b == nil then
		return true
	end
	if
		type(b) ~= "table"
		or not integer(b.Serial, 0, MAX)
		or not integer(b.Credit, 0, MAX)
		or type(b.Goods) ~= "table"
	then
		return false
	end
	for id, n in b.Goods do
		if not R.products[id] or not integer(n, 0, 9999) then
			return false
		end
	end
	if b.FairAwards ~= nil then
		if type(b.FairAwards) ~= "table" then
			return false
		end
		for kind, start in b.FairAwards do
			if not R.fairPrizes[kind] or not integer(start, 1, 4e9) then
				return false
			end
		end
	end
	local t = b.Pending
	if not t then
		return true
	end
	return type(t) == "table"
		and t.Serial == b.Serial
		and R.site(t.Site)
		and integer(t.Uid, -1e12, 1e12)
		and t.Uid ~= 0
		and integer(t.Revision, 0, MAX)
		and integer(t.Hold, 0, MAX)
		and integer(t.At, 0, 1e11)
		and R.actions[t.Kind] == true
		and type(t.Online) == "boolean"
		and R.products[t.Product] ~= nil
		and type(t.Title) == "string"
		and #t.Title <= 160
		and utf8.len(t.Title) ~= nil
		and integer(t.Price, 0, MAX)
end
-- The caller supplies an authoritative site snapshot and quotes that revision.
function R.reserve(
	d: any,
	uid: number,
	serial: number,
	id: string,
	s: any,
	kind: string,
	product: string,
	price: number,
	title: string,
	online: boolean,
	at: number
): (boolean, string)
	local b = R.wallet(d)
	if b.Pending then
		return false, "Pending"
	end
	if serial ~= b.Serial + 1 or serial > MAX then
		return false, "Changed"
	end
	if not R.site(id) or not R.products[product] then
		return false, "Invalid"
	end
	local occupied = R.occupied(s, at)
	local owner = occupied and s.Owner == uid
	local hold = 0
	if kind == "Rent" or kind == "Buy" then
		if occupied and not (owner and not s.Permanent) then
			return false, "Taken"
		end
		hold = if kind == "Rent" then R.rent else R.buy
	elseif kind == "Purchase" then
		if not occupied or owner or s.Product ~= product then
			return false, "Unavailable"
		end
		if (s.Stock[product] or 0) < 1 or (b.Goods[product] or 0) >= 9999 then
			return false, "Stock"
		end
		hold = R.offer(s, online)
		if price ~= hold then
			return false, "Changed"
		end
	elseif kind == "Withdraw" then
		-- Reserve enough capacity to receive this transfer if other wages arrive.
		price = MAX - b.Credit - d.Balance
		if price <= 0 then
			return false, "Funds"
		end
	elseif not owner then
		return false, "NotOwner"
	elseif kind == "Restock" then
		if (s.Stock[product] or 0) > 995 then
			return false, "Stock"
		end
		hold = R.products[product].cost * R.pack
	elseif kind == "List" then
		local low, high = R.bounds(product)
		if not integer(price, low, high) then
			return false, "Price"
		end
	elseif kind == "Sign" then
		if title == "" or #title > 160 then
			return false, "Filter"
		end
	else
		return false, "Invalid"
	end
	-- Even if wages refill the wallet before a rejected reservation is refunded,
	-- the entire refund must fit in the durable overflow credit.
	if d.Balance < hold or b.Credit > MAX - hold then
		return false, "Funds"
	end
	d.Balance -= hold
	b.Serial = serial
	b.Pending = {
		Uid = uid,
		Serial = serial,
		Site = id,
		Revision = s.Revision,
		Kind = kind,
		Product = product,
		Price = price,
		Title = title,
		Online = online,
		At = at,
		Hold = hold,
	}
	return true, "Pending"
end
function R.id(t: any): string
	return tostring(t.Uid) .. "_" .. t.Serial
end
-- A single site's atomic change leaves a receipt that must be durably
-- acknowledged before another buyer can consume the next unit.
function R.change(s: any, t: any, settledAt: number): any?
	if
		s.Revision ~= t.Revision
		or s.Last ~= nil
		or R.occupied(s, t.At) ~= R.occupied(s, settledAt)
	then
		return nil
	end
	local r: any = {
		Uid = t.Uid,
		Serial = t.Serial,
		Site = t.Site,
		Kind = t.Kind,
		Product = t.Product,
		Value = t.Hold,
		Accepted = true,
		Seller = 0,
		Tax = 0,
		Fee = 0,
		Net = 0,
		Cost = 0,
	}
	if t.Kind == "Rent" or t.Kind == "Buy" then
		local continuing = R.occupied(s, t.At) and s.Owner == t.Uid
		if R.occupied(s, t.At) and (not continuing or s.Permanent) then
			return nil
		end
		if not continuing then
			s.Stock, s.Title, s.Product, s.Price = { Bun = 5 }, "", "Bun", R.products.Bun.base
		end
		s.Owner = t.Uid
		s.Permanent = t.Kind == "Buy"
		s.Expires = if s.Permanent
			then 0
			else (if continuing then s.Expires else settledAt) + R.term
		r.Seller, r.Cost = t.Uid, t.Hold
	elseif t.Kind == "Purchase" then
		if
			not R.occupied(s, t.At)
			or s.Owner == t.Uid
			or s.Product ~= t.Product
			or (s.Stock[t.Product] or 0) < 1
			or R.offer(s, t.Online) ~= t.Hold
		then
			return nil
		end
		s.Stock[t.Product] -= 1
		r.Seller = s.Owner
		r.Tax = math.ceil(t.Hold * 0.10)
		r.Fee = if t.Online then 0 else math.ceil(t.Hold * 0.25)
		r.Net = t.Hold - r.Tax - r.Fee
	elseif s.Owner ~= t.Uid or not R.occupied(s, t.At) then
		return nil
	elseif t.Kind == "Restock" then
		local n = s.Stock[t.Product] or 0
		if n + R.pack > 1000 then
			return nil
		end
		s.Stock[t.Product] = n + R.pack
		r.Seller, r.Cost = t.Uid, t.Hold
	elseif t.Kind == "List" then
		s.Product, s.Price = t.Product, t.Price
	elseif t.Kind == "Sign" then
		s.Title = t.Title
	else
		return nil
	end
	s.Revision += 1
	r.Version = s.Revision
	s.Last = r
	return r
end
function R.vault(): any
	return {
		Available = 0,
		Gross = 0,
		Tax = 0,
		Fee = 0,
		Cost = 0,
		Overhead = 0,
		Units = 0,
		Seen = {},
	}
end
function R.post(v: any, r: any)
	if (v.Seen[r.Site] or 0) >= r.Version then
		return
	end
	v.Seen[r.Site] = r.Version
	if r.Kind == "Restock" then
		v.Cost += r.Cost
	elseif r.Kind == "Rent" or r.Kind == "Buy" then
		v.Overhead = (v.Overhead or 0) + r.Cost
	end
	if r.Kind == "Purchase" then
		v.Gross += r.Value
		v.Tax += r.Tax
		v.Fee += r.Fee
		v.Units += 1
		v.Available += r.Net
	end
end
function R.flush(d: any)
	local b = R.wallet(d)
	local n = math.min(b.Credit, MAX - d.Balance)
	d.Balance += n
	b.Credit -= n
end
function R.finish(d: any, t: any, r: any): (boolean, string)
	local b = R.wallet(d)
	if not b.Pending or b.Pending.Serial ~= t.Serial then
		return true, "Replayed"
	end
	if not r.Accepted then
		b.Credit += t.Hold
	elseif t.Kind == "Purchase" then
		b.Goods[t.Product] = (b.Goods[t.Product] or 0) + 1
	elseif t.Kind == "Withdraw" then
		b.Credit += r.Value
	end
	b.Pending = nil
	R.flush(d)
	return true, if r.Accepted then "Done" else "Changed"
end
return table.freeze(R)
