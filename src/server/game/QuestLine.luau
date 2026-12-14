--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Pure story rules. Completion facts come from server services, never a client claim.
local Career = require(script.Parent.CareerRules)
local Story = {}
local steps = {
	{
		Id = "Arrival",
		Title = L10n.source("Text.4c7a98edafd4"),
		Text = L10n.source("Text.3aa3ddf32a1d"),
		Location = "Arrival",
		Money = 0,
		XP = 40,
		Icon = "Pin",
	},
	{
		Id = "Passport",
		Title = L10n.source("Text.e2ef4e97fb55"),
		Text = L10n.source("Text.614ee43bae1d"),
		Inside = L10n.source("PX.QuestInsidePassport"),
		Location = "Passport",
		Money = 150,
		XP = 120,
		Icon = "Book",
	},
	{
		Id = "Bank",
		Title = L10n.source("Text.af2b22301b83"),
		Text = L10n.source("Text.52daef40f5a4"),
		Inside = L10n.source("PX.QuestInsideBank"),
		Location = "Bank",
		Money = 150,
		XP = 120,
		Icon = "Bank",
	},
	{
		Id = "FirstJob",
		Title = L10n.source("Text.c9b97eb90012"),
		Text = L10n.source("Text.853cf6b3373c"),
		Inside = L10n.source("PX.QuestInsideJob"),
		Location = "Depot",
		Money = 250,
		XP = 180,
		Icon = "Briefcase",
	},
	{
		Id = "Phone",
		Title = L10n.source("Text.72c19d35679f"),
		Text = L10n.source("Text.fcacb2eee98a"),
		Inside = L10n.source("PX.QuestInsidePhone"),
		Location = "PhoneShop",
		Money = 100,
		XP = 80,
		Icon = "Phone",
	},
	{
		Id = "LicenseB",
		Title = L10n.source("Text.6b4af9944694"),
		Text = L10n.source("Text.f962dd795607"),
		Inside = L10n.source("PX.QuestInsideSchool"),
		Location = "School",
		Money = 250,
		XP = 120,
		Icon = "Car",
	},
	{
		Id = "Bought",
		Title = L10n.source("Text.3345c5b011e0"),
		Text = L10n.source("Text.e3eccc542654"),
		Inside = L10n.source("PX.QuestInsideDealer"),
		Location = "Dealer",
		Money = 300,
		XP = 160,
		Icon = "Car",
	},
	{
		Id = "Fuel",
		Title = L10n.source("Text.21690e0714cf"),
		Text = L10n.source("Text.72e5bed837ca"),
		Location = "Fuel",
		Money = 150,
		XP = 80,
		Icon = "Fuel",
	},
}
local byId: { [string]: any } = {}
for _, row in steps do
	byId[row.Id] = row
end
local function proof(data: any, id: string, arrival: boolean?): boolean
	local facts = data.Quests.Completed
	if id == "Arrival" then
		return arrival == true or facts.Arrival == true
	end
	if id == "FirstJob" then
		return facts.Delivered == true or facts.FactoryPaid == true
	end
	if id == "Passport" or id == "Bank" or id == "Phone" then
		return data.Civic[id] == true or facts[id] == true
	end
	if id == "LicenseB" then
		return data.LicenseB == true or facts.LicenseB == true
	end
	if id == "Bought" then
		for vehicleId in data.Owned do
			if vehicleId ~= "moped" then
				return true
			end
		end
		return facts.Bought == true
	end
	if id == "Fuel" then
		return facts.Refueled == true or facts.Fuel == true
	end
	return false
end
function Story.initialize(data: any)
	if data.Quests.Story then
		return
	end
	-- Existing facts migrate without retroactive payouts; never reset money/XP/property.
	local q = data.Quests
	q.Story = { Version = 1, Done = {}, Skipped = {}, Rewards = {} }
	local prior = data.TutorialDone
		or next(q.Completed) ~= nil
		or data.Civic.Passport
		or data.Civic.Bank
		or data.Civic.Phone
		or next(data.Owned) ~= nil
		or data.Career.Earned > 0
	for _, row in steps do
		if
			proof(data, row.Id, if row.Id == "Arrival" then prior else false)
			or row.Id == "FirstJob" and data.Career.Earned > 0
		then
			q.Story.Done[row.Id] = true
			q.Story.Rewards[row.Id] = {
				Money = 0,
				XP = 0,
				Before = Career.level(data.Career.XP),
				After = Career.level(data.Career.XP),
				Seen = true,
				Migrated = true,
			}
		end
		if not q.Story.Done[row.Id] and q.Skipped and q.Skipped[row.Id] == true then
			q.Story.Skipped[row.Id] = true
		end
	end
