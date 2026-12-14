--!strict
local Input = game:GetService("UserInputService")
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local WorkChoice = require(Replicated.Shared.civic.WorkChoice)
local Button = require(script.Parent.Parent.ui.Button)
local Modal = require(script.Parent.Parent.ui.ModalState)
local Feedback = require(script.Parent.Parent.ui.SoundFeedback)
local Controls = {}
local scheduled = { Tram = true, Bus = true, Trolley = true, Minibus = true }
function Controls.start()
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local actions = Replicated:WaitForChild("GameAction") :: RemoteEvent
	local states = Replicated:WaitForChild("GameState") :: RemoteEvent
	local gui = Instance.new("ScreenGui")
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Parent = "TramControls", false, 4, pg
	local current: any = nil
	local function intent(): string?
		return if current
			then WorkChoice.intent(current.Id, current.Index, current.Stage, 1)
			else nil
	end
	local lastIntent, sentAt = "", -math.huge
	local function submit()
		local request = intent()
		if not request or Modal.blocked(pg) or pg:GetAttribute("DrivingActive") ~= true then
			return
		end
		local now = os.clock()
		if request == lastIntent and now - sentAt < 0.3 then
			return
		end
		lastIntent, sentAt = request, now
		actions:FireServer("TransportAct", request)
	end
	local button =
		Button.create(gui, "", UDim2.new(0.5, -124, 0, 64), UDim2.fromOffset(248, 48), nil)
	button.Name, button.Visible = "TramDoors", false
	button.Activated:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch then
			submit()
		end
	end)
	local finger: InputObject? = nil
	local origin = Vector3.zero
	local touchedIntent: string? = nil
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch and not finger then
			finger, origin, touchedIntent = input, input.Position, intent()
		end
	end)
	button.InputChanged:Connect(function(input)
		if input == finger and (input.Position - origin).Magnitude > 12 then
			touchedIntent = nil
		end
	end)
	button.InputEnded:Connect(function(input)
		if input ~= finger then
			return
		end
		finger = nil
		local point = Vector2.new(input.Position.X, input.Position.Y) - button.AbsolutePosition
		local size = button.AbsoluteSize
		if
			button.Visible
			and input.UserInputState == Enum.UserInputState.End
			and touchedIntent
			and touchedIntent == intent()
			and (input.Position - origin).Magnitude <= 12
			and point.X >= 0
			and point.Y >= 0
			and point.X <= size.X
			and point.Y <= size.Y
		then
			-- Some compact touch overlays receive the completed tap without an Activated event.
			Feedback.tap(button)
			submit()
		end
		touchedIntent = nil
	end)
	local questCard: GuiObject? = nil
	local function refresh()
		button.Visible = current ~= nil
			and not Modal.blocked(pg)
			and pg:GetAttribute("DrivingActive") == true
			and pg:GetAttribute("VehicleMenuOpen") ~= true
			and pg:GetAttribute("HudMenuOpen") ~= true
		local card = questCard
		pg:SetAttribute("TransitDoorAction", button.Visible)
		if card then
			local position = card.AbsolutePosition - gui.AbsolutePosition
			button.Position, button.Size =
				UDim2.fromOffset(position.X, position.Y),
				UDim2.fromOffset(card.AbsoluteSize.X, math.max(44, card.AbsoluteSize.Y))
		end
		gui.DisplayOrder = 11
	end
	local conns = {}
	for _, name in { "HudMenuOpen", "VehicleMenuOpen" } do
		table.insert(conns, pg:GetAttributeChangedSignal(name):Connect(refresh))
	end
	for _, attribute in Modal.Attributes do
		table.insert(conns, pg:GetAttributeChangedSignal(attribute):Connect(refresh))
	end
	table.insert(conns, pg:GetAttributeChangedSignal("DrivingActive"):Connect(refresh))
	table.insert(conns, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh))
	table.insert(conns, Input:GetPropertyChangedSignal("TouchEnabled"):Connect(refresh))
	table.insert(
		conns,
		states.OnClientEvent:Connect(function(wire)
			local state = require(Replicated.Shared.localization.SnapshotText).read(wire)
			local work = state.TransportWork
			local t = work and work.Task
			current = if t
					and scheduled[t.Kind]
					and (t.Stage == "StopReady" or t.Stage == "Board")
					and t.Choices[1]
				then t
				else nil
			if current then
				button.Text = current.Choices[1]
			end
			refresh()
		end)
	)
	actions:FireServer("Ready")
	gui.Destroying:Once(function()
		pg:SetAttribute("TransitDoorAction", false)
		for _, c in conns do
			c:Disconnect()
		end
	end)
	local hud = pg:WaitForChild("SamaraHUD")
	local card = hud:WaitForChild("HUDCanvas"):WaitForChild("CurrentQuest") :: GuiObject
	questCard = card
	for _, property in { "AbsolutePosition", "AbsoluteSize" } do
		table.insert(conns, card:GetPropertyChangedSignal(property):Connect(refresh))
	end
	refresh()
end
return Controls
