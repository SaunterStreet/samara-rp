--!strict
-- Test the old city profile and the social data together in two isolated sessions.
local root = game.ServerScriptService.Server
local Schema = require(root.data.ProfileSchema)
local Store = require(root.data.ProfileStore)
local Memory = require(root.data.MemoryAdapter)
local Factions = require(root.game.FactionRules)
local Photos = require(root.game.PhotoRules)
local Shops = require(root.game.BusinessRules)
local adapter = Memory.new()
local uid, now = 932, os.time()
local old = Schema.new()
old.Faction, old.Photos, old.Business = nil, nil, nil
old.Owned.volna, old.Balance = true, 6142
adapter.records.Player_932 = old
local first = Store.new(adapter)
assert(first:open(uid), "open pre-social profile")
local d = first:get(uid)
assert(
	d.Owned.volna and d.Balance == 6142 and d.Business == nil,
	"wallet, car and lazy inventory migrated"
)
assert(
	#d.Photos.Frames == 0 and Factions.protected(d.Faction, now),
	"new album and newcomer protection"
)
local frame = {
	Id = "a5ca00a0-0100-8000-9999-000000000001",
	When = now,
	Light = 720,
	Zone = 1,
	Location = { 12, 4, -35 },
	Camera = { 0, 0, 10, 0, 0, 60 },
	Filter = 1,
	Ground = 0x966A47,
	GroundY = -20,
	Parts = {},
	Actors = {},
}
local function record(candidate: any): (boolean, string)
	assert(Factions.apply(candidate.Faction, "Medic", 2, 0, now), "qualified medic joins")
	assert(
		Factions.note(candidate.Faction, "profile-check", "Joined", 0, now),
		"duty record appended"
	)
	assert(Photos.add(candidate.Photos, frame), "frame accepted")
	Shops.wallet(candidate).Goods.Juice = 2
	return true, "Saved"
end
assert(first:apply(uid, "test-social-record", record), "transaction saved")
assert(first:close(uid), "first session released")
local second = Store.new(adapter)
assert(second:open(uid), "second session opened")
local restored = second:get(uid)
assert(
	restored.Balance == 6142 and restored.Owned.volna and restored.Business.Goods.Juice == 2,
	"existing wallet, car and stock preserved"
)
assert(
	restored.Faction.Role == "Medic" and #restored.Faction.Log == 1,
	"duty rank and log persisted"
)
assert(
	#restored.Photos.Frames == 1 and restored.Photos.Frames[1].Id == frame.Id,
	"album retained original frame"
)
assert(Schema.valid(restored), "whole restored profile is valid")
assert(second:close(uid), "second session released")
local malformed = Schema.new()
malformed.Balance, malformed.Photos = 7002, { Version = 1, Frames = "unreadable" }
adapter.records.Player_933 = malformed
assert(not second:open(933), "refuse malformed saved data")
assert(
	adapter.records.Player_933.Balance == 7002
		and adapter.records.Player_933.Photos.Frames == "unreadable",
	"invalid profile remains untouched"
)
return {
	passed = true,
	storage = "isolated MemoryAdapter",
	money = restored.Balance,
	items = restored.Business.Goods.Juice,
	role = restored.Faction.Role,
	photos = #restored.Photos.Frames,
	priorCorruptProfilePreserved = true,
}
