--!strict
-- Memory profiles/journals only. No game DataStore or player inventory is touched.
return function(serverRoot: any): any
	local root = serverRoot or game.ServerScriptService.Server
	local Career = require(root.game.CareerRules)
	local Config = require(root.game.EconomyConfig)
	local News = require(root.game.NewsRules)
	local now = os.time()
	local Gate = require(root.game.OperationGate)
	local Activity = require(root.game.ActivityXP)
	local Schema = require(root.data.ProfileSchema)
	local Memory = require(root.data.MemoryAdapter)
	local Store = require(root.data.ProfileStore)
	local Settlement = require(root.game.TaxiSettlement)
	local passed = 0
	local function check(value: boolean, message: string)
		assert(value, message)
		passed += 1
	end
	local function equal(a: any, b: any): boolean
		if type(a) ~= type(b) then
			return false
		end
		if type(a) ~= "table" then
			return a == b
		end
		for k, v in a do
			if not equal(v, b[k]) then
				return false
			end
		end
		for k in b do
			if a[k] == nil then
				return false
			end
		end
		return true
	end
	for _, level in { 1, 2, 10, 20, 50 } do
		check(math.abs(Career.multiplier(level) - (1 + 0.1 * (level - 1))) < 1e-8, "Multiplier")
		check(
			Career.quote(Career.threshold(level), "FactorySort", 0, nil, now)
				== math.floor(
					math.round(
						Config.Operations.FactorySort.BasePay
							* (level + 9)
							/ 10
							* 1.1
							* (1 + News.percent("FactorySort", now) / 100)
							* 60
					) / 60
				),
			"Piecework price"
		)
	end
	for kind, row in Config.Operations do
		check(
			math.abs(
				row.BasePay * row.OperationsPerMinute
					- Config.TargetPerMinute * (1 + Config.PremiumPercent[kind] / 100)
			) <= row.OperationsPerMinute * 0.5 + 0.01,
			"L1 target per operation"
		)
		check(row.MinimumSeconds > 0 and row.XP > 0, "Explicit physical/XP contract")
	end
	for _, pair in
		{
			{ "MopedCourier", "Courier" },
			{ "Factory", "FactorySort" },
			{ "postal", "postal" },
			{ "mechanic", "mechanic" },
			{ "construction", "construction" },
		}
	do
		local name, operation = pair[1], pair[2]
		local count = math.ceil(15 * 60 / Config.Operations[operation].CycleSeconds)
		local career = { [operation] = count - 1 }
		check(Career.rank(career, name).Bonus == 10, "Previous paid operations determine the rank")
		if name == "Factory" then
			career.FactoryPack = 1
		else
			career[operation] = count
		end
		check(Career.rank(career, name).Bonus == 20, "Shift name and payment operation share rank")
		career[operation] = count * 5
		check(
			Career.rank(career, name).Bonus == 30,
			"Master threshold uses the real paid operation"
		)
	end
	for level = 1, 20 do
		for _, fraction in { 0, 0.5, 0.99 } do
			local old = Schema.new()
			old.Version = 3
			local low = 120 * (level - 1) * (level + 2)
			local high = 120 * level * (level + 3)
			old.Career = {
				XP = low + math.floor((high - low) * fraction),
				PayRemainder = 17,
				WorkSeconds = 900,
				Earned = 5678,
			}
			old.Balance = 23456
			old.Owned.volna = true
			old.LicenseB = true
			old.Civic.Passport = true
			old.Civic.Bank = true
			old.Civic.Phone = true
			old.Immersion.PhoneModel = "YouPhone"
			old.Immersion.BankCard = { Id = "CP-90333", Design = 2, Signed = true, Issued = 0 }
			old.Quests.Completed.Passport = true
			local before = Schema.copy(old)
			local migrated = Schema.migrate(old)
			check(
				migrated and Schema.valid(migrated) and migrated.Version == 5,
				"v3 migrates to valid v5"
			)
			check(Career.level(migrated.Career.XP) == level, "No level downgrade")
			check(
				migrated.Balance == 23456 and migrated.Owned.volna and migrated.LicenseB,
				"Money/property/license preserved"
			)
			check(
				equal(migrated.Immersion, before.Immersion)
					and equal(migrated.Civic, before.Civic)
					and equal(migrated.Quests, before.Quests),
				"Documents/quests preserved"
			)
			check(
				migrated.Career.PayRemainder == 17
					and migrated.Career.WorkSeconds == 900
					and migrated.Career.Earned == 5678,
				"Historical counters preserved"
			)
			check(
				equal(Schema.migrate(migrated), migrated) and equal(old, before),
				"Repeat is idempotent; input not mutated"
			)
		end
	end
	local adapter = Memory.new()
	local store = Store.new(adapter)
	local bad = Schema.new()
	bad.Version = 3
	bad.Career.XP = -1
	adapter.records.Player_90502 = Schema.copy(bad)
	local opened, reason = store:open(90502)
	check(not opened and reason == "InvalidProfile", "Damaged profile rejected")
	check(equal(adapter.records.Player_90502, bad), "Damaged data not overwritten")
	local malformed = Schema.new()
	malformed.Balance = 0 / 0
	check(Schema.migrate(malformed) == nil, "NaN rejected before migration")
	check(store:open(90501), "New memory profile")
	adapter.failAfter = 1
	check(
		store:apply(90501, "piece:one", function(data)
			Career.applyOperation(data, "Courier", now)
			return true, "Paid"
		end),
		"Unknown commit retry"
	)
	local paid = store:get(90501)
	check(
		paid.Balance == 1000 + Career.quote(0, "Courier", 0, nil, now)
			and paid.Career.XP == 3 * News.xp("Courier", now)
			and paid.Career.Operations.Courier == 1,
		"One operation, not seconds"
	)
	check(
		store:apply(90501, "piece:one", function(data)
			Career.applyOperation(data, "Courier", now)
			return true, "Paid"
		end),
		"Replay"
	)
	check(
		store:get(90501).Balance == 1000 + Career.quote(0, "Courier", 0, nil, now),
		"No repeat payout"
	)
	local proof = Gate.begin("Courier", Vector3.zero, 0)
	Gate.addRoute(proof, 900)
	check(not Gate.ready(proof, 1, 90501), "Impossible delivery rejected")
	check(
		Gate.ready(proof, 60, 90501) and Gate.ready(proof, 600, 90501),
		"Waiting changes eligibility, never price"
	)
	local walk = Gate.begin("FactorySort", Vector3.zero, 0)
	check(not Gate.step(walk, Vector3.new(100, 0, 0), 1, 2, 90501), "Step teleport rejected")
	check(Gate.step(walk, Vector3.new(100, 0, 0), 10, 2, 90501), "Physical step accepted")
	local active = {}
	Activity.sample(active, 0, true)
	for i = 1, 1500 do
		Activity.sample(active, i * 0.2, false)
	end
	check(
		active.Seconds >= 119.9 and active.Seconds <= 120.3,
		"Idle grace expires after two minutes"
	)
	local walking = {}
	for i = 0, 300 do
		Activity.sample(walking, i * 0.2, true)
	end
	check(math.abs(walking.Seconds - 60) < 0.001, "Active minute counted once")
	check(store:open(90503) and store:open(90504), "Taxi participants")
	local journal = Memory.new()
	local taxi = Settlement.new({
		profiles = store,
		journal = journal,
		clock = function()
			return now
		end,
	})
	local request =
		{ Id = "economy-taxi-001", RiderId = 90503, DriverId = 90504, Fare = 100, Seconds = 60 }
	local outcome = taxi.begin(request)
	check(
		outcome.State == "Complete" and outcome.DriverWage == Career.quote(0, "Taxi", 0, nil, now),
		"Taxi piecework financial completion"
	)
	check(
		store:get(90503).Balance == 900
			and store:get(90504).Balance == 1000 + Career.quote(0, "Taxi", 0, nil, now),
		"Passenger fare included in wage"
	)
	check(
		store:get(90504).Career.XP == 2 * News.xp("Taxi", now)
			and store:get(90504).Career.WorkSeconds == 0,
		"Taxi XP is per operation"
	)
	taxi.begin(request)
	check(
		store:get(90504).Balance == 1000 + Career.quote(0, "Taxi", 0, nil, now),
		"Taxi replay no duplicate"
	)
	local legacy =
		{ Id = "economy-taxi-legacy", RiderId = 90503, DriverId = 90504, Fare = 100, Seconds = 60 }
	check(taxi.reserve(legacy).State == "Held", "Reserved journal before upgrade")
	journal.records["TaxiT_" .. legacy.Id].QuotedWage = 480
	journal.records["TaxiT_" .. legacy.Id].QuotedXP = nil -- Older journal format
	local oldPaid = taxi.complete(legacy.Id)
	check(oldPaid.State == "Complete" and oldPaid.DriverWage == 480, "Frozen legacy wage preserved")
	local fault =
		{ Id = "economy-taxi-fault", RiderId = 90503, DriverId = 90504, Fare = 100, Seconds = 900 }
	journal.failAfter = 1
	taxi.begin(fault)
	local resumed = taxi.begin(fault)
	check(
		resumed.State == "Complete" and resumed.DriverWage == Career.quote(0, "Taxi", 0, nil, now),
		"Journal lost reply recovers fixed operation"
	)
	check(
		store:get(90504).Balance == 1480 + 2 * Career.quote(0, "Taxi", 0, nil, now)
			and store:get(90504).Career.Operations.Taxi == 3,
		"No duration bonus or duplicate after recovery"
	)
	local live = { Id = "economy-live-taxi-1", RiderId = 90503, DriverId = 90504, Fare = 120 }
	local driverBefore, riderBefore = store:get(live.DriverId), store:get(live.RiderId)
	local expectedWage = Career.quote(
		driverBefore.Career.XP,
		"Taxi",
		driverBefore.Career.PayRemainder,
		driverBefore.Career.Operations,
		now
	) + Config.LivePassengerBonus
	check(taxi.reserveTrip(live).State == "Held", "Live fare reserved at pickup")
	check(
		not store:get(live.DriverId).DailyQuests
			or store:get(live.DriverId).DailyQuests.Progress.Social == 0,
		"Booking does not qualify as shared play"
	)
	adapter.failAfter = 1
	local actual = taxi.freezeWorkSeconds(live.Id, 60)
	check(
		actual.State == "Complete" and actual.DriverWage == expectedWage,
		"Only verified live dropoffs earn the passenger bonus"
	)
	check(taxi.freezeWorkSeconds(live.Id, 60).State == "Complete", "Frozen live fare replays")
	for _, uid in { live.DriverId, live.RiderId } do
		check(store:close(uid) and store:open(uid), "Reopen participant profile")
		check(store:get(uid).DailyQuests.Progress.Social == 1, "Shared taxi credit survived rejoin")
	end
	local driverAfter, riderAfter = store:get(live.DriverId), store:get(live.RiderId)
	check(
		driverAfter.Balance == driverBefore.Balance + expectedWage
			and driverAfter.Career.Operations.Taxi == driverBefore.Career.Operations.Taxi + 1,
		"Driver received one wage with one bonus"
	)
	check(
		riderAfter.Balance == riderBefore.Balance - live.Fare
			and riderAfter.TransportSocial.Ride.Id == live.Id
			and not riderAfter.TransportSocial.Outbox,
		"Single fare charged; optional tips recover; no duplicate bonus outbox"
	)
	-- Recovery can run on a different UTC date. The signed wage/XP promise
	-- must be applied verbatim even when today's job no longer earns double.
	for day = 20500, 20865 do
		local edition = News.snapshot(day * 86400)
		if edition.XPJob ~= "Taxi" then
			continue
		end
		now = edition.XPEnd - 1
		local queued = {
			Id = "news-frozen-taxi-1",
			RiderId = 90503,
			DriverId = 90504,
			Fare = 40,
			Seconds = 60,
		}
		assert(taxi.reserve(queued).State == "Held", "Held double-XP agreement")
		local obligation = journal.records["TaxiT_" .. queued.Id]
		local beforeXP, beforeMoney = store:get(90504).Career.XP, store:get(90504).Balance
		check(obligation.QuotedXP == Config.Operations.Taxi.XP * 2, "Evening double XP frozen")
		now = (day + 1) * 86400
		check(taxi.complete(queued.Id).State == "Complete", "Finish held agreement on next day")
		taxi.complete(queued.Id)
		check(
			store:get(90504).Career.XP == beforeXP + obligation.QuotedXP
				and store:get(90504).Balance == beforeMoney + obligation.QuotedWage,
			"Nightly rollover and replay preserve wage and XP exactly once"
		)
		break
	end
	local nextData = store:get(90501)
	Career.addXP(nextData, Career.threshold(2) - nextData.Career.XP)
	check(#Career.levelRewards(nextData) == 1, "Operation/active XP creates level notice")
	check(
		Career.ackLevel(nextData, 2) and #Career.levelRewards(nextData) == 0,
		"Level notice acknowledged once"
	)
	check(not Career.ackLevel(nextData, 50), "Cannot acknowledge an unearned level")
	store:close(90501)
	store:close(90503)
	store:close(90504)
	return { Passed = passed, Storage = "MemoryAdapter only" }
end
