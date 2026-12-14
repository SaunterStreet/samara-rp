--!strict
local Calendar = require("../../src/shared/world/SeasonCalendar")
local Gift = require("../../src/server/game/SeasonGiftRules")
local Housing = require("../../src/server/game/HouseholdRules")
local function check(v, what)
	assert(v, what)
end
local dec = 1796083200
local day = 86400
check(Calendar.at(dec - 1, nil).GiftDay == 0, "still November")
check(
	Calendar.at(dec, nil).GiftDay == 1 and Calendar.at(dec, nil).Snow,
	"December starts at UTC midnight"
)
check(Calendar.at(dec + 31 * day - 1, nil).GiftDay == 31, "December 31 remains eligible")
check(
	Calendar.at(dec + 31 * day, nil).GiftDay == 0 and Calendar.at(dec + 31 * day, nil).Snow,
	"January snow only"
)
check(
	Calendar.at(dec + 61 * day, nil).Snow and not Calendar.at(dec + 90 * day, nil).Snow,
	"February to March"
)
check(Calendar.at(1780272000, nil).Period == "Summer", "summer scaffold")
check(
	Calendar.at(1788220800, nil).Period == "SchoolDay"
		and Calendar.at(1788307200, nil).Period == "Ordinary",
	"September 1 only"
)
check(
	Calendar.at(1780272000, true).Snow and Calendar.at(1780272000, true).GiftDay == 0,
	"visual override cannot grant presents"
)
check(Gift.valid(nil) and not Gift.valid({ Year = 2026, Days = 2 ^ 31 }), "bounded migration")
local data = { Household = Housing.new(), Balance = 400 }
for i = 0, 30 do
	local at = dec + i * day
	local ok = Gift.claim(data, at)
	check(
		ok and not Gift.claim(data, at + 3) and Gift.valid(data.SeasonalGifts),
		"one gift per UTC date"
	)
end
check(
	data.SeasonalGifts.Days == 2147483647
		and data.Household.Home.Stored.WinterGlobe == 11
		and data.Balance == 400
		and Housing.valid(data.Household),
	"all gifts stored before first home, no funds touched"
)
check(
	not Gift.claim(data, dec + 31 * day)
		and Gift.claim(data, dec + 365 * day)
		and not Gift.claim(data, dec),
	"year rollover and backward clock"
)
check(
	Gift.atTree(true, 100, false, 7)
		and not Gift.atTree(false, 100, false, 2)
		and not Gift.atTree(true, 0, false, 2)
		and not Gift.atTree(true, 100, true, 2)
		and not Gift.atTree(true, 100, false, 11),
	"physical proximity"
)
local fresh = { Household = Housing.new(), Balance = 250 }
local home = fresh.Household.Home
home.Tier, home.Tenure = "Dorm", "Owned"
local function edit(action, args)
	args.Revision = home.Revision
	return Housing.edit(fresh, action, args, {}, dec, "Winter test")
end
check(
	not edit("Place", { Kind = "WinterGlobe", X = 0, Z = 0, R = 0 }),
	"unearned winter items cannot be bought for zero"
)
check(
	Gift.claim(fresh, dec) and edit("Place", { Kind = "WinterGlobe", X = 0, Z = 0, R = 0 }),
	"gift can be placed"
)
check(
	home.Stored.WinterGlobe == nil and #home.Items == 1 and fresh.Balance == 250,
	"one free item consumed"
)
check(
	edit("Move", { Id = home.Items[1].Id, X = 2, Z = 2, R = 1 })
		and edit("Remove", { Id = home.Items[1].Id }),
	"can move and collect the gift"
)
check(
	home.Stored.WinterGlobe == 1 and #home.Items == 0 and Housing.valid(fresh.Household),
	"gift returns intact"
)
home.Stored.WinterPine = 999
check(
	not Gift.claim(fresh, dec + day) and fresh.SeasonalGifts.Days == 1,
	"full storage does not spend the calendar day"
)
print("Season calendar, daily gifts, placing, collecting and permanent inventory passed")
