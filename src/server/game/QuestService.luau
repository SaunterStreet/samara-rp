--!strict
local Rules = require(script.Parent.QuestLine)
local Career = require(script.Parent.CareerRules)
local CourierGoal = require(script.Parent.CourierQuest)
local Service = {}
function Service.new(
	profiles: any,
	city: any,
	publish: (Player, string?, string?, boolean?) -> ()
): any
	local service = {}
	function service.tick(player: Player, session: any)
		if
			session.storyBusy
			or session.busy
			or not session.storyReadyAt
			or os.clock() < (session.storyRetryAt or 0)
		then
			return
		end
		local data = profiles:get(player.UserId)
		if not data or not data.Quests.Story then
			return
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local arrival = (not data.Immersion or data.Immersion.ArrivalSeen)
			and (
				session.arrivalConfirmed
				or (
					root
					and root:IsA("BasePart")
					and human
					and human.Health > 0
					and os.clock() - session.storyReadyAt >= 4
					and city.arrival ~= nil
					and (root.Position - city.arrival).Magnitude < 80
				)
			)
		local gift = CourierGoal.pending(data)
		local id = if gift then CourierGoal.Id else Rules.pending(data, arrival == true)
		if
			not gift
			and (
				id == "Phone" and CourierGoal.holdsStory(data, session)
				or id == "LicenseB" and CourierGoal.shift(session)
			)
		then
			return
		end
		if not id then
			return
		end
		session.storyBusy = true
		task.spawn(function()
			local ok, reason = profiles:apply(
				player.UserId,
				if gift then "courier-moped:v1" else "story-reward:v1:" .. id,
				function(candidate)
					return if gift
						then CourierGoal.grant(candidate)
						else Rules.grant(candidate, id, arrival == true)
				end
			)
			session.storyBusy = false
			if ok then
				publish(player)
			elseif reason ~= "ProfileBusy" then
				session.storyRetryAt = os.clock() + 30
				publish(player, reason)
			end
		end)
	end
	function service.handle(player: Player, action: string, payload: any): string?
		if action ~= "AckQuestReward" and action ~= "QuestLater" and action ~= "QuestResume" then
			return nil
		end
		if action == "AckQuestReward" and type(payload) == "string" then
			local level = tonumber(payload:match("^Level:(%d+)$"))
			if level then
				local _, reason = profiles:apply(
					player.UserId,
					"level-seen:" .. level,
					function(data)
						return Career.ackLevel(data, level)
					end
				)
				publish(player)
				return reason
			end
		end
		if payload == CourierGoal.Id and action == "AckQuestReward" then
			local ok, reason =
				profiles:apply(player.UserId, "courier-moped-seen:v1", CourierGoal.acknowledge)
			if ok then
				publish(player)
			end
			return reason
		end
		if type(payload) ~= "string" or not Rules.definition(payload) then
			return "InvalidRequest"
		end
		local ok, reason = profiles:apply(
			player.UserId,
			if action == "AckQuestReward" then "story-seen:v1:" .. payload else nil,
			function(data)
				if action == "AckQuestReward" then
					return Rules.acknowledge(data, payload)
				end
				if action == "QuestLater" then
					return Rules.skip(data, payload)
				end
				return Rules.resume(data, payload)
			end
		)
		if ok then
			publish(player)
		end
		return if ok and action == "AckQuestReward" then "RewardSeen" else reason
	end
	return service
end
return Service
