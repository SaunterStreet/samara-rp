--!strict
-- Run on the Studio test server. Only this private MemoryAdapter receives writes.
local modules = game.ServerScriptService.Server
local Memory = require(modules.data.MemoryAdapter).new()
local Profiles = require(modules.data.ProfileStore)
local schema = require(modules.data.ProfileSchema)
local Today = require(modules.game.TodayRules)
local Gifts = require(modules.game.PostGiftRules)
local Cards = require(modules.game.PostcardRules)
local catalog = require(game.ReplicatedStorage.Shared.world.PostcardCatalog)
local first = catalog[1].Id
local uid = 614
local original = schema.new()
original.Balance = 2571
original.Owned.volna = true
Memory.records["Player_" .. uid] = original
local a = Profiles.new(Memory)
assert(a:open(uid), "earlier profile opens")
assert(
	a:get(uid).Owned.volna and not Today.unlocked(a:get(uid)),
	"ownership preserved, calendar gated"
)
assert(
	a:apply(uid, "earned-for-test", function(candidate)
		candidate.Career.Earned = 742
		candidate.Balance += 742
		return true, "Paid"
	end),
	"confirmed work"
)
local day = math.floor(os.time() / 86400)
local now = os.time()
local function login(data: any): (boolean, string)
	return Today.claim(data, day)
end
Memory.failAfter = 1
assert(a:apply(uid, "today:gift:" .. day, login), "unknown write outcome recovered")
assert(a:apply(uid, "today:gift:" .. day, login), "retry recorded")
assert(a:get(uid).Balance == 3513, "200 paid exactly once")
assert(
	a:apply(uid, "post:first", function(v)
		return Gifts.claim(v, now, 13)
	end),
	"gift saved"
)
assert(not a:apply(uid, "post:duplicate", function(v)
	return Gifts.claim(v, now + 1, 32)
end), "cooldown across operations")
assert(
	a:apply(uid, "picture:first", function(v)
		return Cards.collect(v, first)
	end),
	"postcard saved"
)
assert(
	a:apply(uid, "badge:first", function(v)
		return Today.equip(v, "FirstWage")
	end),
	"earned badge selected"
)
assert(a:close(uid), "release profile")
local b = Profiles.new(Memory)
assert(b:open(uid), "separate session reads the record")
local copy = b:get(uid)
assert(
	copy.Balance == 3513
		and copy.Owned.volna
		and copy.Today.Visits == 1
		and copy.Today.Equipped == "FirstWage",
	"money, car, badge, calendar survive reopen"
)
assert(
	copy.PostGift.Claims == 1
		and not Gifts.status(copy.PostGift, now + 71999).Ready
		and copy.Postcards[first],
	"parcel and album survive reopen"
)
assert(schema.valid(copy), "complete profile validates")
assert(b:close(uid), "release second session")
local prior = schema.new()
prior.Career.Earned = 800
prior.Career.Operations.Courier = 12
Memory.records.Player_615 = prior
assert(b:open(615), "returning worker opens earlier profile")
local veteran = b:get(615)
assert(
	veteran.Today.Marks.TenDeliveries and not veteran.Today.Marks.DailyTen,
	"honor historic total without inventing daily work"
)
assert(b:close(615), "returning worker saved")
return {
	passed = true,
	storage = "isolated StudioMemory",
	balance = 3513,
	calendar = 1,
	postcards = 1,
	parcels = 1,
}
