--!strict
-- Isolated MemoryAdapter; never opens TEST/production DataStore.
return function(root: any): any
	local Schema = require(root.data.ProfileSchema)
	local Goal = require(root.game.CourierQuest)
	local Story = require(root.game.QuestLine)
	local Store = require(root.data.ProfileStore)
	local Memory = require(root.data.MemoryAdapter)
	local n = 0
	local function check(value: any, text: string)
		assert(value, text)
		n += 1
	end
	local p = Schema.new()
	p.Quests.CourierGoal = nil
	p.Balance, p.Career.XP, p.Career.Operations.Courier = 23456, 543, 9
	p.Owned.volna = true
	local migrated = Schema.migrate(p)
	check(
		migrated
			and migrated.Balance == 23456
			and migrated.Career.XP == 543
			and migrated.Owned.volna,
		"Migration preserves progress"
	)
	check(migrated.Career.Operations.Courier == 9, "Existing deliveries count")
	check(Schema.valid(Schema.migrate(migrated)), "Repeated migration validates")
	check(not Goal.grant(migrated), "Nine deliveries give no gift")
	local adapter = Memory.new()
	local store = Store.new(adapter)
	check(store:open(982310), "Isolated profile opens")
	check(
		store:apply(982310, "fixture", function(data)
			data.Career.Operations.Courier = 10
			return true, "OK"
		end),
		"Server operation fixture"
	)
	adapter.failAfter = 1
	check(store:apply(982310, "courier-moped:v1", Goal.grant), "Lost response recovers")
	check(store:apply(982310, "courier-moped:v1", Goal.grant), "Duplicate operation replays")
	local gift = store:get(982310)
	check(
		gift.Owned.moped and gift.Garage.Cars.moped and Schema.valid(gift),
		"Usable owned moped validates"
	)
	check(gift.Balance == Schema.new().Balance, "Gift cannot debit balance")
	gift.Operations, gift.Order = {}, {}
	check(not Goal.grant(gift), "Permanent receipt prevents duplicate after journal eviction")
	gift.Quests.Story.Done.Arrival, gift.Quests.Story.Done.Passport = true, true
	gift.Quests.Story.Done.Bank, gift.Quests.Story.Done.FirstJob = true, true
	gift.Quests.Story.Done.Phone, gift.Quests.Story.Done.LicenseB = true, true
	check(Story.pending(gift) == nil, "Moped is not proof of car purchase")
	local s = { Quest = { Id = "Phone", Chapters = {} }, QuestRewards = {} }
	Goal.present(migrated, { job = true }, s, { locations = { Depot = Vector3.zero } })
	check(s.Quest.Id == "Shift" and not s.Quest.CanLater, "Phone waits during shift below ten")
	check(Goal.holdsStory(migrated, { job = true }), "Reward gate agrees with presentation")
	check(not Goal.holdsStory(gift, { job = true }), "Ten deliveries allow next phone quest")
	s.Quest = { Id = "LicenseB", Chapters = {} }
	Goal.present(gift, { job = true }, s, { locations = { Depot = Vector3.zero } })
	check(s.Quest.Id == "Shift", "School always waits until shift ends")
	check(not Goal.shift({ job = false }), "Ending shift restores story")
	check(not Goal.shift({ taxiRequestId = "passenger" }), "Taxi passenger is not on a work shift")
	s.Quest = { Id = "Phone", Chapters = {} }
	Goal.present(gift, { job = true }, s, { locations = { Depot = Vector3.zero } })
	check(s.Quest.Id == "Phone", "Only phone may follow ten deliveries during shift")
	s.Quest = { Id = "FreePlay", Chapters = {} }
	Goal.present(gift, { job = true }, s, { locations = { Depot = Vector3.zero } })
	check(s.Quest.Id == "Shift", "Completed story never hides the active shift")
	s.Quest = { Id = "Phone", Chapters = {} }
	s.OccupationTargets = { Mechanic = Vector3.one }
	Goal.present(
		gift,
		{ occupation = { kind = "Mechanic" } },
		s,
		{ locations = { Depot = Vector3.zero } }
	)
	check(
		s.Quest.Id == "Shift" and s.Quest.Target == Vector3.one,
		"Idle occupation points at its own hub"
	)
	s.Quest = { Id = "Phone", Chapters = {} }
	Goal.present(gift, { factoryJob = true }, s, { locations = { Factory = Vector3.one } })
	check(s.Quest.Target == Vector3.one, "Idle factory shift stays at factory")
	check(Goal.acknowledge(gift) and gift.Quests.CourierGoal.Seen, "Gift acknowledgement persists")
	local corrupt = Schema.copy(p)
	corrupt.Quests.CourierGoal = { Version = 1, Gifted = "yes", Seen = false }
	check(Schema.migrate(corrupt) == nil, "Corrupt field is not overwritten")
	store:close(982310)
	return { Checks = n }
end
