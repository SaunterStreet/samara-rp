--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Messaging = game:GetService("MessagingService")
local Topic = "HomeCelebration_1"
local Announcements = {}
function Announcements.new(send: (Player, string, any) -> ()): (Player) -> ()
	local function deliver(uid: number, name: string)
		for _, other in Players:GetPlayers() do
			if other.UserId == uid then
				continue
			end
			task.spawn(function()
				local ok, friend = pcall(other.IsFriendsWith, other, uid)
				if ok and friend and other.Parent == Players then
					send(other, "Housewarming", { From = name })
				end
			end)
		end
	end
	local live = not Run:IsStudio() and game.GameId ~= 0
	if live then
		task.spawn(function()
			local seen: { [number]: number } = {}
			local function received(message)
				local v = message.Data
				if
					type(v) ~= "table"
					or type(v.uid) ~= "number"
					or v.uid <= 0
					or v.uid % 1 ~= 0
					or type(v.name) ~= "string"
					or #v.name > 128
					or v.server == game.JobId
				then
					return
				end
				local now = os.clock()
				for uid, untilAt in seen do
					if untilAt <= now then
						seen[uid] = nil
					end
				end
				if seen[v.uid] then
					return
				end
				seen[v.uid] = now + 300
				deliver(v.uid, v.name)
			end
			-- One subscription per live server. A transient outage must not affect housing.
			for attempt = 1, 3 do
				local ok = pcall(Messaging.SubscribeAsync, Messaging, Topic, received)
				if ok then
					return
				end
				task.wait(attempt * 3)
			end
		end)
	end
	return function(owner: Player)
		deliver(owner.UserId, owner.DisplayName)
		if live then
			task.spawn(function()
				pcall(
					Messaging.PublishAsync,
					Messaging,
					Topic,
					{ uid = owner.UserId, name = owner.DisplayName, server = game.JobId }
				)
			end)
		end
	end
end
return Announcements
