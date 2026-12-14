--!strict
-- Run against an isolated in-memory profile. No player state or live DataStore.
return function()
	local server = game:GetService("ServerScriptService").Server
	local rules = require(server.game.DailyQuestRules)
	local data = require(server.data.ProfileSchema).new()
	local monday = 21004
	while (monday + 3) % 7 ~= 0 do
		monday += 1
	end
	local function ready(d: number)
		assert(rules.ensure(data, d), "day setup")
		assert(not rules.event(data, "HomeVisit", d, 5, 5), "self-visit rejected")
		assert(rules.event(data, "HomeVisit", d, 5, 7), "a real visit")
		assert(rules.event(data, "FactoryPaid", d), "factory operation")
		assert(rules.event(data, "Delivered", d), "delivery operation")
		assert(rules.event(data, "TransitRide", d), "transit ride")
		for _, id in { "Social", "Work", "Ride" } do
			assert(rules.claim(data, d, id), "claim task")
		end
		local total = data.Balance
		assert(rules.claim(data, d, "Social") and total == data.Balance, "claim replay")
	end
	ready(monday)
	ready(monday + 2)
	ready(monday + 4)
	assert(
		data.DailyQuests.LoginDays == 3
			and data.DailyQuests.WeekCount == 3
			and data.DailyQuests.WeekPin,
		"week progress and reward"
	)
	assert(rules.ensure(data, monday + 8), "new week setup")
	assert(
		data.DailyQuests.LoginDays == 4
			and data.DailyQuests.WeekCount == 0
			and data.DailyQuests.WeekPin,
		"weekly reward survives"
	)
	assert(
		rules.ensure(data, monday + 8) and data.DailyQuests.LoginDays == 4,
		"same day counted once"
	)
	data.DailyQuests.PlaySeconds = 1500
	assert(
		rules.ensure(data, monday + 19) and data.DailyQuests.PlaySeconds == 1500,
		"play clock survives gap"
	)
	assert(
		#rules.snapshot(data).Tasks == 3 and rules.valid(data.DailyQuests),
		"three valid objectives"
	)
	return "Three goals, self-interaction rejected, missed days, ten-day gap, weekly pin, new week and replay passed"
end
