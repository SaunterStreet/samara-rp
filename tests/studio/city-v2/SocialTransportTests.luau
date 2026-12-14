--!strict
return function(): any
	local server = game.ServerScriptService.Server
	local Rules = require(server.game.TransportSocialRules)
	local Schema = require(server.data.ProfileSchema)
	local passed = 0
	local function check(ok: boolean, why: string)
		assert(ok, why)
		passed += 1
	end
	local CivicSchema = require(server.data.CivicSchema)
	check(CivicSchema.ownerId(-1, true, 0), "Local Studio player can receive passport")
	check(CivicSchema.ownerId(123, false, 123), "Real owner unchanged")
	check(not CivicSchema.ownerId(-1, false, 123), "No negative production owner")
	check(not CivicSchema.ownerId(-1, true, 123), "No negative published Studio owner")
	check(not CivicSchema.ownerId(0, true, 0), "No zero owner")
	check(not CivicSchema.ownerId(-9, true, 0), "Bounded local client identity")
	local source = Schema.new()
	local Work = require(server.game.TransportWorkService)
	local fixture = Instance.new("Folder")
	local waiting, exiting, onboard =
		Instance.new("Model"), Instance.new("Model"), Instance.new("Model")
	waiting.Parent, exiting.Parent, onboard.Parent = fixture, fixture, fixture
	local boarding = {
		boardStarted = 100,
		boarded = false,
		spawnBoarding = true,
		boarding = { model = waiting },
		exiting = { model = exiting },
		onboard = { model = onboard },
	}
	Work.prioritizeLivePassengers(boarding, false, 200)
	check(
		not boarding.boarded and waiting.Parent == fixture and exiting.Parent == fixture,
		"Without a live passenger the ordinary NPC flow is preserved"
	)
	Work.prioritizeLivePassengers(boarding, true, 104.999)
	check(
		boarding.boarded and not boarding.spawnBoarding and boarding.boarding == nil,
		"A physically seated player takes priority over waiting NPC boarding"
	)
	check(
		waiting.Parent == nil and exiting.Parent == fixture,
		"Cancel the waiting NPC but allow the normal exit animation first"
	)
	Work.prioritizeLivePassengers(boarding, true, 105)
	check(
		boarding.exiting == nil and exiting.Parent == nil,
		"A stuck decorative exit cannot reach the 45 second live-trip cancellation"
	)
	check(
		boarding.onboard.model == onboard and onboard.Parent == fixture,
		"Priority never ejects an onboard rider or touches passenger fares"
	)
	Work.prioritizeLivePassengers(boarding, true, 200)
	check(boarding.boarded and boarding.exiting == nil, "Priority cleanup is repeatable")
	local human = Instance.new("Humanoid")
	human.Parent = onboard
	local otherModel = Instance.new("Model")
	otherModel.Parent = fixture
	local stranger = Instance.new("Humanoid")
	stranger.Parent = otherModel
	local occupied: any = { Occupant = human }
	local spare: any = {}
	local car: any = { seat = {}, passengerSeats = { occupied, spare } }
	local record = { car = car }
	local taskAtStop = { record = record, onboard = { model = onboard, human = human } }
	check(Work.onlyJobResidentAboard(taskAtStop, record), "Own rider allows voluntary end of shift")
	spare.Occupant = stranger
	check(not Work.onlyJobResidentAboard(taskAtStop, record), "Other passenger keeps their seat")
	spare.Occupant, car.seat.Occupant = nil, stranger
	check(not Work.onlyJobResidentAboard(taskAtStop, record), "An occupied cab stays in service")
	car.seat.Occupant = nil
	check(
		not Work.onlyJobResidentAboard(taskAtStop, { car = car }),
		"An unrelated record stays untouched"
	)
	fixture:Destroy()
	local Taxi = require(server.game.TaxiTripService)
	for _, v in
		{
			{ 0, 0, true },
			{ 0, 34.999, true },
			{ 0, 35, false },
			{ 0, 36, false },
			{ 10, 9, false },
			{
				0,
				0 / 0,
				false,
			},
		}
	do
		check(Taxi.playerWindow(v[1], v[2]) == v[3], "Live taxi priority boundary")
	end
	local Routes = require(game.ReplicatedStorage.Shared.world.TransitRoutes)
	local registry = require(game.ReplicatedStorage.Shared.world.CityRegistry).active()
	assert(registry, "City V2 registry required")
	local taxiBay = registry.BaysById.Taxi[1].Position
	local pickup = Vector3.new(147, 3.2, -330)
	local approach = Routes.drivingPath(taxiBay, pickup)
	check(
		approach ~= nil
			and #approach >= 2
			and Taxi.routeEndpointsValid(taxiBay, pickup, approach[1], approach[#approach]),
		"A first player order is reachable from the authored taxi depot bay"
	)
	check(
		not Taxi.routeEndpointsValid(
			Vector3.zero,
			Vector3.zero,
			Vector3.new(129, 0, 0),
			Vector3.zero
		),
		"Reject a distant disconnected road"
	)
	check(
		not Taxi.routeEndpointsValid(
			Vector3.zero,
			Vector3.zero,
			Vector3.zero,
			Vector3.new(0, 0, 26)
		),
		"Keep destination reachability bounded"
	)
	check(
		not Taxi.routeEndpointsValid(
			Vector3.zero,
			Vector3.zero,
			Vector3.new(0 / 0, 0, 0),
			Vector3.zero
		),
		"Reject nonfinite road access"
	)
	local NPC = require(server.game.NPCTaxiService)
	local ExitRules = require(server.game.TransitPassengerService)
	check(ExitRules.releaseWindow(10, 10.5), "A seat release has a bounded server window")
	check(not ExitRules.releaseWindow(10, 11.01), "No stale seat release lease")
	check(not ExitRules.releaseWindow(10, 9), "No backwards release clock")
	check(not ExitRules.releaseWindow(nil, 10), "No release without a server detach")
	check(
		ExitRules.exitContinuity(false, false, false, true, 3, true),
		"Exact own seat may replicate release late"
	)
	check(
		not ExitRules.exitContinuity(true, false, false, true, 3, true),
		"Lost continuity remains terminal"
	)
	check(
		not ExitRules.exitContinuity(false, false, false, false, 3, true),
		"No release outside cabin"
	)
	check(
		not ExitRules.exitContinuity(false, false, false, true, 13, true),
		"No remote seat release"
	)
	check(
		not ExitRules.exitContinuity(false, false, false, true, 3, false),
		"A different seat cannot grant release"
	)
	check(
		NPC.pickupReady(15, 0.1, true),
		"A stopped taxi near pickup can open before its blocked watchdog"
	)
	check(not NPC.pickupReady(19, 0.1, true), "A distant obstruction cannot authorize pickup")
	check(not NPC.pickupReady(15, 1.2, true), "No boarding while moving")
	check(not NPC.pickupReady(15, 0.1, false), "An unobstructed taxi reaches its authored target")
	check(not NPC.pickupReady(0 / 0, 0.1, true), "Invalid route distance cannot authorize pickup")
	local path = Routes.compile({ Vector3.zero, Vector3.new(0, 0, -100) }, false)
	for _, speed in { 0, 5, 15, 25 } do
		local command = NPC.command(path, CFrame.new(0, 3, 0), Vector3.new(0, 0, -speed), 0)
		check(
			command.Fault == nil
				and command.Throttle == command.Throttle
				and math.abs(command.Steer) <= 1,
			"Accepted car has complete NPC controller parameters"
		)
	end
	check(Schema.valid(source), "Old profile without social fields remains valid")
	check(
		Rules.finish(source, "ride-test-0001", 990202, 300),
		"Completed ride creates durable bonus outbox"
	)
	check(Rules.valid(source.TransportSocial), "Valid new optional schema")
	local item = table.clone(source.TransportSocial.Outbox)
	local target = Schema.new()
	check(Rules.credit(target, 990201, item), "Driver receives confirmed passenger bonus")
	check(
		target.Balance == 1300 and target.Career.Earned == 300 and target.Career.XP == 1,
		"Piecework money and proportional XP"
	)
	check(
		Rules.credit(target, 990201, item) and target.Balance == 1300,
		"Receiver watermark prevents duplicate credit"
	)
	check(
		not Rules.tip(source, "ride-test-0001", 100, 20000),
		"Cannot reorder tip before bonus acknowledgement"
	)
	source.TransportSocial.Outbox = nil
	check(Rules.tip(source, "ride-test-0001", 100, 20000), "Allowed voluntary tip")
	check(source.Balance == 900 and source.TransportSocial.Spent == 100, "Tip debited once")
	local tip = table.clone(source.TransportSocial.Outbox)
	check(
		Rules.tip(source, "ride-test-0001", 200, 20000) and source.Balance == 900,
		"Double click cannot change amount or debit again"
	)
	check(Rules.credit(target, 990201, tip), "Tip credited")
	check(
		target.Balance == 1400 and target.Career.Earned == 300 and target.Career.XP == 1,
		"Tip transfers money without farming XP"
	)
	check(
		Rules.credit(target, 990201, item) and target.Balance == 1400,
		"Old bonus cannot replay after newer tip"
	)
	source.TransportSocial.Outbox = nil
	check(Rules.finish(source, "ride-test-0002", 990202, 0), "Next completed ride")
	check(not Rules.tip(source, "ride-test-0002", 50, 20000), "One driver pair per day")
	for _, amount in { 0, 49, 51, 150, 201, 0 / 0, math.huge } do
		check(not Rules.tip(source, "ride-test-0002", amount, 20001), "Reject invalid tip")
	end
	check(Rules.tip(source, "ride-test-0002", 200, 20001), "Day reset permits tip again")
	source.TransportSocial.Outbox = nil
	for i = 1, 2 do
		check(
			Rules.finish(source, "ride-limit-000" .. i, 990202 + i, 0),
			"Other genuine completed ride"
		)
		check(Rules.tip(source, "ride-limit-000" .. i, 200, 20001), "Daily allowance")
		source.TransportSocial.Outbox = nil
	end
	check(Rules.finish(source, "ride-limit-0003", 990205, 0), "Receipt recorded at cap")
	check(not Rules.tip(source, "ride-limit-0003", 50, 20001), "600 daily cap")
	check(not Rules.tip(source, "forged-trip", 50, 20002), "Cannot tip arbitrary driver or trip")
	check(
		Schema.valid(source) and Schema.valid(target),
		"All balances and migration fields validate"
	)
	for _, bad in { { Next = -1 }, { Spent = 601 }, { Day = 0 / 0 }, { Received = { fake = 1 } } } do
		local candidate = Schema.copy(target)
		for k, v in bad do
			candidate.TransportSocial[k] = v
		end
		check(not Schema.valid(candidate), "Corruption cannot overwrite a profile")
	end
	local adapter = require(server.data.MemoryAdapter).new()
	local profiles = require(server.data.ProfileStore).new(adapter)
	check(profiles:open(990301), "Open fixture sender")
	check(profiles:open(990302), "Open fixture driver")
	check(
		profiles:apply(990301, "fixture-ride", function(data)
			return Rules.finish(data, "memory-trip-0001", 990302, 300)
		end),
		"Persist bonus obligation"
	)
	local frozen = table.clone(profiles:get(990301).TransportSocial.Outbox)
	check(
		profiles:apply(990302, "credit", function(data)
			return Rules.credit(data, 990301, frozen)
		end),
		"Credit durable obligation"
	)
	for i = 1, 140 do
		check(
			profiles:apply(990302, "evict-" .. i, function()
				return true, "Noop"
			end),
			"Evict short journal"
		)
	end
	check(
		profiles:apply(990302, "replay-after-eviction", function(data)
			return Rules.credit(data, 990301, frozen)
		end),
		"Replay resolves from permanent watermark"
	)
	check(
		profiles:get(990302).Balance == 1300,
		"No mint after journal eviction or lost acknowledgement"
	)
	profiles:close(990301)
	profiles:close(990302)
	check(profiles:open(990301) and profiles:open(990302), "Rejoin both fixtures")
	check(
		profiles:get(990301).TransportSocial.Outbox.Serial == frozen.Serial,
		"Pending outbox survives disconnect"
	)
	check(
		profiles:apply(990302, "replay-after-rejoin", function(data)
			return Rules.credit(data, 990301, frozen)
		end),
		"Rejoin replay"
	)
	check(profiles:get(990302).Balance == 1300, "Rejoin preserves idempotence")
	profiles:close(990301)
	profiles:close(990302)
	local Transit = require(server.game.TransitPassengerService)
	check(profiles:open(990311) and profiles:open(990312), "Open atomic fare fixtures")
	check(
		profiles:apply(990311, "board-atomic", function(data)
			data.Balance -= 40
			data.TransitReceipts =
				{ ["atomic-bus-0001"] = { Amount = 40, Kind = "Bus", State = "Boarded" } }
			return true, "Boarded"
		end),
		"Persist a held real-driver fare"
	)
	check(
		profiles:apply(990311, "close-atomic", function(data)
			return Transit.closeFare(data, "atomic-bus-0001", "Bus", "Complete", true, 990312)
		end),
		"Fare closure and bonus are one mutation"
	)
	local paidRide = profiles:get(990311)
	check(
		paidRide.TransitReceipts["atomic-bus-0001"] == nil
			and paidRide.TransportSocial.Outbox.Amount == 300,
		"No crash window between consumed fare and durable bonus"
	)
	check(
		paidRide.Balance == 960 and paidRide.TransportSocial.Outbox.Driver == 990312,
		"Correct payer and receiver"
	)
	local serial = paidRide.TransportSocial.Outbox.Serial
	check(
		profiles:apply(990311, "replay-close-atomic", function(data)
			return Transit.closeFare(data, "atomic-bus-0001", "Bus", "Complete", true, 990312)
		end),
		"Replaying a closed fare is harmless"
	)
	check(
		profiles:get(990311).TransportSocial.Outbox.Serial == serial,
		"Replay cannot create another bonus"
	)
	check(
		profiles:apply(990311, "board-atomic-two", function(data)
			data.Balance -= 40
			data.TransitReceipts["atomic-bus-0002"] =
				{ Amount = 40, Kind = "Bus", State = "Boarded" }
			return true, "Boarded"
		end),
		"Prepare pending settlement boundary"
	)
	check(not profiles:apply(990311, "close-pending-atomic", function(data)
		return Transit.closeFare(data, "atomic-bus-0002", "Bus", "Complete", true, 990312)
	end), "Another pending transfer cannot silently consume the fare")
	check(
		profiles:get(990311).TransitReceipts["atomic-bus-0002"] ~= nil
			and profiles:get(990311).Balance == 920,
		"Rejected close preserves held fare and previous obligation"
	)
	check(
		profiles:apply(990311, "taxi-after-pending", function(data)
			return Rules.finish(data, "taxi-next-0001", 990313, 0)
		end),
		"Optional taxi thanks do not block already settled driver wages"
	)
	check(
		profiles:get(990311).TransportSocial.Ride.Driver == 990313
			and profiles:get(990311).TransportSocial.Outbox.Driver == 990312
			and profiles:get(990311).TransportSocial.Outbox.Serial == serial,
		"Latest ride and immutable previous outbox remain independent"
	)
	check(
		not Rules.tip(profiles:get(990311), "taxi-next-0001", 50, 20001),
		"Pending previous credit still blocks another tip"
	)
	local tipAtEarnedCap = Schema.new()
	tipAtEarnedCap.Career.Earned = 1e9
	check(
		Rules.credit(tipAtEarnedCap, 990314, { Serial = 1, Amount = 50, Tip = true }),
		"Tips need no career earnings headroom"
	)
	check(
		tipAtEarnedCap.Balance == 1050
			and tipAtEarnedCap.Career.Earned == 1e9
			and tipAtEarnedCap.Career.XP == 0,
		"Tip never increments capped earned money or XP"
	)
	profiles:close(990311)
	profiles:close(990312)
	return { passed = passed, failed = 0, journalWrites = 140 }
end
