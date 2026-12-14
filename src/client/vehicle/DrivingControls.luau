--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local UI = script.Parent.Parent.ui
local E, Button, Icon, Theme =
	require(UI.Elements), require(UI.Button), require(UI.HUDIcons), require(UI.Theme)
local ModalState = require(UI.ModalState)
local Layout = require(UI.HUDLayout)
local Controls = {}
function Controls.create(dispatch: any, suspend: any): any
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "DrivingControls", false, 24
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local canvas = E.frame(gui, "Controls", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	canvas.Visible = false
	local buttons = {}
	local held: { [InputObject]: string } = {}
	local pedalDrag = require(script.Parent.PedalDrag).create(dispatch)
	local car: Model? = nil
	local active = false
	local moreOpen = false
	local helped = false
	local helpUntil = 0
	local hint = E.label(
		canvas,
		L10n.text("Text.174dfe91c07b"),
		12,
		0,
		600,
		48,
		15,
		Theme.Colors.HUDText,
		Theme.Fonts.Strong
	)
	hint.Name = "DrivingKeys"
	hint.BackgroundColor3, hint.BackgroundTransparency = Theme.Colors.HUD, 0.08
	E.corner(hint, 16)
	local labels = {
		PrototypeExit = "Hud.Exit",
		PrototypeReset = "Hud.Reset",
		PrototypeLights = "Hud.Lights",
		PrototypeSignalLeft = "Hud.LeftSignal",
		PrototypeSignalRight = "Hud.RightSignal",
		PrototypeBelt = "Hud.Belt",
		PrototypeHorn = "Hud.Horn",
	}
	local more = Button.create(canvas, "", UDim2.new(), UDim2.fromOffset(48, 48), nil, true)
	more.Name, more.BackgroundColor3 = "MoreControls", Theme.Colors.HUD
	Icon.create(more.Face, "More", 12, 12, 24)
	local popup =
		E.frame(canvas, "VehicleMenu", UDim2.new(), UDim2.fromOffset(286, 150), Theme.Colors.HUD)
	popup.Visible = false
	E.corner(popup, 10)
	local function toggleMore(show: boolean)
		moreOpen = show
		popup.Visible = show
		player.PlayerGui:SetAttribute("VehicleMenuOpen", show)
	end
	more.Activated:Connect(function()
		toggleMore(not moreOpen)
	end)
	local function make(
		parent: Instance,
		name: string,
		icon: string,
		w: number,
		h: number,
		hold: boolean?,
		caption: boolean?
	)
		local b = Button.create(parent, "", UDim2.new(), UDim2.fromOffset(w, h), nil, true)
		b.Name, b.BackgroundColor3 = name, Theme.Colors.HUD
		b.Face.BackgroundTransparency = Theme.Glass.HUD
		local pedal = name == "PrototypeAccelerate" or name == "PrototypeBrake"
		local extent = if pedal then 20 elseif hold then 24 else 19
		local isExit = name == "PrototypeExit"
		local on = name == "PrototypeAccelerate"
		if on then
			b.BackgroundColor3 = Theme.Colors.HUDAccessory
		end
		local drawing = Icon.create(
			b.Face,
			icon,
			if caption and not isExit then 8 else (w - extent) / 2,
			if isExit or pedal then 5 else (h - extent) / 2,
			extent,
			if on then Theme.Colors.HUD else Theme.Colors.HUDText
		)
		drawing.Name = "ControlIcon"
		if pedal then
			local label = E.label(
				b.Face,
				"",
				0,
				25,
				w,
				24,
				14,
				if on then Theme.Colors.HUD else Theme.Colors.HUDText,
				Theme.Fonts.Strong
			)
			label.Name = "PedalLabel"
			label.TextXAlignment = Enum.TextXAlignment.Center
		end
		if caption then
			local x = if isExit then 1 else 32
			local text = E.label(
				b.Face,
				"",
				x,
				if isExit then 23 else 0,
				w - x - 2,
				if isExit then 22 else h,
				14,
				Theme.Colors.HUDText,
				Theme.Fonts.Strong
			)
			text.Name = "ActionLabel"
			if isExit then
				text.TextXAlignment = Enum.TextXAlignment.Center
			end
		end
		if hold then
			b.InputBegan:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				then
					if pedal then
						local steering = false
						for _, original in held do
							if original == "PrototypeLeft" or original == "PrototypeRight" then
								steering = true
								break
							end
						end
						if not steering then
							pedalDrag.begin(input, drawing)
						end
					else
						pedalDrag.finish(nil)
					end
					held[input] = name
					dispatch(name, Enum.UserInputState.Begin, input)
				end
			end)
		else
			b.Activated:Connect(function()
				toggleMore(false)
				dispatch(name, Enum.UserInputState.Begin, { KeyCode = Enum.KeyCode.None })
			end)
		end
		buttons[name] = b
	end
	make(canvas, "PrototypeAccelerate", "Player", 52, 54, true)
	make(canvas, "PrototypeBrake", "Player", 52, 54, true)
	make(canvas, "PrototypeLeft", "Left", 50, 54, true)
	make(canvas, "PrototypeRight", "Right", 50, 54, true)
	make(canvas, "PrototypeExit", "Exit", 56, 48, false, true)
	buttons.PrototypeBrake.Face.ControlIcon.Rotation = 180
	local extras = {
		"PrototypeHorn",
		"PrototypeLights",
		"PrototypeSignalLeft",
		"PrototypeSignalRight",
		"PrototypeBelt",
		"PrototypeReset",
	}
	local icons = { "Horn", "Lights", "Left", "Right", "Belt", "Reset" }
	for i, name in extras do
		make(popup, name, icons[i], 138, 48, false, true)
		buttons[name].Position =
			UDim2.fromOffset(3 + (i - 1) % 2 * 142, 2 + math.floor((i - 1) / 2) * 49)
	end
	local moved = Input.TouchMoved:Connect(pedalDrag.move)
	local ended = Input.InputEnded:Connect(function(input)
		pedalDrag.finish(input)
		local name = held[input]
		if name then
			held[input] = nil
			dispatch(name, Enum.UserInputState.End, input)
		end
	end)
	local function release()
		pedalDrag.finish(nil)
		for input, name in held do
			dispatch(name, Enum.UserInputState.Cancel, input)
		end
		table.clear(held)
	end
	local unfocused = Input.WindowFocusReleased:Connect(release)
	local savedTouch: { [GuiObject]: boolean } = {}
	local function touchVisibility(driving: boolean)
		local tg = player.PlayerGui:FindFirstChild("TouchGui")
		local frame = tg and tg:FindFirstChild("TouchControlFrame")
		if frame and frame:IsA("GuiObject") then
			if driving then
				if savedTouch[frame] == nil then
					savedTouch[frame] = frame.Visible
				end
				frame.Visible = false
			elseif savedTouch[frame] ~= nil then
				frame.Visible = savedTouch[frame]
				savedTouch[frame] = nil
			end
		end
	end
	local lastHidden = false
	local accumulator = 0
	local heartbeat = Run.Heartbeat:Connect(function(dt)
		accumulator += dt
		if accumulator < 0.1 then
			return
		end
		accumulator = 0
		local hidden = ModalState.blocked(player.PlayerGui)
			or player.PlayerGui:GetAttribute("HudMenuOpen") == true
		touchVisibility(active or hidden)
		canvas.Visible = active and not hidden
		if hidden then
			toggleMore(false)
			release()
			if not lastHidden then
				suspend()
			end
		end
		lastHidden = hidden == true
		local touch = Input.TouchEnabled
		local w, h = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		local l = Layout.measure(w, h, touch)
		for _, name in
			{ "PrototypeAccelerate", "PrototypeBrake", "PrototypeLeft", "PrototypeRight" }
		do
			buttons[name].Visible = touch
		end
		buttons.PrototypeAccelerate.Position = UDim2.fromOffset(l.accelX, l.pedalY)
		buttons.PrototypeBrake.Position = UDim2.fromOffset(l.brakeX, l.pedalY)
		buttons.PrototypeLeft.Position = UDim2.fromOffset(l.margin, l.pedalY)
		buttons.PrototypeRight.Position = UDim2.fromOffset(l.margin + 56, l.pedalY)
		buttons.PrototypeExit.Position = UDim2.fromOffset(l.exitX, l.pedalY)
		buttons.PrototypeExit.Size = UDim2.fromOffset(l.exitW, 48)
		more.Position = UDim2.fromOffset(l.moreX, l.pedalY)
		popup.Position = UDim2.fromOffset(w - l.margin - 286, math.max(0, l.pedalY - 156))
		buttons.PrototypeAccelerate.Face.PedalLabel.Text = L10n.text("Text.d7ed7d4e0db9")
		buttons.PrototypeBrake.Face.PedalLabel.Text = L10n.text("Text.5ef29cf92a98")
		hint.Text = L10n.text("Text.174dfe91c07b")
		hint.Visible = not touch and not moreOpen and os.clock() < helpUntil
		local helpWidth = math.min(600, math.max(160, w - 40))
		local helpHeight = if w < 700 then 66 else 48
		hint.Size = UDim2.fromOffset(helpWidth, helpHeight)
		hint.Position =
			UDim2.fromOffset((w - helpWidth) / 2, h - helpHeight - (if w < 850 then 86 else 14))
		for name, key in labels do
			buttons[name].Face.ActionLabel.Text = L10n.text(key)
		end
		if car then
			local unbelt = car:GetAttribute("BeltRequired") and not car:GetAttribute("BeltOn")
			buttons.PrototypeBelt.BackgroundColor3 = if unbelt
				then Theme.Colors.Danger
				else if car:GetAttribute("BeltOn")
					then Theme.Colors.ButtonAccent
					else Theme.Colors.HUD
			buttons.PrototypeLights.BackgroundColor3 = if car:GetAttribute("LightsOn")
				then Theme.Colors.ButtonAccent
				else Theme.Colors.HUD
			local signal = car:GetAttribute("TurnSignal")
			buttons.PrototypeSignalLeft.BackgroundColor3 = if signal == -1
					and car:GetAttribute("IndicatorLit")
				then Theme.Colors.ButtonAccent
				else Theme.Colors.HUD
			buttons.PrototypeSignalRight.BackgroundColor3 = if signal == 1
					and car:GetAttribute("IndicatorLit")
				then Theme.Colors.ButtonAccent
				else Theme.Colors.HUD
		end
	end)
	local api = {}
	function api.seated(enabled: boolean, model: Model?)
		release()
		toggleMore(false)
		active, car = enabled, model
		touchVisibility(active)
		if active and not helped and not Input.TouchEnabled then
			helped = true
			helpUntil = os.clock() + 10
		end
	end
	local closed = false
	function api.destroy()
		if closed then
			return
		end
		closed = true
		toggleMore(false)
		release()
		active = false
		touchVisibility(false)
		heartbeat:Disconnect()
		ended:Disconnect()
		moved:Disconnect()
		unfocused:Disconnect()
		gui:Destroy()
	end
	gui.Destroying:Once(api.destroy)
	return api
end
return Controls
