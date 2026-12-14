--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Intent-only UI v2 phone screen. Rewards and completion never come from the client.
local UI = script.Parent.Parent.ui
local E, Card, Button, Theme =
	require(UI.Elements), require(UI.Card), require(UI.Button), require(UI.Theme)
local Screen = {}
local function rewardText(reward: any): string
	return L10n.format("Text.b6dfbe7e3e73", {
		money = L10n.money(reward.Money),
		xp = reward.XP,
		tokens = L10n.plural(reward.Tokens, "Token"),
	})
end
function Screen.render(parent: Frame, width: number, height: number, daily: any, request: any)
	if not daily then
		E.label(parent, L10n.text("Text.6d673519dd46"), 16, 16, width - 32, 64, 20)
		return
	end
	E.label(
		parent,
		L10n.text("Text.a9456c478e99"),
		0,
		0,
		width,
		28,
		18,
		Theme.Colors.Ink,
		Theme.Fonts.Strong
	)
	E.label(
		parent,
		L10n.text("Text.a1b42cec2605")
			.. daily.ResetLabel
			.. L10n.text("Text.1300db901270")
			.. L10n.number(daily.Tokens)
			.. L10n.text("Text.a99a693b0349")
			.. L10n.number(daily.DaysCompleted),
		0,
		30,
		width,
		42,
		14,
		Theme.Colors.Muted
	)
	local visits = daily.LoginDays or 1
	E.label(
		parent,
		L10n.format("PX.LoginDays", { days = visits, count = math.min(7, visits) }),
		0,
		72,
		width,
		40,
		15,
		Theme.Colors.Accent
	)
	E.label(
		parent,
		L10n.format("PX.WeeklyPin", { count = daily.WeekCount or 0 }),
		0,
		110,
		width,
		34,
		14,
		Theme.Colors.Accent
	)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.Position, scroll.Size =
		"DailyTasks", UDim2.fromOffset(0, 148), UDim2.fromOffset(width, math.max(60, height - 148))
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 6
	scroll.CanvasSize, scroll.Parent = UDim2.fromOffset(0, (#daily.Tasks + 1) * 158), parent
	for i, task in daily.Tasks do
		local card = Card.create(
			scroll,
			UDim2.fromOffset(0, (i - 1) * 158),
			UDim2.fromOffset(width - 10, 146)
		)
		card.Name = "Daily_" .. task.Id
		local w = width - 10
		E.label(
			card,
			task.Title .. (if task.Social then L10n.text("Text.f7529f5451a0") else ""),
			14,
			8,
			w - 28,
			28,
			20,
			Theme.Colors.Ink,
			Theme.Fonts.Strong
		)
		E.label(card, task.Description, 14, 40, w - 28, 44, 15, Theme.Colors.Muted)
		E.label(
			card,
			task.Progress .. "/" .. task.Target,
			14,
			89,
			math.max(60, w - 170),
			20,
			16,
			Theme.Colors.Success,
			Theme.Fonts.Strong
		)
		E.label(
			card,
			rewardText(task.Reward),
			14,
			112,
			math.max(60, w - 170),
			24,
			if w < 420 then 12 else 14,
			Theme.Colors.Muted
		)
		local ready = task.Progress >= task.Target and not task.Claimed
		local button = Button.create(
			card,
			if task.Claimed
				then L10n.text("Text.4b678c240df8")
				elseif ready then L10n.text("Text.e276492e344d")
				else L10n.text("Text.590e5be43f6b"),
			UDim2.fromOffset(w - 150, 88),
			UDim2.fromOffset(136, 48),
			function()
				if ready then
					request("DailyClaim", daily.Day .. "|" .. task.Id)
				end
			end,
			not ready
		)
		button.Name, button.Active, button.Selectable = "ClaimDaily_" .. task.Id, ready, ready
	end
	local bonus = daily.Bonus
	if bonus then
		local card = Card.create(
			scroll,
			UDim2.fromOffset(0, #daily.Tasks * 158),
			UDim2.fromOffset(width - 10, 146)
		)
		card.Name = "DailyBonus"
		E.label(
			card,
			L10n.text("Text.45547f050bc9"),
			14,
			8,
			width - 38,
			28,
			20,
			Theme.Colors.Ink,
			Theme.Fonts.Strong
		)
		E.label(
			card,
			if bonus.Legacy then L10n.text("Text.681683584f1f") else L10n.text("Text.a19510e6a340"),
			14,
			40,
			width - 38,
			44,
			15,
			Theme.Colors.Muted
		)
		E.label(
			card,
			bonus.Progress .. "/3" .. (if bonus.Claimed then L10n.text("Text.de44d4a7eee5") else ""),
			14,
			89,
			width - 38,
			20,
			16,
			Theme.Colors.Success,
			Theme.Fonts.Strong
		)
		E.label(card, rewardText(bonus.Reward), 14, 112, width - 38, 24, 14, Theme.Colors.Muted)
	end
end
return Screen
