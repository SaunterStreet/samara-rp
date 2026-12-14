--!strict
-- Calendar/economy rules and isolated MemoryAdapter retries. Never real storage.
return function(): any
	local root = game.ServerScriptService.Server
	local Rules, Config = require(root.game.DailyQuestRules), require(root.game.DailyQuestConfig)
	local Schema = require(root.data.ProfileSchema)
	local count = 0
	local function check(ok: boolean, why: string)
		assert(ok, why)
		count += 1
	end
	local function fresh(): any
		local data = Schema.new()
		Rules.ensure(data, 20000)
		return data
	end
	local function complete(data: any, day: number)
		Rules.event(data, "PassportShown", day, 7, 9)
		Rules.event(data, "Delivered", day)
		Rules.event(data, "FactoryPaid", day)
		Rules.event(data, "TransitRide", day)
	end
	local sum = { Money = 0, XP = 0, Tokens = 0 }
	local social, byId = 0, {}
	for _, task in Config.Tasks do
		byId[task.Id] = task.Reward
		social += if task.Social then 1 else 0
		check(
			task.Reward.Money >= 1500 and task.Reward.Money <= 3000,
			"Ordinary reward range: " .. task.Id
		)
		check(task.Reward.XP * 250 == task.Reward.Money, "Proportional XP: " .. task.Id)
		for key in sum do
			sum[key] += task.Reward[key]
		end
	end
	check(#Config.Tasks == 3 and social >= 1, "Three tasks including social")
	check(
		Config.Rewards.Hard.Money >= 5000
			and Config.Rewards.Hard.XP * 250 == Config.Rewards.Hard.Money,
		"Hard task policy"
	)
	check(
		Config.Bonus.Money == 5000 and Config.Bonus.Tokens == 1 and Config.Bonus.XP == 20,
		"All-three bonus"
	)
	check(Rules.day(75600 - 1) == 0 and Rules.day(75600) == 1, "21:00 UTC boundary")
	check(Rules.day(86400 - 1) == Rules.day(86400), "Midnight is not a second reset")
	check(
		Rules.day(20000 * 86400 + 75599) == 20000 and Rules.day(20000 * 86400 + 75600) == 20001,
		"Dated 20:59:59 to 21:00:00"
	)
	local data = fresh()
	check(
		Rules.valid(data.DailyQuests)
			and data.DailyQuests.Version == Config.Version
			and not data.DailyQuests.BonusClaimed,
		"Fresh v2 record"
	)
	local snap = Rules.snapshot(data)
	check(
		snap.ResetLabel == "21:00 UTC" and snap.NextReset == 20000 * 86400 + 75600,
		"Phone reset contract"
	)
	check(
		snap.Tasks[1].Reward.Money == 1500
			and snap.Tasks[2].Reward.Money == 2500
			and snap.Tasks[3].Reward.Money == 3000,
		"Distinct rewards in phone"
	)
	check(not Rules.event(data, "PassportShown", 20000, 7, 7), "Self is not social")
	check(not Rules.event(data, "PassportShown", 20000, 7, nil), "Missing peer rejected")
	check(not Rules.event(data, "PassportShown", 20000, 7, 0), "Invalid peer rejected")
	check(not Rules.event(data, "clientComplete", 20000), "No client completion")
	check(not Rules.event(data, "Delivered", 19999), "Late yesterday fact rejected")
	check(Rules.event(data, "PassportShown", 20000, 7, 9), "Verified peer counts")
	check(not Rules.event(data, "PassportShown", 20000, 7, 10), "Social saturates")
	check(not Rules.claim(data, 20000, "Work"), "Incomplete claim rejected")
	check(not Rules.claim(data, 19999, "Social"), "Wrong day rejected")
	check(not Rules.claim(data, 20000, "Unknown"), "Unknown task rejected")
	local balance, xp = data.Balance, data.Career.XP
	check(
		Rules.event(data, "Delivered", 20000) and Rules.event(data, "FactoryPaid", 20000),
		"Different paid jobs count"
	)
	check(not Rules.event(data, "Delivered", 20000), "Work saturates")
	check(
		Rules.event(data, "TransitRide", 20000) and not Rules.event(data, "TramRide", 20000),
		"Two civic facts count one ride"
	)
	check(data.Balance == balance and data.Career.XP == xp, "Progress pays nothing early")
	check(
		Rules.claim(data, 20000, "Social") and data.Balance == balance + byId.Social.Money,
		"Social exact reward, no premature bonus"
	)
	check(
		Rules.claim(data, 20000, "Work") and not data.DailyQuests.BonusClaimed,
		"Second claim gives no bonus"
	)
	local ok, result = Rules.claim(data, 20000, "Ride")
	check(ok and result == "DailyCompleted", "Third claim includes day bonus")
	check(
		data.Balance == balance + sum.Money + Config.Bonus.Money
			and data.Career.XP == xp + sum.XP + Config.Bonus.XP,
		"Exact money and proportional XP total"
	)
	check(
		data.DailyQuests.Tokens == sum.Tokens + Config.Bonus.Tokens
			and data.DailyQuests.DaysCompleted == 1
			and data.DailyQuests.BonusClaimed,
		"One day, exact tokens"
	)
	local paid = data.Balance
	for _, task in Config.Tasks do
		check(
			Rules.claim(data, 20000, task.Id)
				and data.Balance == paid
				and data.DailyQuests.DaysCompleted == 1,
			"Replay cannot repeat task/bonus: " .. task.Id
		)
	end
	Rules.ensure(data, 20010)
	check(
		data.Balance == paid
			and data.DailyQuests.DaysCompleted == 1
			and data.DailyQuests.Tokens == sum.Tokens + Config.Bonus.Tokens,
		"Skipped days preserve earned rewards"
	)
	check(
		data.DailyQuests.Progress.Work == 0 and not data.DailyQuests.BonusClaimed,
		"Fresh new-day progress and bonus"
	)
	Rules.ensure(data, 20009)
	check(data.DailyQuests.Day == 20010, "Backward clock cannot reset again")
	local boundary = fresh()
	complete(boundary, 20000)
	Rules.claim(boundary, 20000, "Social")
	check(Rules.event(boundary, "Delivered", 20001), "Paid event rotates before UI tick")
	check(
		boundary.DailyQuests.Progress.Work == 1
			and boundary.DailyQuests.Tokens == byId.Social.Tokens,
		"Reset event keeps tokens"
	)
	check(
		Rules.event(boundary, "PassportShown", 20001, 7, 9),
		"Yesterday social does not suppress new day"
	)
	local legacy = fresh()
	legacy.DailyQuests.Version, legacy.DailyQuests.BonusClaimed, legacy.DailyQuests.BonusLegacy =
		1, nil, nil
	legacy.DailyQuests.Progress.Work = 1
	legacy.DailyQuests.Tokens, legacy.DailyQuests.DaysCompleted = 7, 4
	check(Schema.migrate(legacy) ~= nil, "Legacy v1 field accepted")
	Rules.ensure(legacy, 20000)
	check(
		legacy.DailyQuests.Version == Config.Version
			and legacy.DailyQuests.Progress.Work == 1
			and legacy.DailyQuests.Tokens == 7
			and legacy.DailyQuests.DaysCompleted == 4,
		"In-day migration preserves progress and counters"
	)
	local oldDone = fresh()
	complete(oldDone, 20000)
	oldDone.DailyQuests.Claimed = { Social = true, Work = true, Ride = true }
	oldDone.DailyQuests.Version, oldDone.DailyQuests.BonusClaimed, oldDone.DailyQuests.BonusLegacy =
		1, nil, nil
	oldDone.DailyQuests.DaysCompleted = 4
	local oldMoney = oldDone.Balance
	Rules.ensure(oldDone, 20000)
	check(
		oldDone.DailyQuests.BonusLegacy
			and Rules.claim(oldDone, 20000, "Ride")
			and oldDone.Balance == oldMoney
			and oldDone.DailyQuests.DaysCompleted == 4,
		"Previously finished day cannot retroactively pay again"
	)
	local damaged = Schema.copy(data)
	damaged.DailyQuests.Progress.Work = 100
	check(Schema.migrate(damaged) == nil, "Corrupt progress rejected")
	damaged = fresh()
	damaged.DailyQuests.BonusClaimed = true
	check(not Rules.valid(damaged.DailyQuests), "Uncompleted claimed bonus rejected")
	local cap = fresh()
	complete(cap, 20000)
	Rules.claim(cap, 20000, "Social")
	Rules.claim(cap, 20000, "Work")
	cap.Balance = 1000000000 - byId.Ride.Money
	check(
		not Rules.claim(cap, 20000, "Ride") and not cap.DailyQuests.Claimed.Ride,
		"Combined reward overflow is atomic"
	)
	local adapter = require(root.data.MemoryAdapter).new()
	local profiles = require(root.data.ProfileStore).new(adapter)
	check(profiles:open(990092), "Open isolated profile")
	check(
		profiles:apply(990092, "fixture", function(candidate)
			Rules.ensure(candidate, 20000)
			complete(candidate, 20000)
			Rules.claim(candidate, 20000, "Social")
			Rules.claim(candidate, 20000, "Work")
			return true, "Ready"
		end),
		"Prepare final claim"
	)
	local initial = profiles:get(990092).Balance
	adapter.failAfter = 1
	check(
		profiles:apply(990092, "daily:claim:20000:Ride", function(candidate)
			return Rules.claim(candidate, 20000, "Ride")
		end),
		"Unknown final-claim outcome retries safely"
	)
	check(
		profiles:get(990092).Balance == initial + byId.Ride.Money + Config.Bonus.Money,
		"Unknown outcome pays task plus bonus once"
	)
	for i = 1, 140 do
		assert(profiles:apply(990092, "journal-" .. i))
	end
	local once = profiles:get(990092).Balance
	check(profiles:apply(990092, "daily:claim:20000:Ride", function(candidate)
		return Rules.claim(candidate, 20000, "Ride")
	end) and profiles:get(990092).Balance == once, "Bonus claim flag survives journal eviction")
	check(profiles:close(990092) and profiles:open(990092), "Rejoin isolated profile")
	check(
		profiles:get(990092).DailyQuests.BonusClaimed
			and profiles:get(990092).DailyQuests.DaysCompleted == 1,
		"Bonus persists across rejoin"
	)
	profiles:close(990092)
	return { passed = count, failed = 0, integrationJournalWrites = 140 }
end
