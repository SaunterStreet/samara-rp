--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Players = game:GetService("Players")
local Service = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local UI = script.Parent.Parent.ui
local Button = require(UI.Button)
local PromptLayout = require(UI.PromptLayout)
local Icon = require(UI.Icon)
local Info = require(game:GetService("ReplicatedStorage").Shared.world.MarkerInfo)
local ModalState = require(UI.ModalState)
local Context = game:GetService("ContextActionService")
local Replicated = game:GetService("ReplicatedStorage")
local Priority = require(Replicated.Shared.world.PromptPriority)
-- A legacy world-key code has no physical button on a Roblox gamepad.
local INACTIVE_KEY = Enum.KeyCode.World95
local Prompt = {}
function Prompt.start(): () -> ()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "InteractionPrompt", false, 30
	gui.Parent = player:WaitForChild("PlayerGui")
	local button = Button.create(gui, "", UDim2.new(0.5, -160, 1, -72), UDim2.fromOffset(320, 52))
	button.Name, button.Visible = "Interact", false
	local caption = button.Face.Caption
	PromptLayout.caption(caption)
	local glyph: Frame? = nil
	local kind: string? = nil
	local candidates: { [ProximityPrompt]: boolean } = {}
	local keys: {
		[ProximityPrompt]: {
			Clickable: boolean,
			Keyboard: Enum.KeyCode,
			Gamepad: Enum.KeyCode,
			Style: Enum.ProximityPromptStyle,
			Exclusivity: Enum.ProximityPromptExclusivity,
		},
	} =
		{}
	local selected: ProximityPrompt? = nil
	local holding: ProximityPrompt? = nil
	local connections: { RBXScriptConnection } = {}
	local wasEnabled = Service.Enabled
	local function bind(signal: RBXScriptSignal, fn: any)
		table.insert(connections, signal:Connect(fn))
	end
	local function release()
		if holding then
			holding:InputHoldEnd()
			holding = nil
		end
	end
	local function blocked(): boolean
		return ModalState.blocked(player.PlayerGui)
			or player.PlayerGui:GetAttribute("DrivingActive") == true
	end
	local function syncModal()
		Service.Enabled = wasEnabled and not blocked()
		if blocked() then
			button.Visible = false
			release()
		end
	end
	local modalAttributes = table.clone(ModalState.Attributes)
	table.insert(modalAttributes, "DrivingActive")
	for _, name in modalAttributes do
		bind(player.PlayerGui:GetAttributeChangedSignal(name), syncModal)
	end
	syncModal()
	local function customize(v: Instance)
		if v:IsA("ProximityPrompt") then
			if
				v:GetAttribute("InteriorDoor")
				or v:GetAttribute("CourierDelivery")
				or v:GetAttribute("LiveTransitBoard")
			then
				-- Portals do not require line of sight. Keep streamed doors as distance
				-- candidates so a hidden/off-screen billboard cannot strand a touch player.
				candidates[v] = true
			end
			if not keys[v] then
				keys[v] = {
					Clickable = v.ClickablePrompt,
					Keyboard = v.KeyboardKeyCode,
					Gamepad = v.GamepadKeyCode,
					Style = v.Style,
					Exclusivity = v.Exclusivity,
				}
			end
			-- Roblox can activate a second visible prompt even when a context action
			-- consumes E. Only the selected native prompt gets its actual bindings.
			v.ClickablePrompt = false
			v.Style = Enum.ProximityPromptStyle.Custom
			v.Exclusivity = Enum.ProximityPromptExclusivity.AlwaysShow
			v.KeyboardKeyCode = INACTIVE_KEY
			v.GamepadKeyCode = INACTIVE_KEY
		end
	end
	for _, v in workspace:GetDescendants() do
		customize(v)
	end
	bind(workspace.DescendantAdded, customize)
	bind(Service.PromptShown, function(p: ProximityPrompt)
		candidates[p] = true
	end)
	bind(Service.PromptHidden, function(p: ProximityPrompt)
		if
			not p:GetAttribute("InteriorDoor")
			and not p:GetAttribute("CourierDelivery")
			and not p:GetAttribute("LiveTransitBoard")
		then
			candidates[p] = nil
		end
		if holding == p then
			release()
		end
	end)
	bind(workspace.DescendantRemoving, function(v: Instance)
		if v:IsA("ProximityPrompt") then
			candidates[v], keys[v] = nil, nil
			if holding == v then
				release()
			end
		end
	end)
	local function intent(p: ProximityPrompt): boolean
		if p:GetAttribute("InteriorDoor") then
			local event = Replicated:FindFirstChild("InteriorInteraction")
			if event and event:IsA("RemoteEvent") then
				event:FireServer("UseDoor", p)
			end
			return true
		end
		local address = p:GetAttribute("CourierDelivery")
		if address then
			local pg = player.PlayerGui
			local event = Replicated:FindFirstChild("GameAction")
			if
				address == pg:GetAttribute("ActiveDeliveryAddress")
				and event
				and event:IsA("RemoteEvent")
			then
				event:FireServer("Deliver", pg:GetAttribute("ActiveDeliveryOrder"))
			end
			return true
		end
		return false
	end
	local bindingName = "SamaraSelectedWorldInteraction"
	Context:BindActionAtPriority(
		bindingName,
		function(_, state, input)
			local p = selected
			if
				not p
				or not button.Visible
				or blocked()
				or Input:GetFocusedTextBox()
				or not keys[p]
			then
				return Enum.ContextActionResult.Pass
			end
			local key = keys[p]
			if input.KeyCode ~= key.Keyboard and input.KeyCode ~= key.Gamepad then
				return Enum.ContextActionResult.Pass
			end
			if not p:GetAttribute("InteriorDoor") and not p:GetAttribute("CourierDelivery") then
				return Enum.ContextActionResult.Pass
			end
			if state == Enum.UserInputState.Begin then
				intent(p)
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 1,
		Enum.KeyCode.E,
		Enum.KeyCode.F,
		Enum.KeyCode.ButtonX
	)
	bind(button.InputBegan, function(input: InputObject)
		if
			(
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			)
			and selected
			and button.Visible
			and not blocked()
		then
			if not intent(selected) then
				holding = selected
				selected:InputHoldBegin()
			end
		end
	end)
	bind(Input.InputEnded, function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			release()
		end
	end)
	bind(Input.WindowFocusReleased, release)
	local elapsed = 0
	bind(RunService.Heartbeat, function(dt: number)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		syncModal()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local human = char and char:FindFirstChildOfClass("Humanoid")
		local best, distance, score = nil, math.huge, -1
		if root and root:IsA("BasePart") and human and not human.SeatPart then
			local completed = player:GetAttribute("WeekendSteps")
			for p in candidates do
				local position = Info.position(p)
				if position and p.Enabled then
					local d = (position - root.Position).Magnitude
					local rank = Priority.rank(
						p:GetAttribute("CourierDelivery"),
						player.PlayerGui:GetAttribute("ActiveDeliveryAddress"),
						p:GetAttribute("WeekendStep"),
						completed,
						p:GetAttribute("PromptOwnerId"),
						player.UserId,
						p:GetAttribute("LiveTransitBoard") == true
					)
					local effective = Priority.distance(d, p.Name == "InteriorExit")
					if
						rank
						and d <= p.MaxActivationDistance
						and (rank > score or (rank == score and effective < distance))
					then
						best, distance, score = p, effective, rank
					end
				end
			end
		end
		if selected ~= best then
			release()
			if selected and selected.Parent then
				selected.KeyboardKeyCode = INACTIVE_KEY
				selected.GamepadKeyCode = INACTIVE_KEY
			end
			selected = best
			if
				best
				and not best:GetAttribute("InteriorDoor")
				and not best:GetAttribute("CourierDelivery")
			then
				local binding = keys[best]
				if binding then
					best.KeyboardKeyCode, best.GamepadKeyCode = binding.Keyboard, binding.Gamepad
				end
			end
		end
		button.Visible = selected ~= nil and not blocked()
		player.PlayerGui:SetAttribute("InteractionPromptVisible", button.Visible)
		if not button.Visible then
			release()
		end
		local compact = gui.AbsoluteSize.Y < 600
		local bag = player:FindFirstChildOfClass("Backpack")
		local hasTools = (bag and bag:FindFirstChildWhichIsA("Tool") ~= nil)
			or (char and char:FindFirstChildWhichIsA("Tool") ~= nil)
		PromptLayout.fit(button, caption, gui.AbsoluteSize, hasTools == true)
		if selected and selected.Name == "WaitForTransit" then
			PromptLayout.transit(button, gui, player.PlayerGui, false)
		end
		button.TextSize = if compact then 16 else 18
		if selected then
			local icon = Info.describe(selected)
			if kind ~= icon then
				if glyph then
					glyph:Destroy()
				end
				glyph = Icon.create(button.Face, icon, 12, 12, 28)
				kind = icon
			end
			local touch = Input.TouchEnabled or Input.PreferredInput == Enum.PreferredInput.Touch
			button.Text = (
				if touch
					then (if selected.HoldDuration > 0 then L10n.text("Text.3a314abafce7") else "")
					else keys[selected].Keyboard.Name .. " · "
			) .. L10n.display(selected.ActionText)
			if
				(selected:GetAttribute("InteriorDoor") or selected.Name == "FactoryStation")
				and selected.ObjectText ~= ""
			then
				button.TextSize = if compact then 14 else 16
				button.Text ..= "\n" .. L10n.display(selected.ObjectText)
			end
		end
	end)
	local stopped = false
	local function stop()
		if stopped then
			return
		end
		stopped = true
		Context:UnbindAction(bindingName)
		Service.Enabled = wasEnabled
		player.PlayerGui:SetAttribute("InteractionPromptVisible", false)
		release()
		for _, c in connections do
			c:Disconnect()
		end
		for p, binding in keys do
			if p.Parent then
				p.KeyboardKeyCode, p.GamepadKeyCode = binding.Keyboard, binding.Gamepad
				p.Style, p.Exclusivity = binding.Style, binding.Exclusivity
				p.ClickablePrompt = binding.Clickable
			end
		end
		table.clear(keys)
		gui:Destroy()
	end
	gui.Destroying:Once(function()
		if not stopped then
			stop()
		end
	end)
	return stop
end
return Prompt
