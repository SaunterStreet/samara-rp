--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ModalState = require(script.Parent.Parent.ui.ModalState)
local Theme = require(script.Parent.Parent.ui.Theme)
local View = {}
function View.new(request: (string) -> ()): any
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.Enabled = "PassengerView", false, false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	local label = Instance.new("TextLabel")
	label.Name, label.AnchorPoint = "NextStop", Vector2.new(0.5, 0)
	label.BackgroundColor3, label.TextColor3, label.TextSize, label.TextWrapped =
		Theme.Colors.HUD, Theme.Colors.HUDText, 16, true
	label.FontFace, label.BackgroundTransparency = Theme.Fonts.Strong, 0.08
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.Parent = gui
	local button = Instance.new("TextButton")
	button.Name, button.Size, button.Position, button.Text =
		"WindowView",
		UDim2.fromOffset(184, 48),
		UDim2.new(1, -310, 1, -70),
		L10n.text("Text.f3f3bca33607")
	button.BackgroundColor3, button.TextColor3, button.TextSize =
		Theme.Colors.ButtonAccent, Theme.Colors.HUDText, 16
	button.FontFace = Theme.Fonts.Strong
	button.Parent = gui
	button.TextWrapped = true
	local exit = Instance.new("TextButton")
	exit.Name, exit.Size, exit.Position, exit.Text =
		"PassengerExit",
		UDim2.fromOffset(220, 48),
		UDim2.new(1, -346, 1, -128),
		L10n.text("Text.7ca839136549")
	exit.BackgroundColor3, exit.TextColor3, exit.TextSize =
		Theme.Colors.HUD, Theme.Colors.HUDText, 16
	exit.FontFace = Theme.Fonts.Strong
	exit.Visible, exit.Parent = false, gui
	exit.TextWrapped = true
	exit.Activated:Connect(function()
		request("TransitExit")
	end)
	for _, object in { label, button, exit } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, Theme.Radius.Button)
		corner.Parent = object
	end
	local connection: RBXScriptConnection? = nil
	local lookConnections: { RBXScriptConnection } = {}
	local function restore()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		local camera = workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if human then
				camera.CameraSubject = human
			end
		end
		button.Text = L10n.text("Text.f3f3bca33607")
	end
	-- The window view can be turned: drag with the right mouse button or a finger,
	-- like looking around from a bus seat. The vehicle's motion is smoothed so the
	-- picture does not shake with every physics step.
	local UserInputService = game:GetService("UserInputService")
	local yaw, pitch = 0, 0
	local dragging: InputObject? = nil
	local smooth: CFrame? = nil
	table.insert(
		lookConnections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if not connection or processed then
				return
			end
			if
				input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.Touch
			then
				dragging = input
			end
		end)
	)
	table.insert(
		lookConnections,
		UserInputService.InputEnded:Connect(function(input)
			if
				dragging
				and (input == dragging or input.UserInputType == Enum.UserInputType.MouseButton2)
			then
				dragging = nil
			end
		end)
	)
	table.insert(
		lookConnections,
		UserInputService.InputChanged:Connect(function(input)
			if not connection or not dragging then
				return
			end
			local touch = input.UserInputType == Enum.UserInputType.Touch and input == dragging
			if input.UserInputType == Enum.UserInputType.MouseMovement or touch then
				local scale = if touch then 0.25 else 0.35
				yaw = math.clamp(yaw - input.Delta.X * scale, -150, 150)
				pitch = math.clamp(pitch - input.Delta.Y * scale, -35, 30)
			end
		end)
	)
	button.Activated:Connect(function()
		if connection then
			restore()
			return
		end
		button.Text = L10n.text("Text.c40ee8047389")
		yaw, pitch, smooth = 0, 0, nil
		connection = RunService.RenderStepped:Connect(function(dt)
			local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			local seat, camera = human and human.SeatPart, workspace.CurrentCamera
			if not gui.Enabled or not seat or not camera then
				restore()
				return
			end
			camera.CameraType = Enum.CameraType.Scriptable
			local frame = seat.CFrame
			local origin = frame:PointToWorldSpace(Vector3.new(1.2, 2, 0))
			local base =
				CFrame.lookAt(origin, origin + frame.RightVector * 25 + frame.LookVector * 8)
			local target = base
				* CFrame.Angles(0, math.rad(yaw), 0)
				* CFrame.Angles(math.rad(pitch), 0, 0)
			smooth = if smooth then smooth:Lerp(target, math.clamp(dt * 12, 0, 1)) else target
			camera.CFrame = smooth :: CFrame
		end)
	end)
	local api = {}
	local wasRiding = false
	local lastState: any = nil
	local uiConnections: { RBXScriptConnection } = {}
	function api.update(state: any)
		lastState = state
		local transit = state.Transit and state.Transit.Ride
		local taxi = state.Taxi and not state.Taxi.Shift and state.Taxi.Trip
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local jump = player.PlayerGui:FindFirstChild("JumpButton", true)
		local width = gui.AbsoluteSize.X
		local right = 12
		if
			jump
			and jump:IsA("GuiObject")
			and jump.Visible
			and game:GetService("UserInputService").TouchEnabled
		then
			right = math.max(right, gui.AbsolutePosition.X + width - jump.AbsolutePosition.X + 8)
		end
		local controlWidth = math.clamp(width - right - 18, 120, 200)
		button.Size, exit.Size =
			UDim2.fromOffset(controlWidth, 48), UDim2.fromOffset(controlWidth, 48)
		button.Position = UDim2.new(1, -right - controlWidth, 1, -58)
		exit.Position = UDim2.new(1, -right - controlWidth, 1, -112)
		local sides = if width < 550 then 24 else 180
		label.Size = UDim2.fromOffset(math.clamp(width - sides, 140, 390), 44)
		label.Position = UDim2.new(0.5, 0, 0, if width < 550 then 135 else 58)
		button.Text = L10n.text(if connection then "Text.c40ee8047389" else "Text.f3f3bca33607")
		gui.Enabled = (transit ~= nil or (taxi and taxi.State == "Driving") == true)
			and human ~= nil
			and human.SeatPart ~= nil
			and not ModalState.blocked(player.PlayerGui)
		label.Text = if transit
				and transit.NextStop
				and transit.NextStop ~= ""
			then L10n.format("Text.b9205bac5e6d", { stop = transit.NextStop })
			elseif transit then L10n.text("Text.26e275a8c94f") .. L10n.text(
				"Text.5b0c9408ca5e"
			)
			elseif taxi then L10n.text("Text.fe9adb5484a8") .. taxi.Destination
			else ""
		exit.Visible = transit ~= nil and transit.CanExit == true
		exit.Text = if transit and transit.CanComplete
			then L10n.text("Text.7ca839136549")
			else L10n.text("Text.ab5c585a12a7")
		if not gui.Enabled and (connection or wasRiding) then
			restore()
		end
		wasRiding = gui.Enabled
	end
	local function refresh()
		if lastState then
			api.update(lastState)
		end
	end
	for _, attribute in ModalState.Attributes do
		table.insert(
			uiConnections,
			player.PlayerGui:GetAttributeChangedSignal(attribute):Connect(refresh)
		)
	end
	table.insert(uiConnections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh))
	function api.destroy()
		for _, c in uiConnections do
			c:Disconnect()
		end
		for _, c in lookConnections do
			c:Disconnect()
		end
		restore()
		gui:Destroy()
	end
	return api
end
return View
