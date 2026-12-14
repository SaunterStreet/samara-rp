--!strict
-- Isolated tests: MemoryAdapter only. Does not open the experience's DataStore.
return function(serverRoot: any): any
	local Server = serverRoot or game.ServerScriptService.Server
	local Schema = require(Server.data.ProfileSchema)
	local Story = require(Server.game.QuestLine)
	local Civic = require(Server.game.CivicProgression)
	local Memory = require(Server.data.MemoryAdapter)
	local Store = require(Server.data.ProfileStore)
	local Graph = require(game.ReplicatedStorage.Shared.world.NavigationGraph)
	local checks = 0
	local function check(ok: boolean, message: string)
		assert(ok, message)
		checks += 1
	end
	local old = Schema.new()
	old.Quests.Story = nil
	old.Quests.FlowVersion = 2
	old.Balance = 23567
	old.Career.XP = 940
	old.Owned.volna = true
	old.Quests.Skipped.Phone = true
	old.Civic.Passport = true
	old.Civic.Bank = true
	old.Career.Earned = 200
	Civic.migrate(old)
	check(Schema.valid(old), "Migrated profile validates")
	check(old.Quests.Story.Skipped.Phone == true, "Historical optional skip is preserved")
	check(
		old.Balance == 23567 and old.Career.XP == 940 and old.Owned.volna,
		"Migration preserves money, XP and car"
	)
	check(
		old.Quests.Story.Done.Arrival
			and old.Quests.Story.Done.Passport
			and old.Quests.Story.Done.Bank
			and old.Quests.Story.Done.FirstJob
			and old.Quests.Story.Done.Bought,
		"Historical facts count"
	)
	check(#Story.snapshot(old, { locations = {} }).QuestRewards == 0, "No retroactive award popup")
	local adapter = Memory.new()
	local store = Store.new(adapter)
	check(store:open(90201), "Memory session opens")
	local balance = store:get(90201).Balance
	check(not Story.grant(store:get(90201), "Passport"), "Unproven reward rejected")
	check(
		store:apply(90201, nil, function(data)
			return Story.skip(data, "Arrival")
		end),
		"Skip supported"
	)
	check(
		store:get(90201).Balance == balance and not store:get(90201).Quests.Story.Done.Arrival,
		"Skip gives no reward or completion"
	)
	check(
		store:apply(90201, nil, function(data)
			return Story.resume(data, "Arrival")
		end),
		"Resume supported"
	)
	check(
		store:apply(90201, "fixture:passport", function(data)
			data.Civic.Passport = true
			return true, "OK"
		end),
		"Trusted civic completion"
	)
	adapter.failAfter = 1
	check(
		store:apply(90201, "story-reward:v1:Passport", function(data)
			return Story.grant(data, "Passport")
		end),
		"Commit followed by lost response recovers"
	)
	local paid = store:get(90201)
	check(paid.Balance == balance + 150 and paid.Career.XP == 120, "One payment and XP after retry")
	check(
		store:apply(90201, "story-reward:v1:Passport", function(data)
			return Story.grant(data, "Passport")
		end),
		"Duplicate operation replay"
	)
	check(store:get(90201).Balance == paid.Balance, "Replay doesn't pay")
	check(
		store:apply(90201, nil, function(data)
			data.Operations = {}
			data.Order = {}
			return true, "Evicted"
		end),
		"Evict bounded operation journal"
	)
	check(not store:apply(90201, "story-reward:v1:Passport", function(data)
		return Story.grant(data, "Passport")
	end), "Permanent receipt prevents paying after journal eviction")
	check(store:get(90201).Balance == paid.Balance, "Balance remains unchanged")
	check(
		#Story.snapshot(store:get(90201), { locations = {} }).QuestRewards == 1,
		"Pending reward survives snapshots"
	)
	check(
		store:apply(90201, "story-seen:v1:Passport", function(data)
			return Story.acknowledge(data, "Passport")
		end),
		"Acknowledge presentation"
	)
	check(
		#Story.snapshot(store:get(90201), { locations = {} }).QuestRewards == 0,
		"Acknowledged reward stays hidden"
	)
	store:close(90201)
	local again = Store.new(adapter)
	check(again:open(90201), "Reconnect to saved memory record")
	check(
		again:get(90201).Balance == paid.Balance
			and #Story.snapshot(again:get(90201), { locations = {} }).QuestRewards == 0,
		"Reconnect preserves receipt without award"
	)
	again:close(90201)
	local roads = {
		{ Points = { { 0, 0 }, { 100, 0 } }, Width = 20 },
		{
			Points = { { 50, -50 }, { 50, 50 } },
			Width = 32,
		},
	}
	local graph = Graph.new(roads, false)
	local path = graph.route(Vector2.new(10, 0), Vector2.new(50, 40))
	check(path ~= nil and #path.Centerline >= 3, "A* connects geometric intersection")
	check(math.abs(path.Points[1].Y - 5) < 0.01, "Right lane is Width/4 for 20-stud road")
	check(
		math.abs(path.Points[#path.Points].X - 42) < 0.01,
		"Right lane follows 32-stud road width"
	)
	local backwards = graph.route(Vector2.new(90, 0), Vector2.new(60, 0))
	check(
		backwards ~= nil and math.abs(backwards.Points[1].Y + 5) < 0.01,
		"Reverse travel uses opposite lane"
	)
	local distance, turn = Graph.guidance(path)
	check(turn == "направо" and math.abs(distance - 40) < 0.01, "Turn sign and distance")
	local disconnected = Graph.new({
		{ Points = { { 0, 0 }, { 30, 0 } }, Width = 20 },
		{ Points = { { 100, 0 }, { 130, 0 } }, Width = 20 },
	}, false)
	check(
		disconnected.route(Vector2.new(10, 0), Vector2.new(120, 0)) == nil,
		"No shortcut across disconnected roads"
	)
	local walking = Graph.new(roads, true)
	check(
		walking.route(Vector2.zero, Vector2.new(80, 0)) == nil,
		"No pedestrian graph means direct-arrow fallback"
	)
	return { Passed = checks, Storage = "MemoryAdapter only" }
end
