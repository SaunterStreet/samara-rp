--!strict
local Players = game:GetService("Players")
local Prompts = game:GetService("ProximityPromptService")
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Rules = require(script.Parent.PostcardRules)
local Today = require(script.Parent.TodayRules)
local Rewards = require(script.Parent.PostcardRewards)
local Service = {}
function Service.new(context: any, city: any): any
	local root = workspace:FindFirstChild("City")
	if not city.manual or not root then
		return {}
	end
	local spots = require(script.Parent.Parent.world.PostcardWorld).create(root)
	local nextUse: { [Player]: number } = {}
	local busy: { [Player]: boolean } = {}
	local function present(player: Player, anchor: BasePart): boolean
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart")
		return anchor:IsDescendantOf(root)
			and player.Parent == Players
			and r ~= nil
			and r:IsA("BasePart")
			and h ~= nil
			and Rules.canCollect(
				(r.Position - anchor.Position).Magnitude,
				h.Health > 0,
				h.SeatPart ~= nil,
				player:GetAttribute("InteriorId") ~= nil
					or player:GetAttribute("HomeOwnerId") ~= nil
			)
	end
	Prompts.PromptTriggered:Connect(function(prompt, player)
		local anchor = spots[prompt]
		if not anchor or busy[player] or (nextUse[player] or 0) > os.clock() then
			return
		end
		nextUse[player] = os.clock() + 0.45
		local data = context.profiles:get(player.UserId)
		if not Today.unlocked(data) or not present(player, anchor) then
			return
		end
		local id = anchor.Name
		if data.Postcards and data.Postcards[id] then
			return
		end
		busy[player] = true
		local ok, reward = context.profiles:apply(
			player.UserId,
			"postcard:" .. id,
			function(candidate)
				if not Today.unlocked(candidate) or not present(player, anchor) then
					return false, "Unavailable"
				end
				return Rules.collect(candidate, id)
			end
		)
		busy[player] = nil
		if ok and player.Parent == Players then
			Rewards.sync(player, context.profiles:get(player.UserId))
			context.publish(
				player,
				Text.source(
					if reward == "Frame"
							or reward == "Pin"
							or reward == "Item"
						then "Postcard." .. reward
						else "Postcard.Found"
				)
			)
		end
	end)
	local function spawn(player: Player)
		player.CharacterAppearanceLoaded:Connect(function()
			Rewards.sync(player, context.profiles:get(player.UserId))
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		busy[p], nextUse[p] = nil, nil
	end)
	Players.PlayerAdded:Connect(spawn)
	for _, p in Players:GetPlayers() do
		spawn(p)
	end
	return {}
end
return Service
