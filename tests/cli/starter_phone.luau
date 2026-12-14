local R = require("../../src/server/game/StarterPhoneRules")
local profile = { Civic = { Passport = false, Phone = false }, Immersion = {}, Balance = 1000 }
-- No passport, no phone; a passport alone never comes with a phone.
assert(not R.choose(profile, "Onsong", 300) and profile.Balance == 1000 and not profile.Civic.Phone)
profile.Civic.Passport = true
assert(not profile.Civic.Phone and profile.Immersion.PhoneModel == nil)
assert(R.choose(profile, "Onsong", 300) and profile.Balance == 700 and profile.Civic.Phone)
assert(not R.choose(profile, "Onsong", 300) and profile.Balance == 700)
assert(not R.choose(profile, "YouPhone", 800) and profile.Immersion.PhoneModel == "Onsong")
assert(R.choose(profile, "GukolPixi", 500) and profile.Balance == 200)
assert(R.choose(profile, "Onsong", 300) and profile.Balance == 200)
local function legacy(model: string?, owned: { [string]: boolean }?)
	return {
		Civic = { Passport = true, Phone = true },
		Immersion = { PhoneModel = model, OwnedPhones = owned, PhoneCase = "Birch" },
		Quests = {
			Completed = { Phone = true },
			Story = { Done = { Phone = true }, Rewards = { Phone = {} }, Skipped = {} },
		},
	}
end
local paid = legacy("YouPhone")
assert(not R.revokeFree(paid) and paid.Civic.Phone and paid.Immersion.PhoneModel == "YouPhone")
local free = legacy("Starter")
assert(R.revokeFree(free) and not free.Civic.Phone and free.Immersion.PhoneModel == nil)
assert(free.Quests.Story.Done.Phone == nil and free.Quests.Completed.Phone == nil)
local upgraded = legacy("Starter", { GukolPixi = true })
assert(
	R.revokeFree(upgraded) and upgraded.Civic.Phone and upgraded.Immersion.PhoneModel == "GukolPixi"
)
print(
	"PASS phone only from the shop, owned upgrades, re-equipping, balance and free-handset revoke"
)
assert(R.chooseCase(profile, "Birch") and profile.Balance == 135)
assert(not R.chooseCase(profile, "Birch") and profile.Balance == 135)
assert(R.chooseCase(profile, "River") and profile.Balance == 60)
assert(R.chooseCase(profile, "Birch") and profile.Balance == 60)
assert(not R.chooseCase(profile, "Clay") and not R.chooseCase(profile, "spoof"))
