--!strict
-- Run in the local test client. Building the real screen also runs Button's touch-size guard.
local player = game:GetService("Players").LocalPlayer
local screen = require(player.PlayerScripts.Client.game.TodayScreen)
local minimum = require(player.PlayerScripts.Client.ui.Theme).Touch.Minimum
local function ignore() end
local profile = {
	DailyQuests = {
		Today = {
			Ready = true,
			Slot = 1,
			Cycle = 1,
			Amounts = { 200, 250, 300, 350, 400, 450, 0 },
			Marks = { FirstWage = true },
			MarkCount = 1,
			Editions = 0,
		},
	},
	Postcards = { Count = 0 },
	PostGift = { Ready = true, NextAt = 0 },
}
local checked = 0
for _, size in { Vector2.new(315, 215), Vector2.new(905, 420) } do
	for _, page in { "LoginGift", "Daily", "TodayBadges" } do
		local parent = Instance.new("Frame")
		screen.render(page, parent, size.X, size.Y, profile, ignore, ignore, ignore, ignore)
		local first = parent:FindFirstChild(
			if page == "TodayBadges" then "Badge_FirstWage" else "ClaimLoginGift",
			true
		)
		assert(
			first and first:IsA("TextButton") and first.Size.Y.Offset >= minimum,
			"primary touch target available"
		)
		for _, v in parent:GetDescendants() do
			if v:IsA("TextButton") then
				assert(v.Size.Y.Offset >= minimum, "all daily buttons meet touch minimum")
				checked += 1
			end
		end
		parent:Destroy()
	end
end
return { controls = checked, layouts = 6 }
