--!strict
-- Pure calendar/progress/claim rules. Server-verified events are the only input.
local Config = require(script.Parent.DailyQuestConfig)
local Career = require(script.Parent.CareerRules)
local Rules = {}
local targets = {}
local rewards = {}
for _, task in Config.Tasks do
	targets[task.Id] = task.Target
	rewards[task.Id] = task.Reward
end
local function allClaimed(value: any): boolean
	return value.Claimed.Social and value.Claimed.Work and value.Claimed.Ride
end
local workEvents = {
	Delivered = true,
	FactoryPaid = true,
	ConstructionPaid = true,
	CarCourierPaid = true,
	SanitationPaid = true,
	TaxiPaid = true,
	BusPaid = true,
	MinibusPaid = true,
	PostalPaid = true,
	MechanicPaid = true,
	TramPaid = true,
	TrolleyPaid = true,
}
local function integer(v: any, minimum: number, maximum: number): boolean
	return type(v) == "number" and v == v and v % 1 == 0 and v >= minimum and v <= maximum
end
function Rules.day(timestamp: number): number
	assert(integer(timestamp, 0, 8e12), "Invalid server timestamp")
	return math.floor((timestamp + (24 - Config.ResetHourUtc) * 3600) / 86400)
end
function Rules.valid(value: any): boolean
	if value == nil then
		return true
	end
	if
		type(value) ~= "table"
		or (value.Version ~= 1 and value.Version ~= 2 and value.Version ~= Config.Version)
		or not integer(value.Day, 0, 1e8)
		or not integer(value.Tokens, 0, Career.MaximumCounter)
		or not integer(value.DaysCompleted, 0, Career.MaximumCounter)
		or type(value.Progress) ~= "table"
		or type(value.Claimed) ~= "table"
	then
		return false
	end
	if
		value.Version == 3
		and (
			not integer(value.LoginDays, 1, Career.MaximumCounter)
			or not integer(value.PlaySeconds, 0, 1800)
		)
	then
		return false
	end
	if value.LastCityEvent ~= nil and not integer(value.LastCityEvent, 0, 8e12) then
		return false
	end
	if value.WeekCount ~= nil and not integer(value.WeekCount, 0, 3) then
		return false
	end
	if value.WeekNumber ~= nil and not integer(value.WeekNumber, 0, 1e8) then
		return false
	end
	if value.WeekPin ~= nil and type(value.WeekPin) ~= "boolean" then
		return false
	end
	if value.Version >= 2 then
		if type(value.BonusClaimed) ~= "boolean" or type(value.BonusLegacy) ~= "boolean" then
			return false
		end
		if value.BonusClaimed ~= allClaimed(value) then
			return false
		end
		if value.BonusLegacy and not value.BonusClaimed then
			return false
		end
	end
	local progressKeys, claimKeys = 0, 0
	for key, target in targets do
		if
			not integer(value.Progress[key], 0, target)
			or type(value.Claimed[key]) ~= "boolean"
			or (value.Claimed[key] and value.Progress[key] ~= target)
		then
			return false
		end
	end
	for key in value.Progress do
		if not targets[key] then
			return false
		end
		progressKeys += 1
	end
	for key in value.Claimed do
		if not targets[key] then
			return false
		end
		claimKeys += 1
	end
	return progressKeys == 3 and claimKeys == 3
end
function Rules.ensure(data: any, day: number): (boolean, string)
	assert(integer(day, 0, 1e8), "Invalid day")
	local old = data.DailyQuests
	if not Rules.valid(old) then
		return false, "InvalidDailyQuests"
	end
	if old and old.Day >= day then
		if old.Version < Config.Version then
			if old.Version == 1 then
				old.BonusClaimed = allClaimed(old)
				old.BonusLegacy = old.BonusClaimed
			end
			old.Version, old.LoginDays, old.PlaySeconds = Config.Version, 1, 0
			return true, "DailyMigrated"
		end
		return true, "DailyCurrent"
	end
	data.DailyQuests = {
		Version = Config.Version,
		Day = day,
		LastCityEvent = if old then old.LastCityEvent else nil,
		WeekPin = if old then old.WeekPin == true else false,
		WeekNumber = math.floor((day + 3) / 7),
		WeekCount = if old and old.WeekNumber == math.floor((day + 3) / 7)
			then old.WeekCount or 0
			else 0,
		LoginDays = math.min(Career.MaximumCounter, (if old then old.LoginDays or 1 else 0) + 1),
		PlaySeconds = if old then old.PlaySeconds or 0 else 0,
		Tokens = if old then old.Tokens else 0,
		DaysCompleted = if old then old.DaysCompleted else 0,
		Progress = { Social = 0, Work = 0, Ride = 0 },
		Claimed = { Social = false, Work = false, Ride = false },
		BonusClaimed = false,
		BonusLegacy = false,
	}
	return true, "DailyReady"
