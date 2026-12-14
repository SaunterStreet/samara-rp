--!strict
-- Private adapter, independent of the active player's profile.
return function(root: any): any
	assert(game.RunService:IsStudio(), "Studio fixture only")
	local Store = require(root.data.ProfileStore)
	local adapter = require(root.data.MemoryAdapter).new()
	local Rules = require(root.game.LifestyleRules)
	local Catalog = require(game.ReplicatedStorage.Shared.civic.LifestyleCatalog)
	local user = 964845
	local store = Store.new(adapter)
	assert(store:open(user), "Could not open local fixture")
	assert(store:apply(user, "fund-private-fixture", function(d)
		d.Balance += 2000
		return true, "OK"
	end))
	local balance = store:get(user).Balance
	local paid = 0
	for slot = 1, 3 do
		local look = {}
		for _, category in Catalog.Categories do
			look[category] = Catalog.Styles[category][slot + 1]
			paid += Rules.garmentPrices[look[category]]
		end
		assert(
			store:apply(user, "look-" .. slot, function(profile)
				return Rules.save(profile, Catalog, slot, look)
			end),
			"Could not save outfit " .. slot
		)
	end
	local function buyCoffee()
		return store:apply(user, "one-coffee", function(profile)
			return Rules.buy(profile, Catalog, "Cafe", "Coffee")
		end)
	end
	assert(buyCoffee(), "Coffee purchase failed")
	assert(buyCoffee(), "Could not replay successful purchase")
	assert(store:close(user), "Could not close fixture")
	store = Store.new(adapter)
	assert(store:open(user), "Could not reopen fixture")
	local d = store:get(user)
	local lifestyle = d.Immersion.Lifestyle
	assert(
		lifestyle.Active == 3
			and lifestyle.Stock.Coffee == 1
			and d.Balance == balance - Rules.prices.Coffee - paid,
		"Purchase or selection lost"
	)
	for slot = 1, 3 do
		for _, category in Catalog.Categories do
			assert(
				lifestyle.Looks[tostring(slot)][category] == Catalog.Styles[category][slot + 1],
				"Wrong outfit after reopen"
			)
		end
	end
	assert(store:close(user), "Could not release reopened fixture")
	return { slots = 3, categories = 5, coffee = lifestyle.Stock.Coffee, paid = balance - d.Balance }
end
