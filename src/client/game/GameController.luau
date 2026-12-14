--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local WorkChoice = require(ReplicatedStorage.Shared.civic.WorkChoice)
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local UserInputService = game:GetService("UserInputService")
local GameplayHUD = require(script.Parent.GameplayHUD)
local CivicScreens = require(script.Parent.CivicScreens)
local DrivingHUD = require(script.Parent.DrivingHUD)
local SchoolScreens = require(script.Parent.SchoolScreens)
local DealerScreens = require(script.Parent.DealerScreens)
local CivicPanel = require(script.Parent.CivicPanel)
local CatalogPanel = require(script.Parent.CatalogPanel)
local TaxiPanel = require(script.Parent.TaxiPanel)
local TransitPanel = require(script.Parent.TransitPanel)
local TransportPanel = require(script.Parent.TransportPanel)
local OccupationPanel = require(script.Parent.OccupationPanel)
local Theme = require(script.Parent.Parent.ui.Theme)
local ModalState = require(script.Parent.Parent.ui.ModalState)
local Feedback = require(script.Parent.Parent.ui.SoundFeedback)
local UINotices = require(script.Parent.Parent.audio.UINotices)
local Elements = require(script.Parent.Parent.ui.Elements)
local ThemedButton = require(script.Parent.Parent.ui.Button)
local Icon = require(script.Parent.Parent.ui.Icon)
local Controller = {}
local C = {
	ink = Color3.fromRGB(30, 49, 51),
	muted = Theme.Colors.Muted,
	white = Theme.Colors.Ink,
	teal = Theme.Colors.Accent,
	orange = Theme.Categories.Work,
}

local SnapshotText = require(ReplicatedStorage.Shared.localization.SnapshotText)
local Language = require(script.Parent.Parent.localization.Preferences)
local money = L10n.money

