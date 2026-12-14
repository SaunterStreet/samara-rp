--!strict

local Config = require(script.Parent.Parent.game.GameConfig)
local CareerRules = require(script.Parent.Parent.game.CareerRules)
local RoadOrder = require(script.Parent.Parent.game.RoadOrderRules)
local TimedRide = require(script.Parent.Parent.game.TimedRideRules)
local Mix = require(game:GetService("ReplicatedStorage").Shared.audio.MixSettings)
local Locale = require(game:GetService("ReplicatedStorage").Shared.localization.LocaleRules)
local Household = require(script.Parent.Parent.game.HouseholdRules)
local Today = require(script.Parent.Parent.game.TodayRules)
local FactionRules = require(script.Parent.Parent.game.FactionRules)
local PhotoRules = require(script.Parent.Parent.game.PhotoRules)
local SeasonGiftRules = require(script.Parent.Parent.game.SeasonGiftRules)
local NightTramRules = require(script.Parent.Parent.game.NightTramRules)
local BusinessRules = require(script.Parent.Parent.game.BusinessRules)
local Schema = {}
local CivicSchema = require(script.Parent.CivicSchema)
local GarageSchema = require(script.Parent.GarageSchema)
local CourierQuest = require(script.Parent.Parent.game.CourierQuest)
local DailyQuests = require(script.Parent.Parent.game.DailyQuestRules)
local TransportSocial = require(script.Parent.Parent.game.TransportSocialRules)

local function integer(value: any, minimum: number, maximum: number): boolean
	return type(value) == "number"
		and value == value
		and value >= minimum
		and value <= maximum
		and value % 1 == 0
end

local function careerDefaults(): any
	return {
		XP = 0,
		PayRemainder = 0,
		WorkSeconds = 0,
		Earned = 0,
		Operations = {},
		ActiveMinutes = 0,
		LevelSeen = 1,
	}
end

local function validTransfers(transfers: any): boolean
	-- Absent only on already-saved v3 profiles; migrate backfills an empty map.
	if transfers == nil then
		return true
	end
	if type(transfers) ~= "table" then
		return false
	end
	local count = 0
	for id, marker in transfers do
		count += 1
		if
			count > 32
			or type(id) ~= "string"
			or #id < 8
			or #id > 40
			or not string.match(id, "^[%w_-]+$")
			or type(marker) ~= "table"
			or not integer(marker.Amount, 0, 1000000)
		then
			return false
		end
		if marker.Role == "Rider" then
			if marker.Stage ~= "Held" and marker.Stage ~= "Refunded" then
				return false
			end
			if
				type(marker.Debited) ~= "boolean" or (marker.Stage == "Held" and not marker.Debited)
			then
				return false
			end
			if marker.Returned ~= nil and not integer(marker.Returned, 0, marker.Amount) then
				return false
			end
			if
				marker.Stage == "Refunded"
				and marker.Returned ~= nil
				and marker.Returned ~= (if marker.Debited then marker.Amount else 0)
			then
				return false
			end
		elseif marker.Role == "Driver" then
			if
				marker.Stage ~= "Credited"
				or not integer(marker.Wage, marker.Amount, 1000000)
				or not integer(marker.Seconds, 1, 900)
			then
				return false
			end
		else
			return false
		end
	end
	return true
end

local function validStory(story: any, maximumLevel: number): boolean
	if story == nil then
		return true
	end
	if type(story) ~= "table" or story.Version ~= 1 then
		return false
	end
	local ids = {
		Arrival = true,
		Passport = true,
		Bank = true,
		FirstJob = true,
		Phone = true,
		LicenseB = true,
		Bought = true,
		Fuel = true,
	}
	for _, name in { "Done", "Skipped", "Rewards" } do
		if type(story[name]) ~= "table" then
			return false
		end
		local count = 0
		for id, value in story[name] do
			count += 1
			if count > 8 or not ids[id] then
				return false
			end
			if name == "Rewards" then
				if
					type(value) ~= "table"
					or not integer(value.Money, 0, 10000)
					or not integer(value.XP, 0, 10000)
					or not integer(value.Before, 1, maximumLevel)
					or not integer(value.After, 1, maximumLevel)
					or type(value.Seen) ~= "boolean"
					or type(value.Migrated) ~= "boolean"
					or story.Done[id] ~= true
				then
					return false
				end
			elseif value ~= true then
				return false
			end
		end
	end
	return true
end

