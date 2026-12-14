--!strict
-- Two independent profile leases sharing only a local in-memory adapter.
local Server = game.ServerScriptService.Server
local Schema = require(Server.data.ProfileSchema)
local Profiles = require(Server.data.ProfileStore)
local Memory = require(Server.data.MemoryAdapter)
local Rules = require(Server.game.TimedRideRules)
local Transit = require(Server.game.TransitPassengerService)
return function()
	local adapter = Memory.new()
	local first, reconnect = Profiles.new(adapter), Profiles.new(adapter)
	local user = 917510
	local id = "timed-test-917510"
	local target = { Name = "Литейная", X = 123.5, Y = 1.22, Z = -687 }
	for _, kind in { "Taxi", "Bus" } do
		local free = Schema.new()
		assert(Rules.purchase(free, "welcome-out-test", kind, 0, target))
		assert(
			Schema.valid(free),
			"Both old and current free-tour tickets must survive a reconnect"
		)
		assert(Rules.acknowledge(free, "welcome-out-test"))
		assert(Rules.purchase(free, "paid-route-test", kind, 0, target))
		assert(not Schema.valid(free), "An ordinary ticket must have a positive fare")
	end
	assert(first:open(user), "Unable to open isolated profile")
	local balance = first:get(user).Balance
	local function purchase(data: any): (boolean, string)
		return Rules.purchase(data, id, "Tram", 25, target)
	end
	-- The adapter saved the money and destination, then lost all three replies.
	adapter.failAfter = 3
	assert(
		not first:apply(user, "timed-fare:" .. id, purchase) and not first:get(user),
		"Unknown purchase outcome must freeze the old lease"
	)
	assert(first:close(user) and reconnect:open(user), "New server must acquire the profile")
	local service = Transit.new({
		profiles = reconnect,
		fleet = {},
		sessionFor = function() end,
		near = function()
			return false
		end,
	})
	assert(service.recover(user), "Passenger recovery must leave the prepaid destination intact")
	local restored = reconnect:get(user)
	local savedId, receipt = Rules.arrival(restored)
	assert(
		savedId == id and receipt.Target.X == target.X and restored.Balance == balance - 25,
		"Missing or refunded prepaid trip after reconnection"
	)
	assert(
		reconnect:apply(user, "timed-fare:" .. id, purchase),
		"Replay should resolve the saved transaction"
	)
	assert(reconnect:get(user).Balance == balance - 25, "Replaying a completed debit charged again")
	-- Already delivered, but the acknowledgement reply went missing. This login
	-- must have neither a refund nor an instruction to move the next character.
	adapter.failAfter = 3
	assert(not reconnect:apply(user, "timed-delivered:" .. id, function(data)
		return Rules.acknowledge(data, id)
	end), "Unknown acknowledgement must freeze the old lease")
	assert(reconnect:close(user) and first:open(user), "Third lease must open after a lost reply")
	local after = first:get(user)
	assert(
		after.Balance == balance - 25 and not Rules.arrival(after),
		"Acknowledged delivery replayed or was refunded"
	)
	assert(first:close(user), "Delivery lease did not close")
	-- A legacy interrupted reservation still refunds. Contradictory or interior
	-- destinations must be rejected without overwriting the source record.
	local legacy = Schema.copy(after)
	legacy.Lease = nil
	legacy.TransitReceipts[id] = { Kind = "Tram", Amount = 25, State = "Pending" }
	adapter.records["Player_" .. user] = legacy
	assert(
		reconnect:open(user) and service.recover(user),
		"Legacy reservation recovery did not complete"
	)
	assert(
		reconnect:get(user).Balance == balance and reconnect:close(user),
		"Legacy rider did not receive exactly one refund"
	)
	local corrupt = Schema.copy(restored)
	corrupt.Lease = nil
	corrupt.TransitReceipts[id].Target.Y = -500
	adapter.records["Player_" .. user] = corrupt
	assert(
		not reconnect:open(user)
			and adapter.records["Player_" .. user].TransitReceipts[id].Target.Y == -500,
		"Malformed destination was silently replaced"
	)
	local multiple = Schema.copy(restored)
	multiple.TransitReceipts["different-test"] = Schema.copy(restored.TransitReceipts[id])
	assert(not Schema.valid(multiple), "A profile cannot owe two trips simultaneously")
	return {
		lostPurchaseRecovered = true,
		lostAckRecovered = true,
		legacyRefund = true,
		corruptRejected = true,
	}
end
