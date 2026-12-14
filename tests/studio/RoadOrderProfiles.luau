--!strict
-- Runs against a private in-memory adapter. It never uses the live player's profile.
local Server = game.ServerScriptService.Server
local Config = require(Server.game.EconomyConfig).RoadOrder
local Schema = require(Server.data.ProfileSchema)
local Profiles = require(Server.data.ProfileStore)
local Memory = require(Server.data.MemoryAdapter)
local Road = require(Server.game.RoadOrderRules)
local function run(): any
	local adapter = Memory.new()
	local old = Schema.new()
	old.Balance = 7300
	old.Owned.volna = true
	old.RoadOrder = nil
	adapter.records.Player_809 = old
	local first, nextServer = Profiles.new(adapter), Profiles.new(adapter)
	assert(first:open(809))
	local migrated = first:get(809)
	assert(
		migrated.Balance == 7300 and migrated.Owned.volna and migrated.RoadOrder.Remaining == 0,
		"Legacy wallet and vehicle must survive migration"
	)
	local now = os.time()
	local function issue(data: any): (boolean, string)
		return Road.issue(data, {
			Id = "join-case",
			Amount = Config.DetentionDebt,
			At = now,
			Reason = "Practice",
			Station = "Fixture",
			Place = "Fixture",
		}, Config, "volna")
	end
	local ok, reason = first:apply(809, "fine:join-case", issue)
	assert(ok, reason)
	assert(first:get(809).RoadOrder.Remaining == 1800, "New sentence must start at thirty minutes")
	assert(first:apply(809, "serve:part", function(data)
		return Road.serve(data, 137)
	end))
	assert(first:close(809))
	assert(nextServer:open(809))
	local resumed = nextServer:get(809)
	assert(
		resumed.RoadOrder.Remaining == 1663 and Road.debt(resumed.RoadOrder) == Config.DetentionDebt,
		"Only time actually served may be deducted"
	)
	assert(nextServer:apply(809, "serve:part", function()
		error("Replayed time was charged again")
	end))
	assert(
		nextServer:get(809).RoadOrder.Remaining == 1663,
		"Replayed checkpoint must not consume time twice"
	)
	assert(nextServer:apply(809, "serve:rest", function(data)
		return Road.serve(data, 1663)
	end))
	local released = nextServer:get(809)
	assert(
		released.Balance == 7300 and released.Owned.volna and released.RoadOrder.Remaining == 0,
		"Release must preserve the balance and ownership"
	)
	assert(Road.debt(released.RoadOrder) == 0, "Remaining debt must be waived")
	assert(nextServer:close(809))
	local broken = Schema.new()
	broken.RoadOrder.Remaining = -12
	adapter.records.Player_810 = broken
	assert(not first:open(810), "Malformed sentence must fail profile loading")
	assert(
		adapter.records.Player_810.RoadOrder.Remaining == -12,
		"Malformed record must be preserved"
	)
	return {
		retainedAcrossStores = 1663,
		debtAfterRelease = 0,
		balance = 7300,
		malformedPreserved = true,
	}
end
return run
