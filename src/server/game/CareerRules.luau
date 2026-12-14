--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Private arithmetic. Only verified server operations call applyOperation.
local Config = require(script.Parent.EconomyConfig)
local News = require(script.Parent.NewsRules)
local Rules = {
	StartingBalance = 1000,
	FirstCarPrice = Config.Cars.volna,
	MaximumLevel = 50,
	MaximumCounter = 1000000000,
}
local function integer(n: any, low: number, high: number): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n >= low and n <= high
end
function Rules.threshold(level: number): number
	assert(integer(level, 1, 50), "Invalid level")
	return Config.Thresholds[level]
end
function Rules.level(xp: number): number
	assert(integer(xp, 0, Rules.MaximumCounter), "Invalid XP")
	local level = 1
	while level < 50 and xp >= Rules.threshold(level + 1) do
		level += 1
	end
	return level
end
function Rules.multiplier(level: number): number
	assert(integer(level, 1, 50), "Invalid level")
	return (level + 9) / 10
end
local function operation(kind: string): string
	return if kind == "MopedCourier"
		then "Courier"
		elseif kind == "Factory" then "FactorySort"
		else kind
end
function Rules.rank(operations: any, kind: string): any
	kind = operation(kind)
	local row = Config.Operations[kind]
	local count = if operations then operations[kind] or 0 else 0
	if operations and (kind == "FactorySort" or kind == "FactoryPack") then
		count = (operations.FactorySort or 0) + (operations.FactoryPack or 0)
	end
	local minutes = if row then count * row.CycleSeconds / 60 else 0
	for index = #Config.Ranks, 1, -1 do
		if minutes >= Config.Ranks[index].Minutes then
			return Config.Ranks[index]
		end
	end
	return Config.Ranks[1]
end
function Rules.rate(level: number, kind: string?, operations: any?, at: number?): number
	local id = operation(kind or "Courier")
	return math.round(
		Config.TargetPerMinute
			* (1 + Config.PremiumPercent[id] / 100)
			* Rules.multiplier(level)
			* (1 + Rules.rank(operations, id).Bonus / 100)
			* (1 + News.percent(id, at) / 100)
	)
end
function Rules.quote(
	xp: number,
	kind: string,
	remainder: number?,
	operations: any?,
	at: number?
): (number, number)
	local row = Config.Operations[kind]
	assert(row, "Unknown operation")
	local carry = remainder or 0
	assert(integer(carry, 0, 59), "Invalid remainder")
	local numerator = math.round(
		row.BasePay
			* (Rules.level(xp) + 9)
			* (100 + Rules.rank(operations, kind).Bonus)
			* 6
			/ 100
			* (1 + News.percent(kind, at) / 100)
	) + carry
	return math.floor(numerator / 60), numerator % 60
end
function Rules.addXP(data: any, amount: number)
	assert(integer(amount, 0, Rules.MaximumCounter), "Invalid XP grant")
	assert(data.Career.XP + amount <= Rules.MaximumCounter, "XP limit")
	data.Career.XP += amount
end
function Rules.applyOperation(data: any, kind: string, at: number?): number
	local now = at or os.time()
	local pay, remainder =
		Rules.quote(data.Career.XP, kind, data.Career.PayRemainder, data.Career.Operations, now)
	assert(
		data.Balance + pay <= Rules.MaximumCounter
			and data.Career.Earned + pay <= Rules.MaximumCounter,
		"Money limit"
	)
	local count = data.Career.Operations[kind] or 0
	assert(count < Rules.MaximumCounter, "Operation limit")
	Rules.addXP(data, Config.Operations[kind].XP * News.xp(kind, now))
	data.Balance += pay
	data.Career.Earned += pay
	data.Career.PayRemainder = remainder
	data.Career.Operations[kind] = count + 1
	return pay
end
-- A manual tram shift pays each served stop at the established hourly rate.
-- Waiting away from the stop and stationary depot restarts earn no credit.
function Rules.applyTramStop(
	data: any,
	seconds: number,
	stops: number,
	final: boolean,
	at: number?
): number
	local now = at or os.time()
	assert(integer(seconds, 0, 900) and integer(stops, 2, 16), "Invalid tram service evidence")
	local level = Rules.level(data.Career.XP)
	local full = Rules.quote(data.Career.XP, "Tram", 0, data.Career.Operations, now)
	local wage = math.min(
		math.floor(full / stops),
		math.floor(Rules.rate(level, "Tram", data.Career.Operations, now) * seconds / 60)
	)
	assert(
		data.Balance + wage <= Rules.MaximumCounter
			and data.Career.Earned + wage <= Rules.MaximumCounter,
		"Money limit"
	)
	if final then
		local count = data.Career.Operations.Tram or 0
		assert(count < Rules.MaximumCounter, "Operation limit")
		Rules.addXP(data, Config.Operations.Tram.XP * News.xp("Tram", now))
		data.Career.Operations.Tram = count + 1
	end
	data.Balance += wage
	data.Career.Earned += wage
	return wage
end
-- Earlier frozen journal obligations retain their agreed wage.
function Rules.applyTaxiReceipt(data: any, wage: number, promisedXP: number?): number
	assert(integer(wage, 0, 1000000), "Invalid journal wage")
	assert(
		data.Balance + wage <= Rules.MaximumCounter
			and data.Career.Earned + wage <= Rules.MaximumCounter,
		"Money limit"
	)
	Rules.addXP(data, promisedXP or Config.Operations.Taxi.XP)
	data.Balance += wage
	data.Career.Earned += wage
	data.Career.Operations.Taxi = (data.Career.Operations.Taxi or 0) + 1
	return wage
end
function Rules.migrateXP(oldXP: number): number
	assert(integer(oldXP, 0, Rules.MaximumCounter), "Invalid legacy XP")
	local level = 1
	local function oldThreshold(n: number): number
		return 120 * (n - 1) * (n + 2)
	end
	while level < 20 and oldXP >= oldThreshold(level + 1) do
		level += 1
	end
	local low = oldThreshold(level)
	local fraction = math.clamp((oldXP - low) / (oldThreshold(level + 1) - low), 0, 0.999999)
	return Rules.threshold(level)
		+ math.floor(fraction * (Rules.threshold(level + 1) - Rules.threshold(level)))
end
function Rules.payText(xp: number, kind: string, operations: any?): string
	local pay = Rules.quote(xp, kind, 0, operations)
	return "≈ " .. pay .. L10n.source("Text.048799a159bb") .. Config.Operations[kind].Label
end
function Rules.levelRewards(data: any): { any }
	local level = Rules.level(data.Career.XP)
	if level <= data.Career.LevelSeen then
		return {}
	end
	for _, receipt in data.Quests.Story.Rewards do
		if not receipt.Seen and receipt.After > receipt.Before and receipt.After >= level then
			return {}
		end
	end
	return {
		{
			Id = "Level:" .. level,
			Title = L10n.source("Text.44dc3029b522"),
			Money = 0,
			LevelBefore = data.Career.LevelSeen,
			LevelAfter = level,
		},
	}
end
function Rules.ackLevel(data: any, level: number): (boolean, string)
	if not integer(level, 1, Rules.level(data.Career.XP)) then
		return false, "InvalidReward"
	end
	data.Career.LevelSeen = math.max(data.Career.LevelSeen, level)
	return true, "RewardSeen"
end
return table.freeze(Rules)
