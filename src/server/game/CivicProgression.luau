--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Existing civic transactions remain unchanged; story presentation is FlowVersion 3.
local Rules = require(script.Parent.CareerRules)
local Story = require(script.Parent.QuestLine)
local Civic = {}
local Daily = require(script.Parent.DailyQuestRules)
local allowed = {}
for _, id in
	{
		"Delivered",
		"Passport",
		"Bank",
		"Phone",
		"FactoryPaid",
		"Level2",
		"ConstructionPaid",
		"Bought",
		"LicenseB",
		"CarCourierPaid",
		"SanitationPaid",
		"TaxiRide",
		"TaxiPaid",
		"TransitRide",
		"BusPaid",
		"MinibusPaid",
		"PostalPaid",
		"MechanicPaid",
		"TramRide",
		"TrolleyRide",
		"TramPaid",
		"TrolleyPaid",
		"ExploreStation",
		"ExploreSoyuz",
		"ExploreOpera",
		"CityExplorer",
		"Arrival",
		"Refueled",
		"Fuel",
	}
do
	allowed[id] = true
end
function Civic.migrate(data: any): boolean
	assert(
		(data.Version >= 3 and data.Version <= 5) and type(data.Quests) == "table",
		"Quest migration requires v3/v4"
	)
	return Story.migrate(data)
end
function Civic.reconcile(data: any)
	local done = data.Quests.Completed
	local count = 0
	for _ in done do
		count += 1
	end
	if
		not done.CityExplorer
		and count < 128
		and done.ExploreStation
		and done.ExploreSoyuz
		and done.ExploreOpera
	then
		done.CityExplorer = true
	end
	Civic.migrate(data)
end
function Civic.event(data: any, event: string): boolean
	if not allowed[event] then
		return false
	end
	local count = 0
	for _ in data.Quests.Completed do
		count += 1
	end
	if not data.Quests.Completed[event] and count >= 128 then
		return false
	end
	data.Quests.Completed[event] = true
	Daily.event(data, event, Daily.day(os.time()))
	Civic.reconcile(data)
	return true
end
function Civic.snapshot(data: any, city: any, userId: number): any
	Civic.reconcile(data)
	local level = Rules.level(data.Career.XP)
	local low = Rules.threshold(level)
	local progress = if level >= Rules.MaximumLevel
		then 1
		else (data.Career.XP - low) / (Rules.threshold(level + 1) - low)
	local result = Story.snapshot(data, city)
	result.Civic = {
		Passport = data.Civic.Passport,
		Bank = data.Civic.Bank,
		Phone = data.Civic.Phone,
		Number = if data.Civic.Passport
			then L10n.source("Text.3fd977a1a52b") .. tostring(math.abs(userId))
			else nil,
	}
	result.Career = {
		Earned = data.Career.Earned,
		Level = level,
		Progress = math.clamp(progress, 0, 1),
		Pay = {},
		Ranks = {},
		Rate = Rules.rate(level, "Courier", data.Career.Operations),
	}
	for kind in require(script.Parent.EconomyConfig).Operations do
		local rank = Rules.rank(data.Career.Operations, kind)
		result.Career.Ranks[kind] = { Key = rank.Key, Bonus = rank.Bonus }
		result.Career.Pay[kind] = Rules.payText(data.Career.XP, kind, data.Career.Operations)
	end
	for _, reward in Rules.levelRewards(data) do
		table.insert(result.QuestRewards, reward)
	end
	result.Passport, result.Bank, result.PhoneShop =
		city.locations.Passport, city.locations.Bank, city.locations.PhoneShop
	return result
end
function Civic.handle(
	player: Player,
	action: string,
	city: any,
	profiles: any,
	near: any,
	_payload: any?
): string?
	local definition = {
		IssuePassport = { field = "Passport", location = "Passport", price = 0 },
		OpenBankAccount = { field = "Bank", location = "Bank", price = 0 },
		BuyPhone = {
			field = "Phone",
			location = "PhoneShop",
			price = require(script.Parent.EconomyConfig).Phones.Onsong,
		},
	}
	local choice = definition[action]
	if not choice then
		return nil
	end
	if not near(player, city.locations[choice.location], 14) then
		return "TooFar"
	end
	local ok, reason = profiles:apply(player.UserId, "civic:" .. choice.field, function(data)
		if data.Civic[choice.field] then
			return false, L10n.source("Text.2e7c6e6b541e")
		end
		if choice.field ~= "Passport" and not data.Civic.Passport then
			return false, L10n.source("Text.b63ab9f6d91b")
		end
		if choice.field == "Phone" and not data.Civic.Bank then
			return false, L10n.source("Text.1d447ba23083")
		end
		if data.Balance < choice.price then
			return false, L10n.source("Text.d90ab9954e4a")
		end
		data.Balance -= choice.price
		data.Civic[choice.field] = true
		Civic.event(data, choice.field)
		return true,
			if choice.field == "Passport"
				then L10n.source("Text.b578db6c47ba")
				elseif choice.field == "Bank" then L10n.source("Text.c79887713165")
				else L10n.source("Text.bbdc8e2ef06f")
	end)
	return if ok and reason == "Replayed" then L10n.source("Text.2e7c6e6b541e") else reason
end
return Civic
