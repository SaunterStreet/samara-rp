--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Owner revision L. Private review configuration, no live ConfigService writes.
local function reward(money: number, tokens: number): any
	return table.freeze({ Money = money, XP = money / 250, Tokens = tokens })
end
local rewards = table.freeze({
	Simple = reward(1500, 1),
	Standard = reward(2500, 2),
	Long = reward(3000, 2),
	Hard = reward(5000, 3),
})
return table.freeze({
	Version = 3,
	ResetHourUtc = 21,
	Rewards = rewards,
	Bonus = reward(5000, 1),
	Tasks = table.freeze({
		table.freeze({
			Id = "Social",
			Target = 1,
			Title = L10n.source("PX.TogetherTitle"),
			Description = L10n.source("PX.TogetherBody"),
			Social = true,
			Difficulty = "Simple",
			Reward = rewards.Simple,
		}),
		table.freeze({
			Id = "Work",
			Target = 2,
			Title = L10n.source("Text.f85c05220c74"),
			Description = L10n.source("Text.6e8e1c6973f4"),
			Social = false,
			Difficulty = "Standard",
			Reward = rewards.Standard,
		}),
		table.freeze({
			Id = "Ride",
			Target = 1,
			Title = L10n.source("Text.0dbb2b18136c"),
			Description = L10n.source("Text.71f425aa101c"),
			Social = false,
			Difficulty = "Long",
			Reward = rewards.Long,
		}),
	}),
})
