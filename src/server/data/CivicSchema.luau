--!strict

local Documents = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("civic")
		:WaitForChild("DocumentConstants")
)

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Fictional roleplay data only. Never a real identity or bank record.
local CS = {}
local Lifestyle = require(script.Parent.Parent.game.LifestyleRules)
local LifestyleCatalog = require(game.ReplicatedStorage.Shared.civic.LifestyleCatalog)
local Designs = require(game:GetService("ReplicatedStorage").Shared.civic.BankDesigns)
local function integer(n: any, lo: number, hi: number): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n >= lo and n <= hi
end
function CS.ownerId(id: any, studio: boolean, gameId: number): boolean
	return integer(id, 1, 1e16) or (studio and gameId == 0 and integer(id, -8, -1))
end
function CS.name(word: any): boolean
	if type(word) ~= "string" or #word > 64 then
		return false
	end
	local n = utf8.len(word)
	if not n or n < 2 or n > 16 then
		return false
	end
	for _, c in utf8.codes(word) do
		if
			not (
				c >= 65 and c <= 90
				or c >= 97 and c <= 122
				or c >= 1040 and c <= 1103
				or c == 1025
				or c == 1105
			)
		then
			return false
		end
	end
	return true
end
function CS.birth(value: any): boolean
	if
		type(value) ~= "table"
		or not integer(value.Year, 1980, 2008)
		or not integer(value.Month, 1, 12)
		or not integer(value.Day, 1, 31)
	then
		return false
	end
	local days =
		{ 31, if value.Year % 4 == 0 then 29 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
	return value.Day <= days[value.Month]
end
function CS.new(): any
	return { Version = 1, ArrivalSeen = false, History = {} }
end
function CS.migrate(data: any)
	if data.Immersion then
		return
	end
	local i = CS.new()
	i.ArrivalSeen = data.TutorialDone == true
		or data.Civic.Passport
		or data.Civic.Bank
		or data.Civic.Phone
		or (data.Quests.Story and data.Quests.Story.Done.Arrival == true)
		or next(data.Quests.Completed) ~= nil
	if data.Civic.Phone then
		i.PhoneModel = "Onsong"
	end
	data.Immersion = i
end
function CS.migrateCardDesign(data: any): boolean
	if type(data) ~= "table" or type(data.Immersion) ~= "table" then
		return false
	end
	local card = data.Immersion.BankCard
	if type(card) ~= "table" or card.DesignVersion ~= nil or not integer(card.Design, 1, 3) then
		return false
	end
	card.Design = Designs.displayId(card.Design, nil)
	card.DesignVersion = Designs.Version
	return true
end
function CS.valid(i: any): boolean
	if i == nil then
		return true
	end
	if
		type(i) ~= "table"
		or i.Version ~= 1
		or type(i.ArrivalSeen) ~= "boolean"
		or type(i.History) ~= "table"
		or #i.History > 12
	then
		return false
	end
	if
		i.PhoneModel ~= nil
		and i.PhoneModel ~= "Starter"
		and i.PhoneModel ~= "Onsong"
		and i.PhoneModel ~= "YouPhone"
		and i.PhoneModel ~= "GukolPixi"
	then
		return false
	end
	if not Lifestyle.valid(LifestyleCatalog, i.Lifestyle) then
		return false
	end
	if i.WelcomeRideStage ~= nil and not integer(i.WelcomeRideStage, 0, 2) then
		return false
	end
	if i.OwnedPhoneCases ~= nil then
		if type(i.OwnedPhoneCases) ~= "table" then
			return false
		end
		for id, owned in i.OwnedPhoneCases do
			if owned ~= true or not ({ Birch = true, River = true, Clay = true })[id] then
				return false
			end
		end
	end
	if
		i.PhoneCase ~= nil
		and (
			type(i.PhoneCase) ~= "string"
			or not i.OwnedPhoneCases
			or not i.OwnedPhoneCases[i.PhoneCase]
		)
	then
		return false
	end
	if i.OwnedPhones ~= nil then
		if type(i.OwnedPhones) ~= "table" then
			return false
		end
		for id, owned in i.OwnedPhones do
			if owned ~= true or (id ~= "Onsong" and id ~= "YouPhone" and id ~= "GukolPixi") then
				return false
			end
		end
	end
	if i.Passport ~= nil then
		local p = i.Passport
		if
			type(p) ~= "table"
			or not CS.name(p.First)
			or not CS.name(p.Last)
			or not CS.birth(p.Birth)
			or p.Series ~= Documents.PassportSeries
			or type(p.Number) ~= "string"
			or not p.Number:match("^%d+$")
			or #p.Number > 20
			or not CS.ownerId(p.OwnerUserId, game:GetService("RunService"):IsStudio(), game.GameId)
			or not integer(p.Issued, 0, 1e11)
			or type(p.Appearance) ~= "table"
		then
			return false
		end
		local count = 0
		for key, value in p.Appearance do
			count += 1
			if count > 48 or type(key) ~= "string" or #key > 32 then
				return false
			end
			if type(value) == "number" then
				if value ~= value or value < 0 or value > 1e16 then
					return false
				end
			elseif type(value) == "string" then
				if #value > 4000 then
					return false
				end
			else
				return false
			end
		end
	end
	if i.BankCard ~= nil then
		local c = i.BankCard
		if
			type(c) ~= "table"
			or type(c.Id) ~= "string"
			or #c.Id > 40
			or not integer(
				c.Design,
				1,
				if c.DesignVersion == Designs.Version then Designs.Count else 3
			)
			or (c.DesignVersion ~= nil and c.DesignVersion ~= Designs.Version)
			or c.Signed ~= true
			or not integer(c.Issued, 0, 1e11)
		then
			return false
		end
	end
	local count = 0
	for key, v in i.History do
		count += 1
		if
			not integer(key, 1, 12)
			or type(v) ~= "table"
			or not integer(v.Amount, -1e9, 1e9)
			or type(v.Label) ~= "string"
			or #v.Label > 100
			or not integer(v.At, 0, 1e11)
		then
			return false
		end
	end
	return count == #i.History
end
function CS.record(data: any, before: number, operationId: string?, at: number)
	if data.Balance == before then
		return
	end
	CS.migrate(data)
	local delta = data.Balance - before
	local label = if operationId and operationId:find("story-reward:", 1, true)
		then L10n.source("Text.83df707243f2")
		elseif operationId and operationId:find("phone", 1, true) then L10n.source(
			"Text.be63f0feccea"
		)
		else if delta > 0
			then L10n.source("Text.8852c3c7ef7f")
			else L10n.source("Text.46d1c79ab062")
	table.insert(data.Immersion.History, 1, { Amount = delta, Label = label, At = at })
	while #data.Immersion.History > 12 do
		table.remove(data.Immersion.History)
	end
end
return CS
