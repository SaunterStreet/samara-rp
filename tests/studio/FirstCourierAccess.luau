--!strict
-- Read-only canonical Server Play check. No order is issued or paid.
local registry = require(game.ReplicatedStorage.Shared.world.CityRegistry).active()
assert(registry and registry.Manual, "Expected the hand-built city")
local access = require(game.ServerScriptService.Server.game.CourierAccess)
local authored = registry.ServiceAddresses.DepotIntro
assert(authored and #authored == 1, "Missing the introductory workshop delivery")
local city = { manual = true, registry = registry, deliveries = registry.Addresses }
local origin = registry.SpawnFrames.Work[1].Position
local intro = access.forOrder(city, origin, 0, 0)
assert(intro.Id == authored[1].Id, "New player must receive the workshop order")
local count = #city.deliveries
assert(count >= 300, "Every apartment house takes courier orders")
local seen = {}
for ticket = 0, count - 1 do
	local regular = access.forOrder(city, origin, ticket, 1)
	assert(
		regular.Id ~= intro.Id and not seen[regular.Id],
		"Unexpected repeat or introductory order"
	)
	seen[regular.Id] = true
end
return game.HttpService:JSONEncode({ introduction = intro.Id, regular = count })
