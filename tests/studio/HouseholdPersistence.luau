--!strict
-- Run on the Studio server. Uses a private memory adapter and no real players.
return function(): any
	assert(game.RunService:IsStudio(), "Local Studio only")
	local S = game.ServerScriptService.Server
	local Schema = require(S.data.ProfileSchema)
	local Store = require(S.data.ProfileStore)
	local adapter = require(S.data.MemoryAdapter).new()
	local rules = require(S.game.HouseholdRules)
	local family = require(S.game.FamilyRegistry)
	local econ = require(S.game.EconomyConfig)
	local old = Schema.new()
	old.Version = 4
	old.Household = nil
	old.Balance = 9550
	old.Owned.volna = true
	old.LicenseB = true
	old.Career.Operations.Courier = 55
	local user, other = 964501, 964502
	adapter.records["Player_" .. user] = old
	local store = Store.new(adapter)
	assert(store:open(user), "Profile open failed")
	assert(store:open(other), "Second profile open failed")
	local d = store:get(user)
	assert(
		d.Version == 5
			and d.Balance == 9550
			and d.Owned.volna
			and d.LicenseB
			and d.Career.Operations.Courier == 55,
		"Legacy property lost"
	)
	local function edit(act: string, args: any, rev: number?): boolean
		args.Revision = rev or store:get(user).Household.Home.Revision
		return store:apply(
			user,
			"household-fixture:" .. game.HttpService:GenerateGUID(false),
			function(profile)
				return rules.edit(profile, act, args, econ.Homes, 123456, "Dormitory:153:78")
			end
		)
	end
	adapter.failAfter = 1
	assert(edit("Rent", { Tier = "Dorm" }), "Rent failed")
	assert(not edit("Rent", { Tier = "Dorm" }, 0), "Double rent charged")
	for i = 1, 10 do
		assert(
			edit("Place", { Kind = "Chair", R = i % 4, X = i - 7, Z = 0 }),
			"Furniture insert failed"
		)
	end
	assert(store:get(user).Balance == 8650, "Rent and furniture cost mismatch")
	local registry = family.new(store, adapter)
	local id = game.HttpService:GenerateGUID(false)
	assert(
		registry.start(user, {
			Id = id,
			Phase = "Create",
			Name = "Orbit",
			Preset = "Orbit",
			Colour = 2,
			Label = "Founder",
		}),
		"Family create failed"
	)
	assert(
		registry.start(other, { Id = id, Phase = "Join", Sponsor = user, Label = "Guest" }),
		"Family join failed"
	)
	assert(store:close(user) and store:close(other), "Close failed")
	store = Store.new(adapter)
	registry = family.new(store, adapter)
	assert(store:open(user) and store:open(other), "Reopen failed")
	d = store:get(user)
	assert(
		d.Household.Family.Id == id
			and store:get(other).Household.Family.Id == id
			and registry.get(id).Members[tostring(other)],
		"Lost membership"
	)
	assert(
		#d.Household.Home.Items == 10 and d.Balance == 8650 and d.Owned.volna and d.LicenseB,
		"Lost furniture or old property"
	)
	for i, v in d.Household.Home.Items do
		assert(v.Id == i and v.R == i % 4 and v.X == i - 7 and v.Z == 0, "Changed furniture")
	end
	assert(store:close(user) and store:close(other), "Final cleanup failed")
	return {
		ProfileVersion = d.Version,
		Items = #d.Household.Home.Items,
		Balance = d.Balance,
		FamilyMembers = 2,
		LegacyCar = true,
	}
end
