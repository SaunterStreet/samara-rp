--!strict
local Shared = game.ReplicatedStorage.Shared
local L = require(Shared.localization.Text)
local Locale = require(Shared.localization.LocaleKeys)
local Road = require(Shared.localization.RoadOrderText)
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)

local apps = {
	{ "Wallet", "Text.8e320ddc2e9f", "Wallet" },
	{ "Documents", "Text.dc9694fc6c53", "Passport" },
	{ "Fines", Road.Fines, "Impound" },
	{ "MyTransport", "Text.d639e242fb78", "Car" },
	{ "PhoneQuests", "Text.b28d41babdfd", "Quest" },
	{ "Daily", "Today.Title", "Star" },
	{ "CityMap", "Text.2751c9100018", "Map" },
	{ "PhoneJobs", "Text.3e8ede821895", "Work" },
	{ "PhoneTaxi", "Text.d9368186be17", "Taxi" },
	{ "PhoneTransit", "Text.5437be7d5c29", "Bus" },
	{ "Messages", "PX.Messages", "Messages" },
	{ "Friends", "PX.Friends", "Friends" },
	{ "AudioSettings", Locale.Preferences, "Settings" },
	{ "Events", "PX.Events", "Calendar" },
	{ "Factions", "Faction.Title", "Work" },
	{ "Business", "Business.App", "Wallet" },
	{ "Photo", "Photo.Camera", "Camera" },
	{ "WeeklyRanks", "Weekly.App", "Standings" },
	{ "TripThanks", "Text.c0227af1637c", "Check" },
}
-- App glyphs share a 28-pixel drawing grid and stay legible offline.
local function mark(parent: Instance, kind: string, x: number)
	local badge = E.frame(parent, "Icon_" .. kind, UDim2.fromOffset(x, 4), UDim2.fromOffset(34, 34))
	local hue = if kind == "Wallet" or kind == "Star"
		then Theme.Colors.Warning
		elseif kind == "Car" or kind == "Bus" or kind == "Taxi" then Color3.fromHex("45B4FF")
		elseif kind == "Passport" or kind == "Calendar" or kind == "Work" then Color3.fromHex(
			"B28CFF"
		)
		elseif kind == "Impound" then Theme.Colors.Danger
		else Theme.Colors.AccentEdge
	-- Dark tile tinted by the app colour; the glyph keeps the full colour.
	badge.BackgroundTransparency, badge.BackgroundColor3 = 0, hue:Lerp(Theme.Colors.Raised, 0.8)
	E.corner(badge, 11)
	local function rect(a: number, b: number, w: number, h: number, round: number, cut: boolean?)
		local f = E.frame(
			badge,
			"Glyph",
			UDim2.fromOffset(a + 3, b + 3),
			UDim2.fromOffset(w, h),
			if cut then badge.BackgroundColor3 else hue
		)
		E.corner(f, round)
	end
	local function line(x1: number, y1: number, x2: number, y2: number)
		local v = Vector2.new(x2 - x1, y2 - y1)
		local f = E.frame(
			badge,
			"Stroke",
			UDim2.fromOffset((x1 + x2) / 2 + 3, (y1 + y2) / 2 + 3),
			UDim2.fromOffset(v.Magnitude + 2, 2.5),
			hue
		)
		f.AnchorPoint, f.Rotation = Vector2.new(0.5, 0.5), math.deg(math.atan2(v.Y, v.X))
		E.corner(f, 2)
	end
	if kind == "Camera" then
		rect(2, 8, 24, 16, 3)
		rect(7, 5, 9, 5, 2)
		rect(9, 10, 10, 10, 5, true)
		rect(12, 13, 4, 4, 2)
		rect(21, 10, 3, 2, 1, true)
	elseif kind == "Standings" then
		rect(3, 14, 6, 10, 1)
		rect(11, 5, 6, 19, 1)
		rect(19, 17, 6, 7, 1)
	elseif kind == "Wallet" then
		rect(2, 6, 24, 17, 4)
		rect(16, 11, 10, 7, 2, true)
		rect(18, 13, 3, 3, 2)
	elseif kind == "Passport" then
		rect(4, 2, 20, 24, 3)
		rect(10, 6, 8, 8, 4, true)
		rect(8, 17, 12, 2, 1, true)
		rect(10, 21, 8, 1, 1, true)
	elseif kind == "Impound" then
		line(14, 3, 26, 23)
		line(26, 23, 2, 23)
		line(2, 23, 14, 3)
		rect(13, 10, 2, 7, 1)
		rect(13, 19, 2, 2, 1)
	elseif kind == "Car" or kind == "Taxi" or kind == "Bus" then
		local bus = kind == "Bus"
		rect(2, if bus then 4 else 12, 24, if bus then 17 else 8, 3)
		if bus then
			for i = 0, 2 do
				rect(5 + i * 7, 7, 5, 5, 1, true)
			end
		else
			line(5, 13, 9, 7)
			line(9, 7, 19, 7)
			line(19, 7, 24, 13)
			if kind == "Taxi" then
				rect(11, 3, 7, 3, 1)
			end
		end
		rect(5, 18, 6, 6, 3)
		rect(18, 18, 6, 6, 3)
	elseif kind == "Quest" then
		line(6, 3, 6, 25)
		rect(7, 4, 17, 10, 2)
		rect(9, 14, 10, 2, 1)
	elseif kind == "Star" then
		local star = {
			{ 14, 2 },
			{ 17, 10 },
			{ 26, 10 },
			{ 19, 16 },
			{ 22, 25 },
			{ 14, 20 },
			{ 6, 25 },
			{
				9,
				16,
			},
			{
				2,
				10,
			},
			{
				11,
				10,
			},
		}
		for i, a in star do
			local b = star[i % #star + 1]
			line(a[1], a[2], b[1], b[2])
		end
	elseif kind == "Map" then
		line(3, 6, 10, 3)
		line(10, 3, 18, 7)
		line(18, 7, 25, 3)
		line(3, 6, 3, 24)
		line(3, 24, 10, 21)
		line(10, 21, 18, 25)
		line(18, 25, 25, 21)
		line(25, 21, 25, 3)
		line(10, 3, 10, 21)
		line(18, 7, 18, 25)
	elseif kind == "Work" then
		rect(8, 3, 12, 8, 3)
		rect(11, 5, 6, 4, 1, true)
		rect(2, 8, 24, 15, 3)
		rect(4, 13, 20, 2, 1, true)
		rect(12, 13, 4, 5, 1, true)
	elseif kind == "Messages" then
		rect(2, 4, 24, 16, 6)
		line(6, 18, 5, 24)
		line(5, 24, 13, 18)
		for i = 0, 2 do
			rect(7 + i * 5, 11, 2, 2, 1, true)
		end
	elseif kind == "Friends" then
		rect(4, 3, 9, 9, 5)
		rect(15, 6, 7, 7, 4)
		rect(1, 14, 15, 10, 5)
		rect(17, 15, 10, 8, 4)
	elseif kind == "Calendar" then
		rect(3, 6, 22, 19, 3)
		rect(6, 12, 16, 10, 1, true)
		rect(7, 2, 3, 7, 2)
		rect(18, 2, 3, 7, 2)
		rect(9, 15, 3, 3, 1)
		rect(15, 15, 3, 3, 1)
	elseif kind == "Settings" then
		for i = 0, 2 do
			rect(2, 5 + i * 8, 24, 2, 1)
			rect(5 + (i * 8) % 15, 2 + i * 8, 5, 8, 2)
		end
	else
		line(4, 15, 11, 22)
		line(11, 22, 25, 5)
	end
end
local Phone = {}
function Phone.header(shell: Frame, width: number)
	local clock = E.label(shell, "", width - 160, 8, 46, 42, 14, Theme.Colors.Muted)
	clock.Name, clock.TextXAlignment = "HandsetTime", Enum.TextXAlignment.Right
	local function setTime()
		clock.Text = string.sub(game.Lighting.TimeOfDay, 1, 5)
	end
	setTime()
	local listener = game.Lighting:GetPropertyChangedSignal("ClockTime"):Connect(setTime)
	clock.Destroying:Once(function()
		listener:Disconnect()
	end)
	local battery =
		E.frame(shell, "Battery", UDim2.fromOffset(width - 107, 23), UDim2.fromOffset(21, 11))
	E.corner(battery, 3)
	E.stroke(battery, Theme.Colors.Muted, 1)
	E.frame(
		battery,
		"Charge",
		UDim2.fromOffset(2, 2),
		UDim2.fromOffset(14, 7),
		Theme.Colors.AccentEdge
	)
	E.frame(battery, "Contact", UDim2.fromOffset(22, 3), UDim2.fromOffset(2, 5), Theme.Colors.Muted)
end
function Phone.render(
	body: Instance,
	w: number,
	h: number,
	activate: (string) -> (),
	unlocked: boolean?,
	parcelReady: boolean?
)
	local gap = 4
	local cellW = math.floor((w - 6 - 3 * gap) / 4)
	local cellH = math.clamp(math.floor((h - 2 * gap) / 3), 54, 96)
	local stride = cellH + gap
	local grid = Instance.new("ScrollingFrame")
	grid.Name, grid.Size = "PhoneApps", UDim2.fromScale(1, 1)
	grid.BackgroundTransparency, grid.BorderSizePixel, grid.ScrollBarThickness = 1, 0, 3
	grid.ScrollingDirection = Enum.ScrollingDirection.Y
	grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#apps / 4) * stride - gap)
	grid.Parent = body
	local manual = game.ReplicatedStorage:GetAttribute("HandBuiltMode") == true
	local i = 0
	for _, app in apps do
		if
			(app[1] == "Daily" and not unlocked)
			or (not manual and (app[1] == "Factions" or app[1] == "Business" or app[1] == "Photo"))
		then
			continue
		end
		i += 1
		local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
		local button = Button.create(
			grid,
			L.text(app[2]),
			UDim2.fromOffset(col * (cellW + gap), row * stride),
			UDim2.fromOffset(cellW, cellH),
			function()
				activate(app[1])
			end,
			true
		)
		button.Name, button.TextSize, button.BackgroundColor3 = app[1], 14, Theme.Colors.Canvas
		local tileStroke = button.Face:FindFirstChildOfClass("UIStroke")
		if tileStroke then
			tileStroke.Enabled = false
		end
		local tileSheen = button.Face:FindFirstChildOfClass("UIGradient")
		if tileSheen then
			tileSheen:Destroy()
		end
		mark(button.Face, app[3], math.floor((cellW - 34) / 2))
		local badge = button.Face:FindFirstChild("Icon_" .. app[3]) :: Frame
		if app[1] == "Daily" and parcelReady then
			local dot = E.frame(
				button.Face,
				"NewParcel",
				UDim2.new(1, -18, 0, 6),
				UDim2.fromOffset(12, 12),
				Theme.Colors.Warning
			)
			E.corner(dot, 6)
		end
		local scale = Instance.new("UIScale")
		scale.Scale = if cellH < 72 then 0.72 elseif cellH >= 90 then 1.35 else 1
		scale.Parent = badge
		local edge = math.round(34 * scale.Scale)
		local iconY = math.max(2, math.floor((cellH - edge - 29) / 2))
		badge.Position = UDim2.fromOffset(math.floor((cellW - edge) / 2), iconY)
		local caption = button.Face.Caption
		caption.Position = UDim2.fromOffset(2, iconY + edge)
		caption.Size = UDim2.new(1, -4, 1, -(iconY + edge + 1))
		caption.TextScaled = true
		local limits = Instance.new("UITextSizeConstraint")
		limits.MinTextSize, limits.MaxTextSize, limits.Parent = 10, 14, caption
		caption.TextColor3 = Theme.Colors.HUDMuted
	end
end
return Phone