local function validCareer(data: any): boolean
	if
		type(data.Career) ~= "table"
		or type(data.Civic) ~= "table"
		or type(data.Quests) ~= "table"
	then
		return false
	end
	for _, key in { "XP", "WorkSeconds", "Earned" } do
		if not integer(data.Career[key], 0, CareerRules.MaximumCounter) then
			return false
		end
	end
	if data.Version >= 4 then
		if
			type(data.Career.Operations) ~= "table"
			or not integer(data.Career.ActiveMinutes, 0, CareerRules.MaximumCounter)
			or not integer(data.Career.LevelSeen, 1, CareerRules.level(data.Career.XP))
		then
			return false
		end
		local config = require(script.Parent.Parent.game.EconomyConfig)
		for kind, count in data.Career.Operations do
			if not config.Operations[kind] or not integer(count, 0, CareerRules.MaximumCounter) then
				return false
			end
		end
	end
	if not integer(data.Career.PayRemainder, 0, 59) then
		return false
	end
	for _, key in { "Passport", "Bank", "Phone" } do
		if type(data.Civic[key]) ~= "boolean" then
			return false
		end
	end
	if not integer(data.Quests.Step, 1, 128) or type(data.Quests.Completed) ~= "table" then
		return false
	end
	if
		data.Quests.FlowVersion ~= nil
		and data.Quests.FlowVersion ~= 1
		and data.Quests.FlowVersion ~= 2
		and data.Quests.FlowVersion ~= 3
	then
		return false
	end
	if
		not CourierQuest.valid(data.Quests.CourierGoal)
		or not validStory(data.Quests.Story, if data.Version >= 4 then 50 else 20)
		or (data.Quests.FlowVersion == 3 and data.Quests.Story == nil)
	then
		return false
	end
	if data.Quests.Skipped ~= nil then
		if type(data.Quests.Skipped) ~= "table" then
			return false
		end
		local skippedCount = 0
		for key, value in data.Quests.Skipped do
			skippedCount += 1
			if
				skippedCount > 128
				or type(key) ~= "string"
				or #key < 1
				or #key > 64
				or type(value) ~= "boolean"
			then
				return false
			end
		end
	end
	local count = 0
	for key, value in data.Quests.Completed do
		if type(key) ~= "string" or #key < 1 or #key > 64 or value ~= true then
			return false
		end
		count += 1
		if count > 128 then
			return false
		end
	end
	return type(data.SelectedCar) == "string" and #data.SelectedCar > 0 and #data.SelectedCar <= 64
end

local function validTransitReceipts(receipts: any): boolean
	if receipts == nil then
		return true
	end
	if type(receipts) ~= "table" then
		return false
	end
	local count = 0
	local hasArrival = false
	for id, receipt in receipts do
		count += 1
		if
			count > 16
			or type(id) ~= "string"
			or #id < 8
			or #id > 40
			or not string.match(id, "^[%w_-]+$")
			or type(receipt) ~= "table"
			or not integer(
				receipt.Amount,
				if (receipt.Kind == "Taxi" or receipt.Kind == "Bus") and id:match("^welcome%-")
					then 0
					else 1,
				200
			)
		then
			return false
		end
		if
			receipt.Kind ~= "Bus"
			and receipt.Kind ~= "Minibus"
			and receipt.Kind ~= "Tram"
			and receipt.Kind ~= "Trolley"
			and receipt.Kind ~= "Taxi"
		then
			return false
		end
		if receipt.State == "Arriving" then
			if hasArrival or not TimedRide.validDestination(receipt.Target) then
				return false
			end
			hasArrival = true
		elseif receipt.State ~= "Pending" and receipt.State ~= "Boarded" then
			return false
		end
	end
	return true
end

function Schema.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in value do
		result[key] = Schema.copy(child)
	end
	return result
end

function Schema.new(): any
	return {
		Version = 5,
		Household = Household.new(),
		Faction = FactionRules.new(),
		Photos = PhotoRules.new(),
		SeasonalGifts = SeasonGiftRules.new(),
		AudioMix = Mix.new(),
		Language = "auto",
		RoadOrder = RoadOrder.new(),
		Balance = CareerRules.StartingBalance,
		Owned = {},
		Garage = { Version = 1, Cars = {}, FuelCouponUsed = false },
		Operations = {},
		Order = {},
		LicenseB = false,
		TutorialDone = false,
		Career = careerDefaults(),
		Civic = { Passport = false, Bank = false, Phone = false },
		Immersion = CivicSchema.new(),
		Quests = {
			Step = 1,
			Completed = {},
			FlowVersion = 3,
			Skipped = {},
			Story = { Version = 1, Done = {}, Skipped = {}, Rewards = {} },
			CourierGoal = { Version = 1, Gifted = false, Seen = false },
		},
		SelectedCar = "volna",
		Transfers = {},
		TransitReceipts = {},
	}
end

