--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Today = require(script.Parent.TodayRules)
local Rules = require(script.Parent.DailyQuestRules)
local Config = require(script.Parent.DailyQuestConfig)
local Service = {}
function Service.new(context: any): any
	local profiles = context.profiles
	local clock = context.clock or os.time
	local api = {}
	function api.ensure(player: Player): (boolean, string)
		local day = Rules.day(clock())
		local current = profiles:get(player.UserId)
		if not current then
			return false, "ProfileBusy"
		end
		if
			current.DailyQuests
			and current.DailyQuests.Day >= day
			and current.DailyQuests.Version == Config.Version
		then
			return true, "DailyCurrent"
		end
		return profiles:apply(player.UserId, "daily:v3:day:" .. day, function(data)
			return Rules.ensure(data, day)
		end)
	end
	function api.handle(player: Player, action: string, payload: any): string?
		if action == "TodayClaim" or action == "WearBadge" then
			local data = profiles:get(player.UserId)
			if not Today.unlocked(data) then
				return L10n.source("Today.Locked")
			end
			local day = math.floor(clock() / 86400)
			if action == "TodayClaim" and payload ~= tostring(day) then
				return L10n.source("Today.Expired")
			end
			if type(payload) ~= "string" then
				return "InvalidRequest"
			end
			if action == "TodayClaim" and data.Today and data.Today.LastClaim >= day then
				return L10n.source("Today.Received")
			end
			if action == "WearBadge" and not Today.canEquip(data, payload) then
				return L10n.source("Today.NeedBadge")
			end
			local ok, reason = profiles:apply(
				player.UserId,
				if action == "TodayClaim" then "today:gift:" .. day else nil,
				function(candidate)
					if action == "TodayClaim" then
						return Today.claim(candidate, day)
					end
					return Today.equip(candidate, payload)
				end
			)
			if ok then
				return L10n.source(
					if action == "TodayClaim" then "Today.Received" else "Today.Equipped"
				)
			end
			return if reason == "Limit" then "DailyLimit" else reason
		end
		if action ~= "DailyClaim" then
			return nil
		end
		local data = profiles:get(player.UserId)
		if not data then
			return "ProfileBusy"
		end
		local dayText, id = nil, nil
		if type(payload) == "string" then
			dayText, id = payload:match("^(%d+)|(%a+)$")
		end
		local day = tonumber(dayText)
		if not day or not id or day ~= Rules.day(clock()) then
			return L10n.source("Text.d2063cc8a426")
		end
		local ready, reason = api.ensure(player)
		if not ready then
			return reason
		end
		local ok, result = profiles:apply(
			player.UserId,
			"daily:claim:" .. day .. ":" .. id,
			function(candidate)
				return Rules.claim(candidate, day, id)
			end
		)
		if ok then
			return if result == "DailyAlreadyClaimed"
				then L10n.source("Text.c92a3186f0ee")
				elseif result == "DailyCompleted" then L10n.source("Text.1afbe62caadc")
					.. Config.Bonus.Money
					.. L10n.source("Text.0557802742ff")
				else L10n.source("Text.5954e19a6f0c")
		end
		return if result == "DailyIncomplete" then L10n.source("Text.19ca56801b20") else result
	end
	-- Persist only the first thirty minutes. Use an absolute session target so retries
	-- after an ambiguous write do not count the same seconds twice.
	function api.time(player: Player, session: any, leaving: boolean)
		local current = profiles:get(player.UserId)
		local daily = current and current.DailyQuests
		if not daily or daily.Version ~= Config.Version then
			return
		end
		local now = os.clock()
		session.nameSince = session.nameSince or now
		session.nameBase = session.nameBase or daily.PlaySeconds
		local target = math.min(1800, session.nameBase + math.floor(now - session.nameSince))
		player:SetAttribute("NewResident", target < 1800)
		player:SetAttribute("SevenVisits", daily.LoginDays >= 7)
		if
			target <= daily.PlaySeconds
			or (not leaving and target < 1800 and target - daily.PlaySeconds < 120)
		then
			return
		end
		profiles:apply(
			player.UserId,
			"newcomer:" .. current.Lease.Token .. ":" .. target,
			function(candidate)
				candidate.DailyQuests.PlaySeconds =
					math.max(candidate.DailyQuests.PlaySeconds, target)
				return true, "TimeRecorded"
			end
		)
	end
	function api.social(player: Player, peer: Player, fact: string)
		local day = Rules.day(clock())
		if not profiles:get(player.UserId) or player == peer then
			return
		end
		local ok = profiles:apply(player.UserId, "daily:social:" .. day, function(data)
			return Rules.event(data, fact, day, player.UserId, peer.UserId), "SocialVisit"
		end)
		if ok then
			context.publish(player)
		end
	end
	function api.tick(player: Player, session: any)
		if os.clock() < (session.dailyCheckAt or 0) or session.busy or session.profileChanging then
			return
		end
		session.dailyCheckAt = os.clock() + 5
		api.time(player, session, false)
		local utcDay = math.floor(clock() / 86400)
		local before = profiles:get(player.UserId)
		if before and Today.unlocked(before) and session.todayDay ~= utcDay then
			session.todayDay = utcDay
			context.publish(player)
		end
		if
			before
			and (
				not before.DailyQuests
				or before.DailyQuests.Day < Rules.day(clock())
				or before.DailyQuests.Version ~= Config.Version
			)
		then
			local ok = api.ensure(player)
			if ok then
				context.publish(player)
			end
		end
	end
	function api.snapshot(data: any): any?
		local result = Rules.snapshot(data)
		if result then
			result.Today = Today.snapshot(data, math.floor(clock() / 86400))
			local today = result.Today
			if today then
				result.Revision ..= ":" .. today.Day .. ":" .. today.Cycle .. ":" .. today.Slot .. ":" .. tostring(
					today.Ready
				) .. ":" .. today.MarkCount .. ":" .. tostring(today.Equipped) .. ":" .. tostring(
					today.Edition
				)
			end
		end
		return result
	end
	return api
end
return Service
