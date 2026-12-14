--!strict
local Rules = require("../../src/server/game/PostGiftRules")
local Household = require("../../src/server/game/HouseholdRules")
local Lifestyle = require("../../src/server/game/LifestyleRules")
local Shop = require("../../src/shared/civic/LifestyleCatalog")
local FinishRules = require("../../src/server/game/CarFinishRules")
local Car = require("../../src/shared/vehicle/CarFinish")
local gifts = require("../../src/shared/civic/PostGiftCatalog")
local function player()
	return {
		Immersion = {},
		Career = { Earned = 0 },
		Household = Household.new(),
		Balance = 700,
		Owned = { volna = true },
		Garage = { Cars = { volna = { Color = 1 } } },
	}
end
assert(Rules.atCounter("PostOffice", 90, false, 8.5))
assert(not Rules.atCounter(nil, 100, false, 0))
assert(not Rules.atCounter("PostOffice", 100, true, 2))
assert(not Rules.atCounter("PostOffice", 0, false, 1))
assert(not Rules.atCounter("PostOffice", 100, false, 8.51))
assert(not Rules.atCounter("PostOffice", 100, false, 0 / 0))
local d = player()
assert(Rules.Interval == 72000 and Rules.valid(nil) and Rules.valid(Rules.new()))
assert(not Rules.claim(d, 100, 0) and d.PostGift == nil)
d.Career.Earned = 83
assert(not Rules.claim(d, 100, -1))
assert(not Rules.claim(d, 0 / 0, 0))
local seen = {}
local now = 100
for _ = 1, #gifts do
	local ok, id = Rules.claim(d, now, 17)
	assert(ok and not seen[id] and d.Balance == 700)
	seen[id] = true
	assert(Rules.valid(d.PostGift))
	assert(not Rules.status(d.PostGift, now + Rules.Interval - 1).Ready)
	assert(not Rules.claim(d, now, 9))
	assert(not Rules.claim(d, now + Rules.Interval - 1, 9))
	now += Rules.Interval
	assert(Rules.status(d.PostGift, now).Ready)
end
for _, item in gifts do
	assert(seen[item.Id])
end
local wardrobe = Lifestyle.owned(d.Immersion.Lifestyle)
assert(
	wardrobe.Scarf
		and wardrobe.Polo
		and wardrobe.Beanie
		and Lifestyle.valid(Shop, d.Immersion.Lifestyle)
)
local h = d.Household.Home
assert(
	h.Stored.Lamp == 1
		and h.Stored.Rug == 1
		and h.Stored.Plant == 1
		and Household.valid(d.Household)
)
for _ = 1, 3 do
	local ok, id = Rules.claim(d, now, 1)
	assert(ok and Household.Contents[id] and seen[id])
	now += Rules.Interval
end
local sticker = table.find(Car.Stickers, "Sun")
assert(
	FinishRules.change(d, "volna", "Sticker", sticker, 3)
		and d.Garage.Cars.volna.Looks.Sticker == sticker
		and d.Balance == 700
)
local old = player()
old.Career.Earned = 1
assert(not FinishRules.change(old, "volna", "Sticker", sticker, 3))
assert(FinishRules.change(old, "volna", "Sticker", 1, 3))
old.Immersion.Lifestyle = {
	Version = 1,
	Stock = {},
	Looks = { ["1"] = { Top = "Polo", Accessory = "Scarf", Head = "Beanie" } },
	Active = 1,
}
local oldHome = old.Household.Home
oldHome.Tenure, oldHome.Tier, oldHome.Building = "Owned", "Dorm", "17"
oldHome.Items = { { Id = 1, Kind = "Rug", R = 0, X = 2, Z = 1 } }
oldHome.NextId = 2
oldHome.Stored = { Plant = 1 }
local received = {}
for i = 1, 3 do
	local ok, id = Rules.claim(old, 1 + i * Rules.Interval, 0)
	assert(ok and not received[id] and (id == "Lamp" or id == "River" or id == "Sun"))
	received[id] = true
end
assert(oldHome.Stored.Lamp == 1 and oldHome.Stored.Plant == 1 and oldHome.Stored.Rug == nil)
local function place(x, z)
	return Household.edit(
		old,
		"Place",
		{ Revision = oldHome.Revision, Kind = "Lamp", X = x, Z = z, R = 0 },
		{},
		0,
		nil
	)
end
assert(not place(2, 1) and oldHome.Stored.Lamp == 1)
assert(place(-4, 0) and oldHome.Stored.Lamp == nil and old.Balance == 700)
assert(place(-3, 0) and old.Balance == 700 - Household.Contents.Lamp.Price)
assert(Household.valid(old.Household))
assert(not Rules.valid({ LastAt = 2, Claims = 1, Last = "Fake", Received = { Fake = true } }))
h.Stored = { Plant = 999, Lamp = 999, Rug = 999 }
local claims = d.PostGift.Claims
assert(not Rules.claim(d, now, 0) and d.PostGift.Claims == claims and h.Stored.Plant == 999)
print(
	"PASS post counter: earned salary, server 20h boundary, no duplicate gifts, stocked furniture, closet, and owned garage stickers"
)