function Schema.valid(data: any): boolean
	if
		type(data) ~= "table"
		or (
			data.Version ~= 1
			and data.Version ~= 2
			and data.Version ~= 3
			and data.Version ~= 4
			and data.Version ~= 5
		)
	then
		return false
	end
	if
		(data.Version == 5 and not Household.valid(data.Household))
		or (data.Faction ~= nil and not FactionRules.valid(data.Faction))
		or (data.Photos ~= nil and not PhotoRules.valid(data.Photos))
		or not BusinessRules.validProfile(data.Business)
		or not NightTramRules.valid(data.LastNightTram)
		or not SeasonGiftRules.valid(data.SeasonalGifts)
		or (data.AudioMix ~= nil and not Mix.valid(data.AudioMix))
		or (data.Language ~= nil and not Locale.valid(data.Language))
		or not DailyQuests.valid(data.DailyQuests)
		or not Today.valid(data.Today)
		or not require(script.Parent.Parent.game.WeeklyRankRules).valid(data.WeeklyRanking)
		or not require(script.Parent.Parent.game.PostGiftRules).valid(data.PostGift)
		or not require(script.Parent.Parent.game.PostcardRules).valid(data.Postcards)
		or not TransportSocial.valid(data.TransportSocial)
		or not RoadOrder.valid(data.RoadOrder)
	then
		return false
	end
	if data.DevReplacements ~= nil then
		local j = data.DevReplacements
		if
			type(j) ~= "table"
			or not integer(j.Revision, 1, 1e9)
			or type(j.Order) ~= "table"
			or type(j.Receipts) ~= "table"
			or #j.Order > 128
		then
			return false
		end
		local seen, count = {}, 0
		for index, id in j.Order do
			if
				not integer(index, 1, #j.Order)
				or type(id) ~= "string"
				or #id > 100
				or seen[id]
				or j.Receipts[id] ~= true
			then
				return false
			end
			seen[id] = true
		end
		for id, value in j.Receipts do
			count += 1
			if value ~= true or not seen[id] then
				return false
			end
		end
		if count ~= #j.Order then
			return false
		end
	end
	if
		data.Version >= 2
		and (type(data.LicenseB) ~= "boolean" or type(data.TutorialDone) ~= "boolean")
	then
		return false
	end
	if not CivicSchema.valid(data.Immersion) then
		return false
	end
	if
		data.Version >= 3
		and (
			not validCareer(data)
			or not validTransfers(data.Transfers)
			or not validTransitReceipts(data.TransitReceipts)
		)
	then
		return false
	end
	if
		type(data.Balance) ~= "number"
		or data.Balance ~= data.Balance
		or data.Balance < 0
		or data.Balance > 1e9
		or data.Balance % 1 ~= 0
	then
		return false
	end
	if
		type(data.Owned) ~= "table"
		or type(data.Operations) ~= "table"
		or type(data.Order) ~= "table"
	then
		return false
	end
	for key, value in data.Owned do
		if type(key) ~= "string" or value ~= true then
			return false
		end
	end
	if not GarageSchema.valid(data) then
		return false
	end
	if #data.Order > Config.OperationLimit then
		return false
	end
	local count, seen = 0, {}
	for key, value in data.Operations do
		if type(key) ~= "string" or #key > 100 or value ~= true then
			return false
		end
		count += 1
	end
	if count ~= #data.Order then
		return false
	end
	for index, id in data.Order do
		if
			type(index) ~= "number"
			or index % 1 ~= 0
			or index < 1
			or index > count
			or type(id) ~= "string"
			or seen[id]
			or not data.Operations[id]
		then
			return false
		end
		seen[id] = true
	end
	if data.Lease ~= nil then
		if
			type(data.Lease) ~= "table"
			or type(data.Lease.Token) ~= "string"
			or type(data.Lease.Expires) ~= "number"
			or data.Lease.Expires ~= data.Lease.Expires
			or data.Lease.Expires % 1 ~= 0
			or data.Lease.Expires < 0
			or data.Lease.Expires > 1e11
		then
			return false
		end
	end
	return true
end

function Schema.migrate(raw: any): any
	if not Schema.valid(raw) then
		return nil
	end
	local data = Schema.copy(raw)
	data.Faction = data.Faction or FactionRules.new()
	data.Photos = data.Photos or PhotoRules.new()
	data.SeasonalGifts = data.SeasonalGifts or SeasonGiftRules.new()
	data.RoadOrder = data.RoadOrder or RoadOrder.new()
	data.AudioMix = data.AudioMix or Mix.new()
	data.Language = data.Language or "auto"
	if data.Version == 1 then
		data.LicenseB = data.LicenseB == true
		data.TutorialDone = data.TutorialDone == true
	end
	if data.Version < 3 then
		data.Version = 3
		data.Career = careerDefaults()
		data.Civic = { Passport = false, Bank = false, Phone = false }
		data.Quests = { Step = 1, Completed = {}, FlowVersion = 2, Skipped = {} }
		data.SelectedCar = "volna"
		data.Transfers = {}
	end
	if data.Version == 3 then
		data.Career.XP = CareerRules.migrateXP(data.Career.XP)
		data.Career.Operations = {}
		data.Career.ActiveMinutes = 0
		data.Career.LevelSeen = CareerRules.level(data.Career.XP)
		data.Version = 4
	end
	CourierQuest.migrate(data)
	GarageSchema.migrate(data)
	CivicSchema.migrate(data)
	data.Transfers = data.Transfers or {}
	data.TransitReceipts = data.TransitReceipts or {}
	if data.Version == 4 then
		data.Household = Household.new()
		data.Version = 5
	end
	data.Quests.FlowVersion = data.Quests.FlowVersion or 1
	data.Quests.Skipped = data.Quests.Skipped or {}
	return data
end

return Schema
