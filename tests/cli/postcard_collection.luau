--!strict
local rules = require("../../src/server/game/PostcardRules")
local catalog = require("../../src/shared/world/PostcardCatalog")
assert(#catalog == 20 and rules.valid(nil), "Old accounts start with an empty album")
assert(rules.canCollect(10, true, false, false), "Boundary must be reachable")
for _, d in { 10.01, math.huge, 0 / 0, -1 } do
	assert(not rules.canCollect(d, true, false, false), "Reject nonlocal and invalid distances")
end
assert(
	not rules.canCollect(1, false, false, false)
		and not rules.canCollect(1, true, true, false)
		and not rules.canCollect(1, true, false, true),
	"Cards require a living pedestrian outdoors"
)
local data = { Balance = 127, Postcards = nil } :: any
for i, row in catalog do
	local ok, reward = rules.collect(data, row.Id)
	assert(ok and rules.count(data.Postcards) == i, "Every distinct location earns one card")
	assert(
		reward
			== (
				if i == 5
					then "Frame"
					elseif i == 10 then "Pin"
					elseif i == 20 then "Item"
					else "Found"
			),
		"Only milestones grant cosmetics"
	)
	assert(not rules.collect(data, row.Id), "Repeated and simultaneous claims are idempotent")
end
assert(not rules.collect(data, "invented") and data.Balance == 127, "The album has no cash mint")
assert(
	not rules.valid({ Station = false }) and not rules.valid({ Unknown = true }),
	"Reject corrupt album data"
)
local snapshot = rules.snapshot(data.Postcards)
snapshot.Found.Station = nil
assert(rules.count(data.Postcards) == 20, "Public snapshots must not alias the profile")
print("PASS 20 postcard landmarks, legacy data, duplicate claims, 5/10/20 cosmetic milestones")
