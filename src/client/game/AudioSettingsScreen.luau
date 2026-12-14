--!strict
local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Input = game:GetService("UserInputService")
local Mix = require(game:GetService("ReplicatedStorage").Shared.audio.MixSettings)
local Feedback = require(script.Parent.Parent.ui.SoundFeedback)
local Theme = require(script.Parent.Parent.ui.Theme)
local E = require(script.Parent.Parent.ui.Elements)
local LocaleKeys = require(game:GetService("ReplicatedStorage").Shared.localization.LocaleKeys)
local Language = require(script.Parent.Parent.localization.Preferences)
local Screen = {}
local names = {
	Master = "Text.406cb89b031f",
	Ambient = "Text.0f958e7bd79d",
	Vehicles = "Text.20f9adf72966",
	World = "Text.cfff9e963305",
	UI = "Text.517c6d91fcdb",
	Notifications = "Text.d4baf8f6b173",
}

function Screen.render(
	parent: Frame,
	w: number,
	h: number,
	prefs: any,
	control: any,
	back: () -> ()
)
	local list = Instance.new("ScrollingFrame")
	list.Name, list.Size, list.CanvasSize =
		"VolumeSliders", UDim2.fromOffset(w, h - 58), UDim2.fromOffset(0, (#Mix.groups + 2) * 58)
	list.ScrollingDirection, list.ScrollBarThickness = Enum.ScrollingDirection.Y, 5
	list.BackgroundTransparency, list.BorderSizePixel, list.Parent = 1, 0, parent
	local buttonW = math.min(85, math.floor(w * 0.25))
	E.label(
		list,
		L10n.text(LocaleKeys.Language),
		0,
		0,
		w - 2 * buttonW - 12,
		48,
		16,
		Theme.Colors.Ink,
		Theme.Fonts.Strong
	)
	for i, code in { "ru", "en" } do
		local caption = (
			if code == "ru" then utf8.char(0x1F1F7, 0x1F1FA) else utf8.char(0x1F1EC, 0x1F1E7)
		)
			.. " "
			.. string.upper(code)
		local b = control(
			list,
			"Language" .. string.upper(code),
			caption,
			w - (3 - i) * buttonW,
			0,
			buttonW - 4,
			function()
				Language.select(code)
			end,
			L10n.locale() ~= code
		)
		b:SetAttribute("LocalizationVerbatim", true)
	end
	control(
		list,
		"NameSettings",
		L10n.text("PX.NameSettings"),
		0,
		(#Mix.groups + 1) * 58,
		w - 6,
		function()
			local gui = game.Players.LocalPlayer.PlayerGui
			require(game.ReplicatedStorage.Shared.civic.PhoneActions).open(gui, "NameSettings")
		end,
		true
	)
	local focus: InputObject? = nil
	local selected: any = nil
	local function setAt(x: number)
		local row = selected
		if not row then
			return
		end
		local n = math.clamp(
			math.round(
				(x - row.track.AbsolutePosition.X) / math.max(1, row.track.AbsoluteSize.X) * 100
			),
			0,
			100
		)
		prefs.preview(row.key, n)
		row.fill.Size, row.value.Text = UDim2.fromScale(n / 100, 1), tostring(n) .. "%"
	end
	local function finish()
		if not focus then
			return
		end
		focus, selected = nil, nil
		list.ScrollingEnabled = true
		prefs.commit()
	end
	local x = math.min(165, math.floor(w * 0.33))
	for i, key in Mix.groups do
		local y = i * 58
		E.label(
			list,
			L10n.text(names[key]),
			0,
			y,
			x - 6,
			48,
			16,
			Theme.Colors.Ink,
			Theme.Fonts.Strong
		)
		local percent =
			E.label(list, "", w - 65, y, 56, 48, 15, Theme.Colors.Ink, Theme.Fonts.Numbers)
		percent.TextXAlignment = Enum.TextXAlignment.Right
		local hit = Instance.new("TextButton")
		hit.Name, hit.Text, hit.BackgroundTransparency = "Volume_" .. key, "", 1
		hit.AutoButtonColor = false
		hit:SetAttribute("SilentTap", true)
		hit.Position, hit.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w - x - 69, 48)
		hit.Parent = list
		local track = E.frame(
			hit,
			"Track",
			UDim2.new(0, 9, 0.5, -4),
			UDim2.new(1, -18, 0, 8),
			Theme.Colors.Border
		)
		E.corner(track, 8)
		local n = prefs.value()[key]
		local fill = E.frame(
			track,
			"Volume",
			UDim2.fromScale(0, 0),
			UDim2.fromScale(n / 100, 1),
			Theme.Colors.Accent
		)
		E.corner(fill, 8)
		local thumb = E.frame(
			fill,
			"Thumb",
			UDim2.new(1, -9, 0.5, -9),
			UDim2.fromOffset(18, 18),
			Theme.Colors.AccentEdge
		)
		E.corner(thumb, 9)
		percent.Text = tostring(n) .. "%"
		local row = { key = key, track = track, fill = fill, value = percent }
		hit.InputBegan:Connect(function(input)
			if
				focus
				or (
					input.UserInputType ~= Enum.UserInputType.Touch
					and input.UserInputType ~= Enum.UserInputType.MouseButton1
				)
			then
				return
			end
			focus, selected = input, row
			list.ScrollingEnabled = false
			setAt(input.Position.X)
		end)
	end
	local move = Input.InputChanged:Connect(function(input)
		if
			focus
			and (
				input == focus
				or focus.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseMovement
			)
		then
			setAt(input.Position.X)
		end
	end)
	local release = Input.InputEnded:Connect(function(input)
		if
			input == focus
			or focus
				and input.UserInputType == Enum.UserInputType.MouseButton1
				and focus.UserInputType == input.UserInputType
		then
			setAt(input.Position.X)
			finish()
		end
	end)
	local blur = Input.WindowFocusReleased:Connect(finish)
	parent.Destroying:Once(function()
		finish()
		move:Disconnect()
		release:Disconnect()
		blur:Disconnect()
	end)
	local function caption(): string
		return if prefs.value().Muted
			then L10n.text("Text.aa1a4d976ea3")
			else L10n.text("Text.b50aa55c0b78")
	end
	local mute: TextButton
	mute = control(parent, "MuteAudio", caption(), 0, h - 48, math.floor(w * 0.53), function()
		prefs.preview("Muted", not prefs.value().Muted)
		prefs.commit()
		mute.Text = caption()
		Feedback.play("UIToggle")
	end)
	mute:SetAttribute("SilentTap", true)
	control(
		parent,
		"BackToPhone",
		L10n.text("Text.825185177f8c"),
		math.floor(w * 0.55),
		h - 48,
		math.floor(w * 0.45),
		back,
		true
	)
end
return Screen
