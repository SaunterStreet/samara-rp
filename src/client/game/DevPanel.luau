--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- DEV UI appears only after the server replicates permission.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local DevPanel = {}
local UI = script.Parent.Parent.ui
local Modal, Button, E, Theme =
	require(UI.Modal), require(UI.Button), require(UI.Elements), require(UI.Theme)

function DevPanel.start()
	if not game:GetService("RunService"):IsStudio() then
		return
	end
	if game.GameId ~= 0 and game.GameId ~= 10773543077 then
		return
	end
	while Players.LocalPlayer:GetAttribute("DevAllowed") == nil do
		Players.LocalPlayer:GetAttributeChangedSignal("DevAllowed"):Wait()
	end
	if Players.LocalPlayer:GetAttribute("DevAllowed") ~= true then
		return
	end
	local remote = ReplicatedStorage:WaitForChild("DevAction", 30) :: RemoteEvent?
	if not remote then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "DevPanel", false, 200
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local toggle = Instance.new("TextButton")
	toggle.Name, toggle.Text, toggle.TextSize = "Toggle", "DEV", 14
	toggle.Size, toggle.Position = UDim2.fromOffset(180, 44), UDim2.new(1, -190, 0, 166)
	toggle.Visible = false
	toggle.BackgroundColor3, toggle.TextColor3 = Color3.fromRGB(120, 40, 40), Color3.new(1, 1, 1)
	toggle.Parent = gui
	-- Keep the close control above the scrolling command list on short screens.
	toggle.ZIndex = 2

	local frame = Instance.new("ScrollingFrame")
	frame.Name, frame.Visible = "Frame", false
	frame.Size, frame.Position = UDim2.fromOffset(250, 420), UDim2.new(1, -258, 0.5, -210)
	frame.BackgroundColor3, frame.BackgroundTransparency = Color3.fromRGB(25, 30, 32), 0.1
	local pg = Players.LocalPlayer.PlayerGui
	local function toggleVisibility()
		local margin = if gui.AbsoluteSize.X < 600 then 8 else 10
		toggle.Visible = frame.Visible or (pg:GetAttribute("HudMenuOpen") == true)
		toggle.Position = if frame.Visible
			then UDim2.fromOffset(margin, margin)
			else UDim2.new(1, -margin - 180 - 60, 0, margin + 48 + 6)
		toggle.Size = UDim2.fromOffset(52, 44)
	end
	pg:GetAttributeChangedSignal("HudMenuOpen"):Connect(toggleVisibility)
	frame:GetPropertyChangedSignal("Visible"):Connect(toggleVisibility)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(toggleVisibility)
	toggleVisibility()
	frame.CanvasSize, frame.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
	frame.ScrollBarThickness = 6
	frame.Parent = gui
	local function fitPanel()
		local height = math.min(420, math.max(120, gui.AbsoluteSize.Y - 24))
		frame.Size = UDim2.fromOffset(250, height)
		frame.Position = UDim2.new(1, -258, 0.5, -height / 2)
	end
	fitPanel()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitPanel)
	local layout = Instance.new("UIListLayout")
	layout.Padding, layout.Parent = UDim.new(0, 3), frame

	local function button(text: string, callback: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Text, b.TextSize, b.Size = text, 14, UDim2.new(1, -8, 0, 44)
		b.BackgroundColor3, b.TextColor3 = Color3.fromRGB(55, 70, 72), Color3.new(1, 1, 1)
		b.FontFace, b.TextWrapped = Theme.Fonts.Body, true
		b.Activated:Connect(callback)
		b.Parent = frame
		return b
	end
	local function label(text: string): TextLabel
		local l = Instance.new("TextLabel")
		l.Text, l.TextSize, l.Size = text, 14, UDim2.new(1, -8, 0, 24)
		l.BackgroundTransparency, l.TextColor3 = 1, Color3.fromRGB(240, 190, 120)
		l.Parent = frame
		return l
	end
	local status = label("DEV · Studio / TEST")
	local confirmation: Frame? = nil
	local pendingId: string? = nil
	local detail: TextLabel? = nil
	local confirmButton: TextButton? = nil
	local profileButtonsAdded = false
	local function closeConfirmation()
		if confirmation then
			confirmation:Destroy()
		end
		confirmation, detail, confirmButton, pendingId = nil, nil, nil, nil
	end
	local function confirmProfile(restore: boolean)
		if confirmation then
			return
		end
		local w = math.min(480, gui.AbsoluteSize.X - 24)
		local card, overlay = Modal.create(gui, Vector2.new(w, 292), closeConfirmation)
		confirmation = overlay
		overlay.Name, overlay.Active = "ProfileConfirmation", true
		E.label(
			card,
			if restore then L10n.text("Text.18278e3d5f9a") else L10n.text("Text.5b76cd721b42"),
			20,
			20,
			w - 90,
			56,
			25,
			Theme.Colors.Ink,
			Theme.Fonts.Heading
		)
		detail = E.label(
			card,
			if restore then L10n.text("Text.2daeb0d926b2") else L10n.text("Text.e2978fd7e26c"),
			20,
			90,
			w - 40,
			94,
			18,
			Theme.Colors.Ink
		)
		local id = HttpService:GenerateGUID(false)
		confirmButton = Button.create(
			card,
			if restore then L10n.text("Text.76f55a988f8a") else L10n.text("Text.407f871778d3"),
			UDim2.fromOffset(20, 216),
			UDim2.fromOffset((w - 48) / 2, 52),
			function()
				if pendingId then
					return
				end
				pendingId = id
				if detail then
					detail.Text = L10n.text("Text.f90174808b55")
				end
				if confirmButton then
					confirmButton.Active = false
				end
				remote:FireServer(if restore then "RestoreProfile" else "ResetProfile", nil, id)
			end
		)
		confirmButton.Name = "ConfirmProfileChange"
		local cancel = Button.create(
			card,
			L10n.text("Text.8fbe9b75cbdf"),
			UDim2.fromOffset(28 + (w - 48) / 2, 216),
			UDim2.fromOffset((w - 48) / 2, 52),
			function()
				if not pendingId then
					closeConfirmation()
				end
			end,
			true
		)
		cancel.Name = "CancelProfileChange"
	end

	local roadKeys = require(ReplicatedStorage.Shared.localization.RoadOrderText)
	local gameAction = ReplicatedStorage:WaitForChild("GameAction") :: RemoteEvent
	label(L10n.text(roadKeys.AlertTitle))
	for level = 1, 4 do
		button(L10n.format(roadKeys.DevLevel, { level = level }), function()
			gameAction:FireServer("RoadDevLevel", tostring(level))
		end).Name = "RoadLevel"
			.. level
	end
	button(L10n.text(roadKeys.DevRelease), function()
		gameAction:FireServer("RoadDevRelease")
	end).Name =
		"RoadRelease"
	button(L10n.text("Text.11c9055f892c"), function()
		remote:FireServer("FlipPersonal")
	end)
	label(L10n.text("Text.504b3ef771ca"))
	for _, level in { 1, 2, 3, 4, 5, 8, 10, 20, 30, 50 } do
		button(L10n.text("Text.929d8757b6d0") .. level, function()
			remote:FireServer("Level", level, HttpService:GenerateGUID(false))
		end)
	end
	label(L10n.text("Text.433270388b7e"))
	for _, amount in { 10, 100, 500 } do
		button("+" .. amount .. " XP", function()
			remote:FireServer("XP", amount, HttpService:GenerateGUID(false))
		end)
	end
	button(L10n.text("Text.67d51d1c96dd"), function()
		remote:FireServer("MigrateV3")
	end)
	label(L10n.text("Text.83ecbbd619f9"))
	for _, kind in
		{
			"Courier",
			"FactorySort",
			"FactoryPack",
			"construction",
			"postal",
			"mechanic",
			"CarCourier",
			"Sanitation",
			"Taxi",
			"Bus",
			"Tram",
			"Trolley",
		}
	do
		button(L10n.text("Text.d35c2e34ae60") .. kind, function()
			remote:FireServer("PayQuote", kind)
		end)
	end
	label(L10n.text("Text.524a57917a80"))
	button(L10n.text("Text.79ffd95390fd"), function()
		remote:FireServer("Money", 10000, HttpService:GenerateGUID(false))
	end)
	button(L10n.text("Text.901cf3dcf0ce"), function()
		remote:FireServer("Money", 100000, HttpService:GenerateGUID(false))
	end)
	label(L10n.text("Text.9e9b0121350a"))
	for _, grant in { "B", "Passport", "Bank", "Phone", "All", "Moped" } do
		button(L10n.text("Text.abe954e67e1a") .. grant, function()
			remote:FireServer("Grant", grant, HttpService:GenerateGUID(false))
		end)
	end
	label(L10n.text("Text.9f6558c272c8"))
	button(L10n.text("Text.7341aaa2735f"), function()
		remote:FireServer("EndShift")
	end)
	label(L10n.text("Text.2b8ec90ddb30"))
	local jobsAnchor = label(L10n.text("Text.4e400f443d30"))
	local stopsAnchor: TextLabel? = nil

	local remoteConnection = remote.OnClientEvent:Connect(
		function(kind: any, a: any, b: any, c: any)
			if kind == "Notice" and type(a) == "string" then
				status.Text = a
			elseif kind == "ProfileResult" and a == pendingId then
				status.Text = tostring(c)
				if b == true then
					closeConfirmation()
				else
					pendingId = nil
					if detail then
						detail.Text = tostring(c)
					end
					if confirmButton then
						confirmButton.Active = true
					end
				end
			elseif kind == "List" and type(a) == "table" and type(b) == "table" then
				if type(c) == "table" and c.ProfileTools == true and not profileButtonsAdded then
					profileButtonsAdded = true
					local reset = button(L10n.text("Text.b96c63b2167f"), function()
						confirmProfile(false)
					end)
					reset.Name, reset.LayoutOrder = "ResetMyProfile", -3
					local restore = button(L10n.text("Text.4876dc347fe9"), function()
						confirmProfile(true)
					end)
					restore.Name, restore.LayoutOrder = "RestoreMyProfile", -2
				end
				if stopsAnchor then
					return
				end
				jobsAnchor.Text = "—"
				for _, row in a do
					button("→ " .. row.Name, function()
						remote:FireServer("TeleportJob", row.Id)
					end)
				end
				stopsAnchor = label(L10n.text("Text.791024367df7"))
				for index, name in b do
					button("→ " .. name, function()
						remote:FireServer("TeleportStop", index)
					end)
				end
			end
		end
	)

	local function setOpen(open: boolean)
		frame.Visible = open
		if open then
			remote:FireServer("List")
		end
	end
	toggle.Activated:Connect(function()
		setOpen(not frame.Visible)
	end)
	local inputConnection = UserInputService.InputBegan:Connect(function(input, processed)
		if
			input.KeyCode == Enum.KeyCode.F8
			and not processed
			and not UserInputService:GetFocusedTextBox()
		then
			setOpen(not frame.Visible)
		end
	end)
	gui.Destroying:Connect(function()
		closeConfirmation()
		inputConnection:Disconnect()
		remoteConnection:Disconnect()
	end)
end

return DevPanel