end
function Story.migrate(data: any): boolean
	local changed = data.Quests.Story == nil or data.Quests.FlowVersion ~= 3
	Story.initialize(data)
	data.Quests.FlowVersion = 3
	data.Quests.Skipped = data.Quests.Skipped or {}
	return changed
end
function Story.current(data: any): any
	for _, row in steps do
		if not data.Quests.Story.Done[row.Id] and not data.Quests.Story.Skipped[row.Id] then
			return row
		end
	end
	return nil
end
function Story.pending(data: any, arrival: boolean?): string?
	for _, row in steps do
		if not data.Quests.Story.Done[row.Id] and proof(data, row.Id, arrival) then
			return row.Id
		end
	end
	return nil
end
function Story.grant(data: any, id: string, arrival: boolean?): (boolean, string)
	local row = byId[id]
	local story = data.Quests.Story
	if not row or not story then
		return false, "InvalidQuest"
	end
	if story.Done[id] or story.Rewards[id] then
		return false, "AlreadyRewarded"
	end
	if not proof(data, id, arrival) then
		return false, "QuestNotCompleted"
	end
	if
		data.Balance + row.Money > Career.MaximumCounter
		or data.Career.XP + row.XP > Career.MaximumCounter
	then
		return false, "RewardLimit"
	end
	local before = Career.level(data.Career.XP)
	data.Balance += row.Money
	Career.addXP(data, row.XP)
	story.Done[id] = true
	story.Rewards[id] = {
		Money = row.Money,
		XP = row.XP,
		Before = before,
		After = Career.level(data.Career.XP),
		Seen = false,
		Migrated = false,
	}
	if id == "Arrival" then
		data.Quests.Completed.Arrival = true
	end
	return true, "QuestRewarded"
end
function Story.skip(data: any, id: string): (boolean, string)
	local row = Story.current(data)
	if not row or row.Id ~= id then
		return false, "WrongOrder"
	end
	data.Quests.Story.Skipped[id] = true
	return true, L10n.source("Text.2767996fb6fa")
end
function Story.resume(data: any, id: string): (boolean, string)
	if not byId[id] or data.Quests.Story.Done[id] then
		return false, "InvalidQuest"
	end
	data.Quests.Story.Skipped[id] = nil
	return true, L10n.source("Text.7a17331d9c00")
end
function Story.acknowledge(data: any, id: string): (boolean, string)
	local receipt = data.Quests.Story.Rewards[id]
	if not receipt then
		return false, "InvalidReward"
	end
	receipt.Seen = true
	if receipt.After > receipt.Before then
		data.Career.LevelSeen = math.max(data.Career.LevelSeen, receipt.After)
	end
	return true, "RewardSeen"
end
function Story.snapshot(data: any, city: any): any
	local row = Story.current(data)
	local chapters, rewards = {}, {}
	local count = 0
	for i, entry in steps do
		local done = data.Quests.Story.Done[entry.Id] == true
		if done then
			count += 1
		end
		table.insert(chapters, {
			Id = entry.Id,
			Index = i,
			Title = entry.Title,
			Done = done,
			Skipped = data.Quests.Story.Skipped[entry.Id] == true,
			Optional = true,
			Unlocked = true,
		})
		local r = data.Quests.Story.Rewards[entry.Id]
		if r and not r.Seen then
			table.insert(rewards, {
				Id = entry.Id,
				Title = entry.Title,
				Money = r.Money,
				LevelBefore = r.Before,
				LevelAfter = r.After,
			})
		end
	end
	local target = row and city.locations[row.Location]
	if row and row.Id == "Arrival" then
		target = city.arrival or city.locations.Passport
	end
	return {
		Quest = {
			Id = if row then row.Id else "FreePlay",
			Title = if row then row.Title else L10n.source("Text.b3133f084796"),
			Text = if row
				then (if target then row.Text else L10n.source("Text.3f994c454b5e"))
				else L10n.source("Text.1f53c3116e35"),
			InsideText = if row and target then row.Inside else nil,
			Target = target,
			Icon = if row then row.Icon else "Pin",
			Step = if row then table.find(steps, row) else #steps + 1,
			Total = #steps,
			CanLater = row ~= nil,
			Optional = true,
			Available = target ~= nil,
			FlowVersion = 3,
			CompletedCount = count,
			PrimaryComplete = count == #steps,
			Chapters = chapters,
		},
		QuestRewards = rewards,
	}
end
function Story.definition(id: string): any
	return byId[id]
end
return Story