end
function Rules.event(
	data: any,
	event: string,
	day: number,
	actorId: number?,
	peerId: number?
): boolean
	local key: string? = nil
	if event == "PassportShown" or event == "HomeVisit" or event == "PlayerRide" then
		if
			not integer(actorId, -1e12, 1e12)
			or not integer(peerId, -1e12, 1e12)
			or actorId == 0
			or peerId == 0
			or actorId == peerId
		then
			return false
		end
		key = "Social"
	elseif workEvents[event] then
		key = "Work"
	elseif event == "TransitRide" or event == "TramRide" or event == "TrolleyRide" then
		key = "Ride"
	end
	if not key then
		return false
	end
	-- Rotate in the same paid/event transaction. A fact just after reset
	-- must not be lost while the periodic UI refresh is still pending.
	local ready = Rules.ensure(data, day)
	if not ready then
		return false
	end
	local value = data.DailyQuests
	if value.Day ~= day or value.Progress[key] >= targets[key] then
		return false
	end
	value.Progress[key] += 1
	return true
end
function Rules.claim(data: any, day: number, id: string): (boolean, string)
	local value, reward = data.DailyQuests, rewards[id]
	if not value or value.Day ~= day or not targets[id] then
		return false, "DailyChanged"
	end
	if value.Claimed[id] then
		return true, "DailyAlreadyClaimed"
	end
	if value.Progress[id] < targets[id] then
		return false, "DailyIncomplete"
	end
	local migrated = Rules.ensure(data, day)
	if not migrated then
		return false, "InvalidDailyQuests"
	end
	local completes = not value.BonusClaimed
	for key in targets do
		if key ~= id and not value.Claimed[key] then
			completes = false
		end
	end
	local money = reward.Money + (if completes then Config.Bonus.Money else 0)
	local xp = reward.XP + (if completes then Config.Bonus.XP else 0)
	local tokens = reward.Tokens + (if completes then Config.Bonus.Tokens else 0)
	if
		data.Balance + money > Career.MaximumCounter
		or data.Career.XP + xp > Career.MaximumCounter
		or value.Tokens + tokens > Career.MaximumCounter
		or (completes and value.DaysCompleted >= Career.MaximumCounter)
	then
		return false, "DailyLimit"
	end
	value.Claimed[id] = true
	data.Balance += money
	Career.addXP(data, xp)
	value.Tokens += tokens
	if completes then
		value.BonusClaimed = true
		value.DaysCompleted += 1
		value.WeekNumber = math.floor((day + 3) / 7)
		value.WeekCount = math.min(3, (value.WeekCount or 0) + 1)
		if value.WeekCount == 3 then
			value.WeekPin = true
		end
	end
	return true, if completes then "DailyCompleted" else "DailyClaimed"
end
function Rules.snapshot(data: any): any?
	local value = data and data.DailyQuests
	if not value then
		return nil
	end
	local tasks, revision, claimedCount = {}, tostring(value.Day), 0
	for _, row in Config.Tasks do
		table.insert(tasks, {
			Id = row.Id,
			Title = row.Title,
			Description = row.Description,
			Social = row.Social,
			Target = row.Target,
			Progress = value.Progress[row.Id],
			Claimed = value.Claimed[row.Id],
			Reward = table.clone(row.Reward),
			Difficulty = row.Difficulty,
		})
		if value.Claimed[row.Id] then
			claimedCount += 1
		end
		revision ..= ":" .. value.Progress[row.Id] .. ":" .. tostring(value.Claimed[row.Id])
	end
	revision ..= ":" .. tostring(value.BonusClaimed) .. ":" .. value.Tokens
	return {
		Day = value.Day,
		Tasks = tasks,
		Tokens = value.Tokens,
		DaysCompleted = value.DaysCompleted,
		LoginDays = value.LoginDays or 1,
		WeekCount = value.WeekCount or 0,
		WeekPin = value.WeekPin == true,
		Revision = revision,
		ResetLabel = string.format("%02d:00 UTC", Config.ResetHourUtc),
		NextReset = value.Day * 86400 + Config.ResetHourUtc * 3600,
		Bonus = {
			Reward = table.clone(Config.Bonus),
			Claimed = value.BonusClaimed == true,
			Legacy = value.BonusLegacy == true,
			Progress = claimedCount,
		},
	}
end
return table.freeze(Rules)
