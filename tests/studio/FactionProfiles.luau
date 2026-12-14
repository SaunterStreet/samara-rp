--!strict
-- Two independent stores share only this test adapter.
local server = game.ServerScriptService.Server
local Schema = require(server.data.ProfileSchema)
local Profiles = require(server.data.ProfileStore)
local Rules = require(server.game.FactionRules)
local Road = require(server.game.RoadOrderRules)
local config = require(server.game.EconomyConfig).RoadOrder
return function(): any
	local memory = require(server.data.MemoryAdapter).new()
	local old = Schema.new()
	old.Balance, old.Owned.volna, old.Faction = 8150, true, nil
	memory.records.Player_913 = old
	local a, b = Profiles.new(memory), Profiles.new(memory)
	assert(a:open(913))
	local migrated = a:get(913)
	assert(
		migrated.Balance == 8150 and migrated.Owned.volna and not migrated.Faction.RP,
		"Wallet, car and consent migration"
	)
	local now = os.time()
	local row = {
		Id = "street-sensor",
		At = now,
		Station = "Street",
		Place = "Street",
		Reason = "Speed",
		Speed = 72,
		Limit = 50,
	}
	assert(a:apply(913, "faction-test:rp", function(d)
		d.Faction.RP, d.Faction.JoinedAt = true, now - 601
		return true, "Ready"
	end))
	assert(a:apply(913, "faction-test:ticket", function(d)
		local valid, why = Rules.fine(d.Faction, now, row, true, true, true, 15)
		if not valid then
			return false, why
		end
		return Road.issue(d, row, config, "volna")
	end))
	assert(a:close(913) and b:open(913), "New lease after initial close")
	assert(
		b:get(913).Balance == 8150 and b:get(913).Owned.volna and #b:get(913).RoadOrder.Ledger == 1,
		"Exactly one confirmed ticket persisted"
	)
	assert(b:apply(913, "faction-test:ticket", function()
		error("Already settled")
	end))
	local duplicate, why = b:apply(913, "faction-test:second", function(d)
		return Rules.fine(d.Faction, now + 2, row, true, true, true, 3)
	end)
	assert(not duplicate and why == "FineLimit", "Second inspector must honor saved cooldown")
	assert(b:apply(913, "faction-test:duty", function(d)
		return Rules.apply(d.Faction, "Clerk", 5, 0, now)
	end))
	assert(b:apply(913, "faction-test:pay", function(d)
		return Rules.reward(d, "receipt", 222, now, 1.5, "Clerk")
	end))
	assert(b:close(913) and a:open(913), "Return to the first server after closing the second")
	local final = a:get(913)
	assert(
		final.Faction.Role == "Clerk"
			and final.Faction.Tasks == 1
			and final.Career.Earned == 66
			and final.Balance == 8216,
		"Membership, salary and rank credit persisted"
	)
	assert(a:close(913))
	return {
		Migrated = true,
		Wallet = 8216,
		RestoredRank = 1,
		ConfirmedTickets = 1,
		ReplayedCharge = false,
		CooldownSurvivedRejoin = true,
	}
end
