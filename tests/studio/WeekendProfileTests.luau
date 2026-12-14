--!strict
-- Each simulated server owns a separate ProfileStore over the same isolated memory adapter.
local root = game.ServerScriptService.Server
local memory = require(root.data.MemoryAdapter).new()
local profiles = require(root.data.ProfileStore)
local schema = require(root.data.ProfileSchema)
local gifts = require(root.game.SeasonGiftRules)
local tram = require(root.game.NightTramRules)
local market = require(root.game.BusinessRules)
local uid = 924
local date = 1796083200 -- 1 December 2026, 00:00 UTC
local old = schema.new()
old.Balance, old.Owned.volna, old.SeasonalGifts = 1000, true, nil
memory.records["Player_" .. uid] = old
local a = profiles.new(memory)
assert(a:open(uid))
assert(
	a:get(uid).SeasonalGifts.Days == 0 and a:get(uid).Owned.volna,
	"old profile migrated without losing its car"
)
local function holiday(data: any): (boolean, string)
	return gifts.claim(data, date)
end
local function night(data: any): (boolean, string)
	return tram.pay(data, date)
end
local function fair(data: any): (boolean, string)
	return market.fairPrize(data, "Rings", date)
end
for key, reward in { present = holiday, tram = night, fair = fair } do
	memory.failAfter = 1
	assert(a:apply(uid, key, reward), key)
	assert(a:apply(uid, key, reward), key)
end
assert(a:close(uid))
local b = profiles.new(memory)
assert(b:open(uid))
local function owned(): any
	local data = b:get(uid)
	assert(schema.valid(data) and data.Owned.volna, "complete saved profile is valid")
	assert(
		data.Household.Home.Stored.WinterGlobe == 1 and data.SeasonalGifts.Days == 1,
		"one gift after rejoin"
	)
	assert(
		data.LastNightTram == date and data.Business.FairAwards.Rings == date,
		"both paid events survive rejoin"
	)
	assert(data.Balance == 1220, "only the tram and ring prizes increased the initial balance")
	return data
end
owned()
assert(not b:apply(uid, "repeat-date", holiday), "same day cannot issue another gift")
assert(b:apply(uid, "same-tram-new-operation", night))
assert(b:apply(uid, "same-fair-new-operation", fair))
local balance = owned().Balance
assert(b:close(uid))
return { passed = true, money = balance, gifts = 1, storage = "isolated MemoryAdapter" }
