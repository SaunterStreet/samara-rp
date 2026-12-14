--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Persisted server operation count is the only proof of delivery; no client counters.
local Goal = { Required = 10, Id = "CourierMoped" }
function Goal.count(data: any): number
	return data.Career.Operations.Courier or 0
end
function Goal.migrate(data: any)
	data.Quests.CourierGoal = data.Quests.CourierGoal
		or { Version = 1, Gifted = false, Seen = false }
end
function Goal.valid(value: any): boolean
	return value == nil
		or (
			type(value) == "table"
			and value.Version == 1
			and type(value.Gifted) == "boolean"
			and type(value.Seen) == "boolean"
			and (not value.Seen or value.Gifted)
		)
end
function Goal.shift(session: any): boolean
	return session ~= nil
		and (
			session.job == true
			or session.factoryJob == true
			or session.occupation ~= nil
			or session.transportJob ~= nil
			or session.taxiShift == true
		)
end
function Goal.holdsStory(data: any, session: any): boolean
	return Goal.shift(session) and not (session.job and Goal.count(data) >= Goal.Required)
end
function Goal.pending(data: any): boolean
	return Goal.count(data) >= Goal.Required
		and not (data.Quests.CourierGoal and data.Quests.CourierGoal.Gifted)
end
function Goal.grant(data: any): (boolean, string)
	Goal.migrate(data)
	if data.Quests.CourierGoal.Gifted then
		return false, "AlreadyRewarded"
	end
	if Goal.count(data) < Goal.Required then
		return false, "QuestNotCompleted"
	end
	data.Owned.moped = true
	data.Garage.Cars.moped = data.Garage.Cars.moped or { Color = 1, Fuel = 0, Burned = 0 }
	data.Quests.CourierGoal.Gifted = true
	return true, "MopedRewarded"
end
function Goal.acknowledge(data: any): (boolean, string)
	local goal = data.Quests.CourierGoal
	if not goal or not goal.Gifted then
		return false, "InvalidReward"
	end
	goal.Seen = true
	return true, "RewardSeen"
end
function Goal.present(data: any, session: any, snapshot: any, city: any)
	local goal = data.Quests.CourierGoal
	if goal and goal.Gifted and not goal.Seen then
		table.insert(snapshot.QuestRewards, {
			Id = Goal.Id,
			Title = L10n.source("Text.d3a125801520"),
			Money = 0,
			LevelBefore = 1,
			LevelAfter = 1,
			RewardText = L10n.source("Text.e5f5abcb87f8"),
		})
	end
	if not Goal.shift(session) then
		return
	end
	-- Even after the courier gift, school waits until the player ends their shift.
	if not Goal.holdsStory(data, session) and snapshot.Quest.Id == "Phone" then
		return
	end
	local task = snapshot.Order
		or snapshot.FactoryTask
		or snapshot.OccupationTask
		or (snapshot.TransportWork and snapshot.TransportWork.Task)
		or (snapshot.Taxi and snapshot.Taxi.Trip)
	local count = Goal.count(data)
	local title = if session.job
		then (if count < Goal.Required
			then string.format(L10n.source("Text.6631af8e3944"), count)
			else L10n.source("Text.4aa3248d9dc5"))
		else L10n.source("Text.40ccbacd6c63")
	local target = if task
		then task.Target
		else (if session.factoryJob
			then city.locations.Factory
			elseif session.occupation then snapshot.OccupationTargets[session.occupation.kind]
			elseif session.transportJob == "taxi" then snapshot.TaxiHub
			elseif session.transportJob then snapshot.TransportTargets[session.transportJob]
			else city.locations.CourierLoading or city.locations.Depot)
	if snapshot.CourierReturn then
		target = snapshot.CourierReturn.Target
	end
	local original = snapshot.Quest
	snapshot.CourierProgress = if session.job then count else nil
	snapshot.Quest = {
		Id = "Shift",
		Title = title,
		Text = if session.job
			then L10n.source("Text.5218ba284c36")
			else L10n.source("Text.da442635a48b"),
		Icon = "Briefcase",
		Target = target,
		Optional = false,
		Shift = true,
		PrimaryComplete = false,
		CompletedCount = original.CompletedCount,
		Chapters = original.Chapters,
		CanLater = false,
	}
end
return Goal
