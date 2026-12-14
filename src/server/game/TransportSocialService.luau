--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Rules = require(script.Parent.TransportSocialRules)
local Daily = require(script.Parent.DailyQuestRules)
local Players = game:GetService("Players")
local Service = {}
function Service.new(profiles: any, notify: any): any
	local api, busy = {}, {}
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if action ~= "TransportTip" then
			return nil
		end
		if session.transitRide or session.taxiTrip or session.taxiRequestId then
			return "FinishCurrentRide"
		end
		if type(payload) ~= "string" then
			return "InvalidTip"
		end
		local id, raw = payload:match("^([^|]+)|(%d+)$")
		local amount = tonumber(raw)
		if not id or #id > 80 or not amount then
			return "InvalidTip"
		end
		local ok, reason = profiles:apply(player.UserId, "social-tip:" .. id, function(data)
			return Rules.tip(data, id, amount, Daily.day(os.time()))
		end)
		return if ok then L10n.source("Text.818eaddfa948") else reason
	end
	function api.tick(player: Player)
		if busy[player.UserId] then
			return
		end
		local data = profiles:get(player.UserId)
		local item = data and data.TransportSocial and data.TransportSocial.Outbox
		if not item or not profiles:get(item.Driver) then
			return
		end
		busy[player.UserId] = true
		local safe, credited, creditReason = pcall(function()
			return profiles:apply(
				item.Driver,
				"social-credit:" .. player.UserId .. ":" .. item.Serial,
				function(target)
					local ok, why = Rules.credit(target, player.UserId, item)
					if ok and why == "SocialCredited" and not item.Tip then
						require(script.Parent.TodayRules).transit(
							target,
							math.floor(os.time() / 86400),
							1,
							nil
						)
						Daily.event(
							target,
							"PlayerRide",
							Daily.day(os.time()),
							item.Driver,
							player.UserId
						)
					end
					return ok, why
				end
			)
		end)
		if safe and credited then
			local driver = Players:GetPlayerByUserId(item.Driver)
			if driver and notify and creditReason == "SocialCredited" then
				notify(
					driver,
					(
						if item.Tip
							then L10n.source("Text.1c422d611327")
							else L10n.source("Text.8d2dbec1385b")
					)
						.. item.Amount
						.. " ₽."
				)
			end
			pcall(function()
				local acked = profiles:apply(
					player.UserId,
					"social-ack:" .. item.Serial,
					function(source)
						local out = source.TransportSocial and source.TransportSocial.Outbox
						if out and out.Serial == item.Serial then
							source.TransportSocial.Outbox = nil
						end
						return true, "SocialAcknowledged"
					end
				)
				if acked and notify then
					notify(player, L10n.source("Text.bda10bd543b5"))
				end
			end)
		end
		busy[player.UserId] = nil
	end
	function api.snapshot(data: any): any
		local s = data and data.TransportSocial
		return s
			and s.Ride
			and {
				Id = s.Ride.Id,
				CanTip = not s.Ride.Tipped and s.Outbox == nil,
				Pending = s.Outbox ~= nil,
				Limit = Rules.DailyTipLimit,
			}
	end
	return api
end
return Service