function Controller.start()
	local player = Players.LocalPlayer
	local previewConfig = ReplicatedStorage:FindFirstChild("CityV2Config")
	local cityRegistry = if previewConfig and workspace:GetAttribute("CityV2ClusterPreview")
		then require(ReplicatedStorage.Shared.world.CityRegistry).active() or require(
			ReplicatedStorage.Shared.world.CityRegistry
		).fromLayout(require(previewConfig :: ModuleScript))
		else nil
	local connections: { RBXScriptConnection } = {}
	local function bind(signal: any, callback: any): RBXScriptConnection
		local connection = signal:Connect(callback)
		table.insert(connections, connection)
		return connection
	end
	local actions = ReplicatedStorage:WaitForChild("GameAction", 120) :: RemoteEvent
	local passengerView = require(script.Parent.PassengerView).new(function(action: string)
		actions:FireServer(action)
	end)
	local events = ReplicatedStorage:WaitForChild("GameState", 120) :: RemoteEvent
	Language.connect(function(code)
		actions:FireServer("SaveLanguage", code)
	end)
	local audioPreferences = require(script.Parent.Parent.audio.AudioPreferences).new(
		function(value)
			actions:FireServer("SaveAudioMix", value)
		end
	)
	local state: any = nil
	local lastWire: any = nil
	local profileRevision: number? = nil
	local schoolUI: any
	local dealerUI: any
	local panel: string? = nil
	-- B-005: location-bound panels hid every F prompt until × was pressed; they
	-- now close when the player walks away from where they were opened.
	local panelOrigin: Vector3? = nil
	local navTarget: Vector3? = nil
	local navTitle = L10n.text("Text.a66be1bad885")
	local lastTransitRefresh = -math.huge
	local heldTouches: { [InputObject]: boolean } = {}
	local genericModalContent: Frame? = nil
	local genericModalNarrow: boolean? = nil
	local modalRoot: Frame? = nil
	local modalTouchFit = 1
	local modalTouchButtons: { { Button: TextButton, Size: UDim2 } } = {}
	local deferredPanelRender, releasedFrames = false, 0
	bind(UserInputService.InputEnded, function(input)
		heldTouches[input] = nil
	end)
	bind(UserInputService.WindowFocusReleased, function()
		table.clear(heldTouches)
	end)
	local function pointerHeld(): boolean
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
			or next(heldTouches) ~= nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "SamaraHUD", false, 10
	-- Do not flash the desktop-sized defaults over the joystick on the first
	-- mobile frame. Reveal after the first valid responsive layout below.
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local stopFeedback = Feedback.attach(player.PlayerGui)
	bind(gui.Destroying, function()
		stopFeedback()
		audioPreferences.destroy()
		player.PlayerGui:SetAttribute("NoticeVisible", false)
	end)
	local function rounded(object: GuiObject, radius: number)
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(0, radius), object
	end
	local function frame(name: string, parent: Instance, size: UDim2, position: UDim2): Frame
		local f = Instance.new("Frame")
		f.Name, f.Size, f.Position = name, size, position
		f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel = Theme.Colors.Surface, 0, 0
		f.Parent = parent
		rounded(f, Theme.Radius.Card)
		Elements.stroke(f, Theme.Colors.Border, 1)
		return f
	end
	local function text(
		parent: Instance,
		value: string,
		size: UDim2,
		position: UDim2,
		fontSize: number,
		color: Color3?
	): TextLabel
		local t = Instance.new("TextLabel")
		t.Text, t.Size, t.Position = value, size, position
		t.BackgroundTransparency, t.TextColor3 = 1, color or C.white
		t.FontFace, t.TextSize, t.TextWrapped = Theme.Fonts.Body, math.max(14, fontSize), true
		t.TextXAlignment, t.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Center
		t.Parent = parent
		return t
	end
	local function button(
		parent: Instance,
		name: string,
		value: string,
		size: UDim2,
		position: UDim2,
		callback: () -> (),
		secondary: boolean?
	): TextButton
		local actualSize = if size.Y.Scale == 0
			then UDim2.new(size.X.Scale, size.X.Offset, 0, math.max(48, size.Y.Offset))
			else size
		local b = ThemedButton.create(parent, value, position, actualSize, callback, secondary)
		b.Name = name
		if
			UserInputService.TouchEnabled
			and modalRoot
			and (parent == modalRoot or parent:IsDescendantOf(modalRoot))
			and size.Y.Scale == 0
		then
			local minimum = math.ceil(48 / math.max(0.5, modalTouchFit))
			b.Size = UDim2.new(size.X.Scale, size.X.Offset, 0, math.max(minimum, size.Y.Offset))
			table.insert(modalTouchButtons, { Button = b, Size = size })
		end
		b.FontFace, b.TextSize, b.TextWrapped = Theme.Fonts.Strong, 18, true
		return b
	end
	local hud: any = nil
	local roadHud = require(script.Parent.RoadOrderView).hud(
		gui,
		bind,
		function(message: string, seconds: number?)
			if hud then
				hud.notice(message, seconds)
			end
		end
	)
	DrivingHUD.create(gui, player)
	local stopLife = require(script.Parent.Parent.world.FirstMinutesLife).start()
	gui.Destroying:Once(stopLife)
	local civicUI: any = nil
	local modal = frame("Panel", gui, UDim2.fromOffset(420, 300), UDim2.new(0.5, -210, 0.5, -130))
	modalRoot = modal
	modal.ZIndex = 30
	modal.Visible = false
	local blocker = frame("ModalBlocker", gui, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	blocker.Active, blocker.Visible, blocker.ZIndex, blocker.BackgroundTransparency =
		true, false, 29, 1
	local blockerStroke = blocker:FindFirstChildOfClass("UIStroke")
	if blockerStroke then
		blockerStroke:Destroy()
	end
	local function modalChanged()
		blocker.Visible = modal.Visible
		player.PlayerGui:SetAttribute("LegacyOverlay", modal.Visible)
	end
	bind(modal:GetPropertyChangedSignal("Visible"), modalChanged)
	modalChanged()
	gui.Destroying:Once(function()
		player.PlayerGui:SetAttribute("LegacyOverlay", false)
	end)
	bind(UserInputService.InputBegan, function(input)
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			or not gui.Enabled
			or not modal.Visible
			or player.PlayerGui:GetAttribute("CityMapOpen") == true
			or player.PlayerGui:GetAttribute("TimetableOpen") == true
			or player.PlayerGui:GetAttribute("HUDOverlay") == true
			or player.PlayerGui:GetAttribute("CivicOverlay") == true
			or player.PlayerGui:GetAttribute("ArrivalActive") == true
		then
			return
		end
		-- Own only touches that began on this visible panel. A joystick held
		-- outside it must not indefinitely defer incoming panel snapshots.
		for _, hit in player.PlayerGui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y) do
			if hit == modal or hit:IsDescendantOf(modal) then
				heldTouches[input] = true
				break
			end
		end
	end)
	local savedChat: { [Instance]: boolean }? = nil
	local chatAlive = true
	local function chatComponents(): { any }
		local components = {}
		for _, className in { "ChatWindowConfiguration", "ChatInputBarConfiguration" } do
			local component = TextChatService:FindFirstChildOfClass(className)
			if component then
				table.insert(components, component)
			end
		end
		return components
	end
	local function restoreChat()
		local previous = savedChat
		savedChat = nil
		if previous then
			for component, enabled in previous do
				if component.Parent == TextChatService then
					(component :: any).Enabled = enabled
				end
			end
		end
	end
	local function syncChatOverlay()
		if not chatAlive then
			return
		end
		if ModalState.blocked(player.PlayerGui) then
			local captured = savedChat or {}
			savedChat = captured
			for _, component in chatComponents() do
				if captured[component] == nil then
					captured[component] = component.Enabled
					component.Enabled = false
				end
			end
		else
			restoreChat()
		end
	end
	local modalChatConnection = modal:GetPropertyChangedSignal("Visible"):Connect(syncChatOverlay)
	local enabledChatConnection = gui:GetPropertyChangedSignal("Enabled"):Connect(syncChatOverlay)
	for _, attribute in ModalState.Attributes do
		bind(player.PlayerGui:GetAttributeChangedSignal(attribute), syncChatOverlay)
	end
	gui.Destroying:Connect(function()
		passengerView.destroy()
		chatAlive = false
		for _, connection in connections do
			connection:Disconnect()
		end
		modalChatConnection:Disconnect()
		enabledChatConnection:Disconnect()
		if dealerUI then
			dealerUI.destroy()
		end
		if schoolUI then
			schoolUI.destroy()
		end
		if civicUI then
			civicUI.destroy()
		end
		if hud then
			hud.destroy()
		end
		restoreChat()
	end)
	syncChatOverlay()
	local function request(action: string, payload: string?)
		actions:FireServer(action, payload)
	end
	bind(UserInputService.InputBegan, function(input)
		if input.KeyCode == Enum.KeyCode.Escape and modal.Visible then
			panel = nil
			modal.Visible = false
		end
	end)
	local function usesGenericBody(): boolean
		return panel == "Depot"
			or panel == "Factory"
			or panel == "School"
			or panel == "Dealer"
			or panel == "Garage"
			or (panel == "Tutorial" and not (state and state.Quest))
	end
	local depotRenderKey: string? = nil
	local renderPanel: () -> ()
	local function renderPanelContent()
		if pointerHeld() then
			deferredPanelRender, releasedFrames = true, 0
			return
		end
		if panel == "Depot" and state then
			local key = game:GetService("HttpService"):JSONEncode({
				state.Job == true,
				state.Order ~= nil,
				state.WorkSpawned == true,
				state.CourierReturn ~= nil,
				state.PayText or "",
				state.Notice or "",
				modal.Size.X.Offset,
			})
			if modal.Visible and depotRenderKey == key then
				deferredPanelRender = false
				return
			end
			depotRenderKey = key
		else
			depotRenderKey = nil
		end
		deferredPanelRender, releasedFrames = false, 0
		genericModalContent = nil
		genericModalNarrow = nil
		table.clear(modalTouchButtons)
		-- Keep the fit transform across snapshots; recreating it caused a 0.2s jump
		-- in phone answer targets after every question/production step.
		for _, child in modal:GetChildren() do
			if not child:IsA("UIScale") then
				child:Destroy()
			end
		end
		if dealerUI then
			if (panel == "Dealer" or panel == "Fuel") and state and state.Ready then
				modal.Visible = false
				dealerUI.render(panel, state)
				return
			else
				dealerUI.close()
			end
		end
		if schoolUI then
			if panel == "School" and state and state.Ready then
				modal.Visible = false
				schoolUI.render(state)
				return
			else
				schoolUI.close()
				if state then
					schoolUI.update(state)
				end
			end
		end
		rounded(modal, 12)
		modal.Visible = panel ~= nil and state ~= nil and state.Ready
		-- Lists (taxi destinations, routes, jobs) get a taller card so more than three rows show.
		local panelHeight = if panel == "Dealer" or panel == "Garage"
			then 350
			elseif
				panel == "Taxi"
				or panel == "Transit"
				or panel == "Occupations"
				or panel == "TransportWork"
			then 460
			else 300
		local touch = UserInputService.TouchEnabled
		modalTouchFit = if touch
			then 1
			else math.clamp((gui.AbsoluteSize.Y - 24) / panelHeight, 0.5, 1)
		local visibleHeight = if touch
			then math.min(panelHeight, math.max(136, gui.AbsoluteSize.Y - 24))
			else panelHeight
		modal.Size = UDim2.fromOffset(
			if touch
				then math.min(420, math.max(208, gui.AbsoluteSize.X - 32))
				else modal.Size.X.Offset,
			visibleHeight
		)
		local currentScale = modal:FindFirstChildOfClass("UIScale")
		if touch and currentScale then
			currentScale.Scale = 1
		end
		if not modal.Visible then
			return
		end
		local heading = if panel == "Depot"
			then L10n.text("Text.b148d7c2d916")
			elseif panel == "Factory" then L10n.text("Text.0746d9e7f1f0")
			elseif panel == "School" then L10n.text("Text.f0e07a240bbe")
			elseif panel == "Tutorial" then L10n.text("Text.bbc0872ee8c5")
			elseif panel == "Shift" then L10n.text("Text.e876f47434c7")
			elseif panel == "Dealer" then L10n.text("Text.f129c00ad6ee")
			elseif panel == "Passport" then L10n.text("Text.9c1160f97667")
			elseif panel == "Bank" then L10n.text("Text.11e7baed1de7")
			elseif panel == "PhoneShop" then L10n.text("Text.7ebbefa0d71c")
			elseif panel == "Phone" then L10n.text("Text.7292e576c26d")
			elseif panel == "Catalog" then L10n.text("Text.bc090a8e055b")
			elseif panel == "Occupations" then L10n.text("Text.80328c6af51b")
			elseif panel == "Taxi" then L10n.text("Text.dab4fc160016")
			elseif panel == "Transit" then L10n.text("Text.e670c65e68ee")
			elseif panel == "TransportWork" then L10n.text("Text.87872538ff46")
			else L10n.text("Text.7a4ae91d8f15")
		local headingIcon = if panel == "Depot"
			then "Courier"
			elseif panel == "Factory" then "Factory"
			elseif panel == "Garage" or panel == "Catalog" then "Car"
			elseif panel == "Tutorial" then "Quest"
			elseif panel == "Taxi" then "Taxi"
			elseif panel == "Transit" then "Bus"
			elseif panel == "Passport" then "Passport"
			elseif panel == "Bank" then "Bank"
			elseif panel == "PhoneShop" or panel == "Phone" then "Phone"
			elseif panel == "School" then "School"
			elseif panel == "Dealer" then "Dealer"
			else "Work"
		Icon.create(modal, headingIcon, 16, 8, 40)
		local title = text(modal, heading, UDim2.new(1, -136, 0, 40), UDim2.fromOffset(64, 8), 20)
		title.FontFace = Theme.Fonts.Strong
		button(modal, "Close", "×", UDim2.fromOffset(52, 52), UDim2.new(1, -62, 0, 6), function()
			panel = nil
			modal.Visible = false
		end, true)
		if CatalogPanel.render(modal, panel, state, request, button) then
			return
		end
		if
			TaxiPanel.render(
				modal,
				panel,
				state,
				request,
				text,
				button,
				function(target: Vector3, name: string)
					navTarget, navTitle = target, name
					panel = nil
					modal.Visible = false
				end
			)
		then
			return
		end
		if
			TransitPanel.render(
				modal,
				panel,
				state,
				request,
				text,
				button,
				function(target: Vector3, name: string)
					navTarget, navTitle = target, name
					panel = nil
					modal.Visible = false
				end
			)
		then
			return
		end
		if
			TransportPanel.render(
				modal,
				panel,
				state,
				request,
				text,
				button,
				function(target: Vector3, name: string)
					navTarget, navTitle = target, name
					panel = nil
					modal.Visible = false
				end
			)
		then
			return
		end
		if
			OccupationPanel.render(
				modal,
				panel,
				state,
				request,
				text,
				button,
				function(target: Vector3, name: string)
					navTarget, navTitle = target, name
					panel = nil
					modal.Visible = false
				end
			)
		then
			return
		end
		if
			CivicPanel.render(
				modal,
				panel,
				state,
				request,
				text,
				button,
				function(target: Vector3, name: string)
					navTarget, navTitle = target, name
					panel = nil
					modal.Visible = false
				end,
				function(nextPanel: string)
					panel = nextPanel
					renderPanel()
				end
			)
		then
			return
		end
		local genericParent: Instance = modal
		local narrowDepot = touch and panel == "Depot" and state.Job and modal.Size.X.Offset < 380
		-- A resize or a connected keyboard must retain the open controls and their scroll.
		if usesGenericBody() then
			local contentHeight = if narrowDepot then 350 else panelHeight
			local scroll = Instance.new("ScrollingFrame")
			scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel =
				"GenericModalBody", 1, 0
			scroll.Size, scroll.Position = UDim2.new(1, 0, 1, -60), UDim2.fromOffset(0, 52)
			scroll.CanvasSize, scroll.ScrollBarThickness =
				UDim2.fromOffset(0, contentHeight - 60), 5
			scroll.ScrollingDirection, scroll.ClipsDescendants, scroll.Parent =
				Enum.ScrollingDirection.Y, true, modal
			local canvas = Instance.new("Frame")
			canvas.Name, canvas.BackgroundTransparency, canvas.BorderSizePixel =
				"GenericModalContent", 1, 0
			canvas.Size, canvas.Position, canvas.Parent =
				UDim2.new(1, 0, 0, contentHeight), UDim2.fromOffset(0, -52), scroll
			genericModalContent, genericParent = canvas, canvas
			genericModalNarrow = narrowDepot
		end
		if panel == "Tutorial" then
			local tip = state.Tutorial
			text(
				genericParent,
				if tip then tip.Title else L10n.text("Text.564b7a816c2b"),
				UDim2.new(1, -36, 0, 42),
				UDim2.fromOffset(18, 54),
				18,
				C.teal
			)
			text(
				genericParent,
				if tip then tip.Text else L10n.text("Text.1d7b9f04f237"),
				UDim2.new(1, -36, 0, 94),
				UDim2.fromOffset(18, 100),
				15,
				C.muted
			)
			if tip then
				button(
					genericParent,
					"TutorialNext",
					if tip.Step == 8
						then L10n.text("Text.ef05d57959cf")
						else L10n.text("Text.dc9450d2c273"),
					UDim2.new(0.5, -24, 0, 48),
					UDim2.fromOffset(18, 224),
					function()
						request("TutorialNext")
						panel = nil
						modal.Visible = false
					end
				)
				button(
					genericParent,
					"TutorialSkip",
					L10n.text("Text.35716d53aa28"),
					UDim2.new(0.5, -24, 0, 48),
					UDim2.new(0.5, 6, 0, 224),
					function()
						request("TutorialSkip")
						panel = nil
						modal.Visible = false
					end,
					true
				)
			end
		elseif panel == "Factory" then
			local taskData = state.FactoryTask
			if taskData then
				text(
					genericParent,
					taskData.Title,
					UDim2.new(1, -36, 0, 42),
					UDim2.fromOffset(18, 54),
					16,
					C.teal
				)
				text(
					genericParent,
					state.Notice
						or string.format(
							L10n.text("Text.9b1639fa6151"),
							taskData.Index,
							taskData.Count,
							taskData.PayText or L10n.text("Text.9f764565a146")
						),
					UDim2.new(1, -36, 0, 34),
					UDim2.fromOffset(18, 94),
					13,
					C.muted
				)
				for i, choice in taskData.Choices do
					button(
						genericParent,
						"FactoryChoice" .. i,
						choice,
						UDim2.new(1, -36, 0, 52),
						UDim2.fromOffset(18, 128 + (i - 1) * 54),
						function()
							request(
								"FactoryStep",
								WorkChoice.intent(taskData.Id, taskData.Index, "Factory", i)
							)
						end
					)
				end
			else
				text(
					genericParent,
					if state.Notice
						then state.Notice
						elseif state.FactoryJob then L10n.text("Text.c62566b3d1d5")
						else L10n.text("Text.fc5bce9f5637"),
					UDim2.new(1, -36, 0, 50),
					UDim2.fromOffset(18, 54),
					17,
					C.teal
				)
				if state.FactoryJob then
					button(
						genericParent,
						"Sort",
						L10n.text("Text.ab9aacb19b7a"),
						UDim2.new(1, -36, 0, 44),
						UDim2.fromOffset(18, 112),
						function()
							request("FactoryTask", "Sort")
							panel = nil
							modal.Visible = false
						end
					)
					button(
						genericParent,
						"Pack",
						L10n.text("Text.d4d3c20f20be"),
						UDim2.new(1, -36, 0, 44),
						UDim2.fromOffset(18, 165),
						function()
							request("FactoryTask", "Pack")
							panel = nil
							modal.Visible = false
						end
					)
					button(
						genericParent,
						"FactoryQuit",
						L10n.text("Text.ceb3454cd794"),
						UDim2.new(1, -36, 0, 44),
						UDim2.fromOffset(18, 226),
						function()
							request("FactoryQuit")
						end,
						true
					)
				else
					text(
						genericParent,
						L10n.text("Text.15764c14cdaf"),
						UDim2.new(1, -36, 0, 74),
						UDim2.fromOffset(18, 112),
						15,
						C.muted
					)
					button(
						genericParent,
						"FactoryStart",
						L10n.text("Text.cd38f78acde9"),
						UDim2.new(1, -36, 0, 48),
						UDim2.fromOffset(18, 218),
						function()
							request("FactoryStart")
						end
					)
				end
			end
		elseif panel == "Depot" then
			local courierRoot = player.Character
				and player.Character:FindFirstChild("HumanoidRootPart")
			text(
				genericParent,
				if state.Job then L10n.text("Text.0cab96039610") else L10n.text("Text.8f39db81759d"),
				UDim2.new(1, -36, 0, 32),
				UDim2.fromOffset(18, 55),
				17,
				C.teal
			)
			text(
				genericParent,
				state.Notice or L10n.text("Text.d0e65a4948d3"),
				UDim2.new(1, -36, 0, 54),
				UDim2.fromOffset(18, 91),
				15,
				C.muted
			)
			button(
				genericParent,
				"JobPrimary",
				if not state.Job
					then L10n.text("Text.4e1639b0846b")
					elseif state.Order then L10n.text("Text.134ada62ebee")
					elseif state.Depot and courierRoot and courierRoot:IsA("BasePart") and (
						courierRoot.Position - state.Depot
					).Magnitude > 16 then L10n.text(
						"Text.3bde2e042dfc"
					)
					else L10n.text("Text.37db4e517fa3") .. (state.PayText or L10n.text(
						"Text.cf3a640f9743"
					)),
				UDim2.new(1, -36, 0, 45),
				UDim2.fromOffset(18, 150),
				function()
					if not state.Job then
						request("JobStart")
					elseif not state.Order then
						local root = player.Character
							and player.Character:FindFirstChild("HumanoidRootPart")
						if
							root
							and state.Depot
							and (root.Position - state.Depot).Magnitude > 16
						then
							navTarget, navTitle = state.Depot, L10n.text("Text.19a38e57af13")
						else
							request("TakeOrder")
						end
						-- B-001: the open modal hid the moped's F prompt after taking a parcel.
						panel = nil
						modal.Visible = false
					end
				end
			)
			if state.Job then
				local workVehicleButton = button(
					genericParent,
					"WorkVehicle",
					if state.CourierReturn
						then L10n.text("Text.73d8551148fa")
						elseif state.Order then L10n.text("Text.8b220651dde8")
						elseif state.WorkSpawned then L10n.text("Text.985b69ce294b")
						else L10n.text("Text.a69625859a73"),
					if narrowDepot then UDim2.new(1, -36, 0, 48) else UDim2.new(0.5, -24, 0, 42),
					UDim2.fromOffset(18, 203),
					function()
						if not state.CourierReturn then
							request("WorkVehicle")
						end
					end,
					true
				)
				if state.CourierReturn then
					workVehicleButton.Active, workVehicleButton.AutoButtonColor, workVehicleButton.TextTransparency =
						false, false, 0.35
				end
				local quitButton = button(
					genericParent,
					"JobQuit",
					if state.Order
						then L10n.text("Text.d123de48805d")
						elseif state.CourierReturn then L10n.text("Text.72987d79dd47")
						else L10n.text("Text.ceb3454cd794"),
					if narrowDepot then UDim2.new(1, -36, 0, 48) else UDim2.new(0.5, -24, 0, 42),
					if narrowDepot then UDim2.fromOffset(18, 257) else UDim2.new(0.5, 6, 0, 203),
					function()
						if not state.Order then
							request("JobQuit")
						end
					end,
					true
				)
				if state.Order then
					quitButton.Active, quitButton.AutoButtonColor, quitButton.TextTransparency =
						false, false, 0.35
				end
			end
		else
			text(
				genericParent,
				state.Car.Name,
				UDim2.new(1, -36, 0, 38),
				UDim2.fromOffset(18, 52),
				24,
				C.teal
			)
			text(
				genericParent,
				(
					if state.Owned
						then (if state.LicenseB
							then L10n.text("Text.72dc13276060")
							else L10n.text("Text.929e5e407184"))
						else L10n.text("Text.3c10372724cf") .. money(state.Car.Price)
				)
					.. L10n.text("Text.a0776e52396f")
					.. money(state.Balance),
				UDim2.new(1, -36, 0, 66),
				UDim2.fromOffset(18, 94),
				16,
				C.muted
			)
			if state.Owned then
				button(
					genericParent,
					"SpawnPersonal",
					if state.PersonalSpawned
						then L10n.text("Text.a491a4532f05")
						else L10n.text("Text.2784e6ad1d25"),
					UDim2.new(1, -36, 0, 45),
					UDim2.fromOffset(18, 174),
					function()
						request("SpawnPersonal")
					end
				)
				button(
					genericParent,
					"DespawnPersonal",
					L10n.text("Text.4a830b301a4f"),
					UDim2.new(1, -36, 0, 42),
					UDim2.fromOffset(18, 231),
					function()
						request("DespawnPersonal")
					end,
					true
				)
			elseif panel == "Dealer" then
				local confirm = false
				local buy: TextButton
				buy = button(
					genericParent,
					"BuyCar",
					L10n.text("Text.8caa8abe6322") .. money(state.Car.Price),
					UDim2.new(1, -36, 0, 45),
					UDim2.fromOffset(18, 184),
					function()
						if not confirm then
							confirm = true
							buy.Text = L10n.text("Text.0f7451c3f0cb")
						else
							request("BuyCar", state.Car.Id)
						end
					end
				)
				text(
					genericParent,
					if state.Notice
						then state.Notice
						elseif state.LicenseB then L10n.text("Text.2551571e6ea8")
						else L10n.text("Text.eacbd130af08"),
					UDim2.new(1, -36, 0, 35),
					UDim2.fromOffset(18, 240),
					12,
					C.muted
				)
			else
				text(
					genericParent,
					L10n.text("Text.3de2c721ad9a"),
					UDim2.new(1, -36, 0, 55),
					UDim2.fromOffset(18, 182),
					16,
					C.orange
				)
			end
			button(
				genericParent,
				"BrowseCatalog",
				L10n.text("Text.c94795ca81cb"),
				UDim2.new(1, -36, 0, 44),
				UDim2.fromOffset(18, 286),
				function()
					panel = "Catalog"
					renderPanel()
				end,
				true
			)
		end
	end
	local renderedPanel: string? = nil
	renderPanel = function()
		local scrollPositions: { [string]: Vector2 } = {}
		if renderedPanel == panel then
			for _, child in modal:GetDescendants() do
				if child:IsA("ScrollingFrame") then
					scrollPositions[child.Name] = child.CanvasPosition
				end
			end
		end
		renderPanelContent()
		if deferredPanelRender then
			return
		end
		renderedPanel = panel
		for _, child in modal:GetDescendants() do
			if child:IsA("ScrollingFrame") and scrollPositions[child.Name] then
				child.CanvasPosition = scrollPositions[child.Name]
			end
		end
	end
	dealerUI = DealerScreens.create(player, request, function()
		panel = nil
		modal.Visible = false
	end)
	schoolUI = SchoolScreens.create(player, request, function()
		panel = nil
		modal.Visible = false
	end)
	civicUI = CivicScreens.create(player, {
		audioPreferences = audioPreferences,
		request = request,
		map = function()
			if hud then
				hud.map()
			end
		end,
		navigate = function(target, caption)
			navTarget, navTitle = target, caption
		end,
		quest = function()
			if hud then
				hud.quest()
			end
		end,
		closeLegacy = function()
			panel = nil
			modal.Visible = false
		end,
	})
	hud = GameplayHUD.create(gui, player, {
		request = request,
		navigate = function(target, caption)
			navTarget, navTitle = target, caption
		end,
		panelOpen = function()
			return modal.Visible
		end,
		closePanel = function()
			civicUI.close()
			panel = nil
			modal.Visible = false
		end,
		openPhone = function()
			panel = nil
			modal.Visible = false
			if state then
				civicUI.open("Phone", state)
			end
		end,
	})
	local prompts: { [ProximityPrompt]: boolean } = {}
	local function filterPrompt(instance: Instance)
		if not instance:IsA("ProximityPrompt") or not instance.Parent then
			return
		end
		prompts[instance] = true
		if instance:GetAttribute("RetiredCityBinding") == true then
			instance.Enabled = false
			return
		end
		if
			instance:GetAttribute("CourierDelivery")
			or string.sub(instance.Parent.Name, 1, 9) == "Delivery_"
		then
			instance.Enabled = state ~= nil
				and state.Order ~= nil
				and instance.Name == state.Order.Address
				-- Flat orders are handed over upstairs; the porch door is the prompt here.
				and state.Order.Apartment == nil
		elseif type(instance:GetAttribute("CourierPriorityAddress")) == "string" then
			instance.Enabled = not (
				state ~= nil
				and state.Order ~= nil
				and state.Order.Address == instance:GetAttribute("CourierPriorityAddress")
			)
		elseif instance.Name == "BankOperator" then
			instance.Enabled = state ~= nil
				and state.CivicFlow ~= nil
				and state.CivicFlow.Stage == "BankCalled"
		elseif instance.Name == "Bank" and instance.Parent.Name == "QueueTerminal" then
			local stage = state and state.CivicFlow and state.CivicFlow.Stage
			instance.Enabled = stage ~= "BankCalled"
				and stage ~= "BankDesign"
				and stage ~= "BankSign"
		elseif instance.Name == "Depot" then
			-- Once hired, the manager manages the shift; "Become a courier" no longer fits.
			local hired = instance:GetAttribute("HiredActionText")
			if type(hired) ~= "string" then
				instance:SetAttribute("HireActionText", instance.ActionText)
				hired = L10n.source("PX.Prompt.DepotShiftVerb")
				instance:SetAttribute("HiredActionText", hired)
			end
			local hire = instance:GetAttribute("HireActionText")
			instance.ActionText = if state and state.Job
				then hired :: string
				else (if type(hire) == "string" then hire else instance.ActionText)
		elseif instance.Name == "EnterDriver" then
			local car = instance.Parent.Parent
			if car and car:IsA("Model") then
				instance.Enabled = car:GetAttribute("OwnerUserId") == player.UserId
			end
		end
	end
	bind(workspace.DescendantAdded, filterPrompt)
	bind(workspace.DescendantRemoving, function(instance: Instance)
		if instance:IsA("ProximityPrompt") then
			prompts[instance] = nil
		end
	end)
	for _, object in workspace:GetDescendants() do
		filterPrompt(object)
	end
	local received = false
	bind(actions.OnClientEvent, function(action, value, languageRevision, profileGeneration)
		if action == "LanguageSaved" then
			Language.sync(value, languageRevision, profileGeneration)
		end
		if action == "AudioMixSaved" then
			audioPreferences.sync(value)
		end
	end)
	bind(events.OnClientEvent, function(wire)
		if wire.Ready and wire.Language then
			Language.sync(wire.Language, wire.LanguageRevision, wire.ProfileRevision)
		end
		local snapshot = SnapshotText.read(wire)
		if snapshot.AudioMix then
			audioPreferences.sync(snapshot.AudioMix)
		end
		local revision = if snapshot.Ready then snapshot.ProfileRevision or 0 else profileRevision
		if snapshot.Ready and profileRevision ~= nil and revision ~= profileRevision then
			gui:Destroy() -- existing teardown disconnects input, GPS, rewards and all screens
			task.defer(function()
				if not cityRegistry then
					require(script.Parent.Parent.world.ArrivalCamera).start()
				end
				Controller.start()
			end)
			return
		end
		profileRevision = revision
		-- Late poll replies must preserve another panel's confirmation/selections.
		if snapshot.TransitRefresh and (panel ~= "Transit" or not modal.Visible) then
			if state and state.Transit and state.Transit.Ride then
				-- Keep the passenger controls/next stop current with the phone shut,
				-- without rebuilding whichever confirmation the player is using.
				state.Transit = snapshot.Transit
				passengerView.update(state)
			end
			return
		end
		if snapshot.TransitRefresh and state and not snapshot.Notice then
			snapshot.Notice = state.Notice
		end
		if snapshot.Panel == "Transit" then
			lastTransitRefresh = os.clock()
		end
		if
			snapshot.Exam
			and snapshot.Exam.Phase == "Practice"
			and (not state or not state.Exam or state.Exam.Phase ~= "Practice")
		then
			panel = nil
			modal.Visible = false
			if schoolUI then
				schoolUI.close()
			end
		end
		local cue = UINotices.cue(state, snapshot)
		if cue then
			Feedback.play(cue)
		end
		if snapshot.Panel and panel and snapshot.Panel ~= panel and modal.Visible then
			Feedback.play("UISwipe")
		end
		received, state, lastWire = true, snapshot, wire
		roadHud(snapshot.RoadOrder)
		passengerView.update(snapshot)
		civicUI.update(snapshot)
		dealerUI.update(snapshot)
		if snapshot.TestDrive or snapshot.Refuel then
			panel = nil
			modal.Visible = false
			dealerUI.close()
		end
		-- The mission card introduces the tutorial; the station view stays unobstructed.
		if snapshot.Panel and civicUI.open(snapshot.Panel, snapshot) then
			panel = nil
			modal.Visible = false
		elseif snapshot.Panel then
			civicUI.close()
			panel = snapshot.Panel
			local character = player.Character
			local openedAt = if character
				then character:FindFirstChild("HumanoidRootPart") :: BasePart?
				else nil
			panelOrigin = if openedAt then openedAt.Position else nil
		end
		-- Keep the story visible while navigation can follow an active work task.
		local target, label = state.Quest and state.Quest.Target, state.Quest and state.Quest.Title
		local taskData = state.Refuel
			or state.TestDrive
			or state.Order
			or state.FactoryTask
			or state.OccupationTask
			or (state.TransportWork and state.TransportWork.Task)
			or (state.Taxi and state.Taxi.Trip)
			or (state.Transit and state.Transit.Ride)
			or (state.Exam and state.Exam.Phase == "Practice" and state.Exam)
		if taskData then
			target, label = taskData.Target, taskData.Title or taskData.Destination
			if taskData == state.Order and state.Order.Address and taskData.Title then
				-- A bare building name reads like a new quest; say it is a delivery.
				label = L10n.format("PX.DeliverTo", { place = L10n.display(taskData.Title) })
				if taskData.Apartment then
					label ..= " · " .. L10n.format(
						"PX.Apartment",
						{ number = taskData.Apartment, floor = taskData.Floor or 1 }
					)
				end
			end
		end
		if state.CourierReturn and state.Job then
			target, label =
				state.CourierReturn.Target or state.Depot, L10n.text("Text.4726874e8961")
		end
		navTarget, navTitle = target, label or ""
		schoolUI.update(state)
		hud.update(state)
		hud.destination(navTarget, navTitle)
		local repeatedGoal = snapshot.Notice ~= nil
			and (
				(snapshot.Quest and snapshot.Notice == snapshot.Quest.Title)
				or (taskData and snapshot.Notice == taskData.Title)
			)
		if
			snapshot.Notice
			and not repeatedGoal
			and not snapshot.TransitRefresh
			and not player.PlayerGui:GetAttribute("ArrivalActive")
		then
			hud.notice(snapshot.Notice, 4)
		end
		player.PlayerGui:SetAttribute("ActiveDeliveryAddress", state.Order and state.Order.Address)
		player.PlayerGui:SetAttribute("ActiveDeliveryOrder", state.Order and state.Order.Id)
		for prompt in prompts do
			filterPrompt(prompt)
		end
		renderPanel()
	end)
	local stopLanguage = L10n.changed(function()
		if not lastWire then
			return
		end
		state = SnapshotText.read(lastWire)
		roadHud(state.RoadOrder)
		passengerView.update(state)
		civicUI.language(state)
		dealerUI.update(state)
		schoolUI.update(state)
		hud.update(state)
		if navTitle ~= "" then
			navTitle = L10n.display(navTitle)
			hud.destination(navTarget, navTitle)
		end
		if modal.Visible or panel then
			renderPanel()
		end
	end)
	bind(gui.Destroying, stopLanguage)

	bind(RunService.RenderStepped, function()
		if deferredPanelRender then
			if pointerHeld() then
				releasedFrames = 0
			elseif releasedFrames == 0 then
				-- Allow Up/Activated dispatch to finish before destroying widgets.
				releasedFrames = 1
			else
				renderPanel()
			end
		end
	end)
	local elapsed = 0
	bind(RunService.Heartbeat, function(dt)
		elapsed += dt
		if elapsed < 0.2 then
			return
		end
		elapsed = 0
		-- Usually handled on overlay transitions; this also captures a singleton
		-- that Roblox initializes after an already-open panel, without rewriting
		-- either Enabled property on every layout update.
		syncChatOverlay()
		local origin = panelOrigin
		if
			origin
			and (modal.Visible or (panel == "School" and player.PlayerGui:GetAttribute(
				"SchoolOverlay"
			)))
			and (
				panel == "Depot"
				or panel == "Factory"
				or panel == "School"
				or panel == "Dealer"
				or panel == "Garage"
				or panel == "Passport"
				or panel == "Bank"
				or panel == "PhoneShop"
			)
		then
			local character = player.Character
			local root = if character
				then character:FindFirstChild("HumanoidRootPart") :: BasePart?
				else nil
			if root and (root.Position - origin).Magnitude > 30 then
				if panel == "School" then
					schoolUI.close()
				end
				panel = nil
				modal.Visible = false
			end
		end
		if
			(
				(panel == "Transit" and modal.Visible)
				or (state and state.Transit and state.Transit.Ride)
			)
			and not player.PlayerGui:GetAttribute("CityMapOpen")
			and state
			and state.Ready
			and os.clock() - lastTransitRefresh >= 2
		then
			lastTransitRefresh = os.clock()
			request("TransitRefresh")
		end
		if gui.AbsoluteSize.X >= 240 and gui.AbsoluteSize.Y >= 160 then
			local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
			local touch = UserInputService.TouchEnabled
			local actionGui = player.PlayerGui:FindFirstChild("ContextActionGui")
			local actionFrame = actionGui and actionGui:FindFirstChild("ContextButtonFrame")
			if actionFrame and actionFrame:IsA("GuiObject") then
				actionFrame.Visible = not ModalState.blocked(player.PlayerGui)
			end
			local modalWidth = math.min(420, width - 32)
			local authoredHeight = if panel == "Dealer" or panel == "Garage" then 350 else 300
			local modalHeight = if touch
				then math.min(authoredHeight, math.max(136, height - 24))
				else authoredHeight
			local fit = if touch then 1 else math.clamp(math.min(width / 1280, height / 720), 1, 2)
			local scale = modal:FindFirstChildOfClass("UIScale")
			if not scale then
				scale = Instance.new("UIScale")
				scale.Parent = modal
			end
			scale.Scale = fit
			modalTouchFit = fit
			if touch then
				local minimum = math.ceil(48 / math.max(0.5, fit))
				for _, entry in modalTouchButtons do
					if entry.Button.Parent then
						entry.Button.Size = UDim2.new(
							entry.Size.X.Scale,
							entry.Size.X.Offset,
							0,
							math.max(minimum, entry.Size.Y.Offset)
						)
					end
				end
			end
			modal.Size, modal.Position =
				UDim2.fromOffset(modalWidth, modalHeight),
				UDim2.new(0.5, -modalWidth * fit / 2, 0.5, -modalHeight * fit / 2)
			if
				genericModalContent
				and panel == "Depot"
				and state
				and state.Job
				and genericModalNarrow ~= (touch and modalWidth < 380)
			then
				renderPanel()
			end
			gui.Enabled = player.PlayerGui:GetAttribute("PhotoOverlay") ~= true
		end

		local onRoute = state
			and (
				state.Order
				or state.FactoryTask
				or state.OccupationTask
				or state.TransportWork
				or state.TestDrive
				or state.Refuel
				or state.Exam
				or (state.Transit and state.Transit.Ride)
			)
		if state and state.Quest and not onRoute then
			navTarget, navTitle = state.Quest.Target, state.Quest.Title
		end
		local displayTarget, displayTitle = navTarget, navTitle
		local requested = player.PlayerGui:GetAttribute("WeekendDirections")
		if requested then
			local city = workspace:FindFirstChild("City")
			local runtime = city and city:FindFirstChild("HandBuiltGameplay")
			local event = runtime and runtime:FindFirstChild("WeekendActivities")
			local step = (player:GetAttribute("WeekendSteps") or 0) + 1
			if
				event
				and event:GetAttribute("EventStart") == requested
				and event:GetAttribute("Phase") == "Active"
				and step <= 3
			then
				local stop = event:GetAttribute("Stop" .. step)
				local id = event:GetAttribute("EventId")
				if typeof(stop) == "Vector3" and typeof(id) == "string" then
					displayTarget, displayTitle = stop, L10n.text("PX." .. id)
					if id ~= "Race" and id ~= "NightTram" then
						displayTitle ..= " · " .. step .. "/3"
					end
				end
			else
				player.PlayerGui:SetAttribute("WeekendDirections", nil)
			end
		end
		local partyPoint = player:GetAttribute("CelebrationDestination")
		if
			typeof(partyPoint) == "Vector3"
			and not onRoute
			and not requested
			and not player:GetAttribute("InteriorId")
		then
			local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local partyKind = player:GetAttribute("CelebrationKind")
			if
				hrp
				and hrp:IsA("BasePart")
				and (hrp.Position - partyPoint).Magnitude > 15
				and typeof(partyKind) == "string"
			then
				displayTarget, displayTitle = partyPoint, L10n.text("Party." .. partyKind)
			end
		end
		if state and state.Quest then
			local room = player:GetAttribute("InteriorId")
			if state.Quest.WaypointRoom ~= room and displayTarget == state.Quest.Target then
				-- Room replication and the fresh state snapshot may arrive on adjacent frames.
				displayTarget = nil
			end
			player.PlayerGui:SetAttribute("QuestMarkerPosition", displayTarget)
			local bankWindow = room == "Bank"
				and state.Quest.Id == "Bank"
				and state.CivicFlow
				and state.CivicFlow.Ticket
				and displayTarget == state.Quest.Target
			player.PlayerGui:SetAttribute(
				"QuestMarkerTitle",
				if bankWindow then L10n.text("Text.fdc604d4a613") else displayTitle
			)
			player.PlayerGui:SetAttribute("QuestMarkerIcon", state.Quest.Icon)
			player.PlayerGui:SetAttribute("QuestMarkerInside", room ~= nil)
		end
		if hud then
			hud.destination(displayTarget, displayTitle)
		end
	end)
	task.spawn(function()
		while gui.Parent and not received do
			actions:FireServer("Ready")
			task.wait(1.5)
		end
	end)
end

return Controller
