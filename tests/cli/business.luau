--!strict
local R = require("../../src/server/game/BusinessRules")
local Ledger = require("../../src/server/game/BusinessLedger")
local db: any = {}
local failKey: string? = nil
local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local t = {}
	for k, n in v do
		t[k] = copy(n)
	end
	return t
end
local function adapter()
	local a = {}
	function a:get(k: string): any
		return copy(db[k])
	end
	function a:update(k: string, mut: any): any
		local value = mut(copy(db[k]))
		if value == nil then
			return nil
		end
		db[k] = copy(value)
		if k == failKey then
			failKey = nil
			error("reply lost after commit")
		end
		return copy(value)
	end
	return a
end
local now = 1700000000
local function clock()
	return now
end
local x, y = Ledger.new(adapter(), R, clock), Ledger.new(adapter(), R, clock)
local balances = {}
local function account(uid: number): any
	local d = { Balance = 10000 }
	balances[uid] = d
	return d
end
local owner, buyer, rival = account(1), account(2), account(3)
local sites = "Station"
local function prepare(
	d: any,
	uid: number,
	kind: string,
	product: string,
	price: number,
	online: boolean,
	site: any?
): any
	local seq = R.wallet(d).Serial + 1
	local ok, msg = R.reserve(
		d,
		uid,
		seq,
		sites,
		site or x:site(sites),
		kind,
		product,
		price,
		"Filtered",
		online,
		now
	)
	assert(ok, msg)
	assert(R.validProfile(d.Business), "pending profile validates")
	return copy(d.Business.Pending)
end
local function finish(d: any, t: any, service: any): any
	local result = service:execute(t)
	assert(result, "durable result")
	R.finish(d, t, result)
	assert(R.validProfile(d.Business), "settled profile validates")
	return result
end
local opening = x:site(sites)
local t = prepare(owner, 1, "Rent", "Bun", 0, true, opening)
local r = prepare(rival, 3, "Buy", "Bun", 0, true, opening)
failKey = "BizSite_v1_Station"
assert(not pcall(function()
	x:execute(t)
end), "unknown order on site commit")
assert(finish(owner, t, y).Accepted, "new server resolves site write")
assert(
	not finish(rival, r, x).Accepted and rival.Balance == 10000,
	"only one simultaneous owner; loser refunded"
)
assert(owner.Balance == 9250 and x:site(sites).Owner == 1, "rent debited once")
finish(owner, prepare(owner, 1, "Restock", "Juice", 0, true, nil), x)
local ok = R.reserve(
	owner,
	1,
	R.wallet(owner).Serial + 1,
	sites,
	x:site(sites),
	"List",
	"Juice",
	500,
	"",
	true,
	now
)
assert(not ok, "price outside bounds rejected")
finish(owner, prepare(owner, 1, "List", "Juice", 59, true, nil), x)
local slot = x:site(sites)
local a = prepare(buyer, 2, "Purchase", "Juice", 59, true, slot)
local simultaneous = prepare(rival, 3, "Purchase", "Juice", 59, true, slot)
failKey = "BizTill_v1_1"
assert(not pcall(function()
	x:execute(a)
end), "publisher lost seller receipt response")
assert(y:execute(a).Accepted, "second server completes after an unknown till update")
assert(
	finish(buyer, a, x).Accepted and not finish(rival, simultaneous, y).Accepted,
	"conflicting buyer refunded"
)
assert(
	x:vault(1).Gross == 59
		and x:vault(1).Net == nil
		and x:vault(1).Available == 53
		and x:vault(1).Tax == 6,
	"online seller receives net once"
)
local before = buyer.Balance
R.finish(buyer, a, x:execute(a))
assert(
	buyer.Balance == before and buyer.Business.Goods.Juice == 1,
	"duplicate receipt cannot duplicate goods"
)
local off = prepare(buyer, 2, "Purchase", "Juice", 42, false, nil)
failKey = "BizReceipt_v1_" .. R.id(off)
assert(not pcall(function()
	x:execute(off)
end), "unknown journal commit")
assert(
	finish(buyer, off, y).Accepted and x:site(sites).Stock.Juice == 3,
	"offline sale survives restart"
)
local v = x:vault(1)
assert(
	v.Cost == 90
		and v.Overhead == 750
		and v.Gross == 101
		and v.Fee == 11
		and v.Tax == 11
		and v.Available == 79,
	"offline clerk charges base price and reduced owner income"
)
local w = prepare(owner, 1, "Withdraw", "Juice", 0, true, nil)
failKey = "BizTill_v1_1"
assert(not pcall(function()
	x:execute(w)
end), "unknown cash-out")
local cash = owner.Balance
finish(owner, w, y)
R.finish(owner, w, x:execute(w))
assert(owner.Balance == cash + 79 and x:vault(1).Available == 0, "cash-out paid once")
local late = prepare(buyer, 2, "Purchase", "Juice", 42, false, nil)
local beforeExpiry = buyer.Balance + 42
now += R.term + 1
assert(
	not finish(buyer, late, x).Accepted and buyer.Balance == beforeExpiry,
	"an uncommitted sale cannot cross an expired lease on reconnect"
)
assert(
	y:execute(off).Accepted and x:vault(1).Gross == 101,
	"a previously committed sale survives expiry"
)
assert(not R.occupied(x:site(sites), now), "lease expires")
finish(rival, prepare(rival, 3, "Buy", "Bun", 0, true, nil), x)
assert(
	x:site(sites).Permanent and x:site(sites).Owner == 3 and x:vault(1).Gross == 101,
	"turnover preserves previous seller history"
)
local reset = { Balance = 10000 }
R.retainSerial(buyer, reset)
assert(
	reset.Business.Serial == buyer.Business.Serial and next(reset.Business.Goods) == nil,
	"reset uses a new receipt serial without inheriting purchased stock"
)
local backup = { Business = { Serial = 50 } }
R.retainSerial(buyer, backup)
assert(backup.Business.Serial == 50, "restoring a backup cannot regress an advanced serial")
local nearCap = { Balance = 1000000000, Business = { Credit = 999999980, Serial = 1, Goods = {} } }
local ready, reason = R.reserve(nearCap, 22, 2, sites, R.fresh(), "Rent", "Bun", 0, "", false, now)
assert(
	not ready and reason == "Funds" and not nearCap.Business.Pending,
	"a rejected claim always has room to return its held money"
)
local clipped = { Balance = 999999990, Business = { Credit = 24, Serial = 1, Goods = {} } }
R.flush(clipped)
assert(
	clipped.Balance == 1000000000 and clipped.Business.Credit == 14,
	"overflow credit pays exactly up to the wallet ceiling"
)
assert(R.validProfile(nil), "existing profiles migrate lazily")
print(
	"PASS kiosk lease/purchase race, stock and price limits, offline sale, tax, durable journals, restart and exact cash-out"
)
