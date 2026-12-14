--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local UI = script.Parent.Parent.ui
local E = require(UI.Elements)
local Journal = require(UI.QuestJournalFrame)
local Button = require(UI.Button)
local Icons = require(UI.HUDIcons)
local Layout = require(UI.HUDLayout)
local ModalState = require(UI.ModalState)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)
local RewardQueue = require(UI.RewardQueue)
local LiveMap = require(script.Parent.LiveMap)
local Markers = require(script.Parent.Parent.world.MarkerController)
local Picture = require(UI.Icon)
local Pages = require(game:GetService("ReplicatedStorage").Shared.civic.PhoneActions)
local HUD = {}
function HUD.create(gui: ScreenGui, player: Player, callbacks: any): any
	local state: any = nil
	local destination: Vector3? = nil
	local destinationTitle = ""
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local canvas = E.frame(gui, "HUDCanvas", UDim2.new(), UDim2.fromScale(1, 1))
	local function hudCard(name: string): Frame
		local frame = E.frame(canvas, name, UDim2.new(), UDim2.fromOffset(50, 34), Theme.Colors.HUD)
		frame.BackgroundTransparency = Theme.Glass.HUD
		E.corner(frame, 12)
		-- Dark glass: a hairline rim keeps the card readable over bright snow or sky.
		local rim = Instance.new("UIStroke")
		rim.Color, rim.Transparency, rim.Thickness = Color3.new(1, 1, 1), 0.88, 1
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		rim.Parent = frame
		return frame
	end
	local summary = hudCard("MoneyLevel")
	Picture.create(summary, "Money", 8, 8, 24)
	-- Level progress: a thin bar along the bottom edge of the money card.
	local xpTrack = E.frame(
		summary,
		"XPTrack",
		UDim2.new(0, 10, 1, -5),
		UDim2.new(1, -20, 0, 2),
		Color3.new(1, 1, 1)
	)
	xpTrack.BackgroundTransparency = 0.86
	E.corner(xpTrack, 2)
	local xpFill =
		E.frame(xpTrack, "XPFill", UDim2.new(), UDim2.fromScale(0, 1), Theme.Colors.HUDAccessory)
	E.corner(xpFill, 2)
	local shownProgress = -1
	local balance = E.label(summary, "", 38, 0, 96, 38, 17, Theme.Colors.Money, Theme.Fonts.Numbers)
	balance.Name = "Balance"
	local level =
		E.label(summary, "", 119, 0, 52, 34, 14, Theme.Colors.HUDAccessory, Theme.Fonts.Strong)
	level.Name = "Level"
	-- Level reads as a quiet outlined badge next to the money.
	level.BackgroundTransparency, level.BackgroundColor3 = 0.82, Theme.Colors.HUDAccessory
	level.TextColor3, level.TextXAlignment = Theme.Colors.HUDAccessory, Enum.TextXAlignment.Center
	E.corner(level, 8)
	local clock = E.label(summary, "", 5, 0, 54, 34, 14, Theme.Colors.HUDMuted, Theme.Fonts.Strong)
	clock.Name = "CityClock"
	E.corner(clock, 8)
	local quest = hudCard("CurrentQuest")
	local stripe = E.frame(
		quest,
		"AccentStripe",
		UDim2.fromOffset(0, 10),
		UDim2.new(0, 3, 1, -20),
		Theme.Colors.HUDAccessory
	)
	E.corner(stripe, 2)
	-- The goal's own picture (passport, bank, parcel) instead of a generic flag.
	local questTile = E.frame(
		quest,
		"QuestTile",
		UDim2.new(0, 7, 0.5, -17),
		UDim2.fromOffset(34, 34),
		Theme.Colors.HUDAccessory
	)
	questTile.BackgroundTransparency = 0.86
	E.corner(questTile, 10)
	local questPicture: Frame? = nil
	local questPictureKind = ""
	local function setQuestPicture(kind: string)
		if kind == questPictureKind then
			return
		end
		questPictureKind = kind
		if questPicture then
			questPicture:Destroy()
		end
		questPicture = Picture.create(questTile, kind, 4, 4, 26)
	end
	setQuestPicture("Quest")
	local title = E.label(quest, "", 34, 0, 145, 44, 15, Theme.Colors.HUDText, Theme.Fonts.Strong)
	title.Name, title.TextWrapped, title.TextTruncate = "QuestTitle", false, Enum.TextTruncate.AtEnd
	local distance =
		E.label(quest, "", 0, 0, 58, 44, 14, Theme.Colors.HUDAccessory, Theme.Fonts.Strong)
	distance.Name, distance.TextXAlignment = "Distance", Enum.TextXAlignment.Right
	-- A second line says what to do in plain words ("Visit the passport desk.").
	local hint = E.label(quest, "", 48, 28, 145, 36, 13, Theme.Colors.HUDMuted, Theme.Fonts.Body)
	hint.Name, hint.TextWrapped, hint.TextTruncate = "QuestHint", true, Enum.TextTruncate.AtEnd
	hint.TextYAlignment = Enum.TextYAlignment.Top
	hint.LineHeight = 0.95
	local openQuest = Instance.new("TextButton")
	openQuest.Name, openQuest.Text, openQuest.BackgroundTransparency, openQuest.Size =
		"QuestDetails", "", 1, UDim2.fromScale(1, 1)
	openQuest.Parent = quest
	local map = LiveMap.create(canvas, player)
	local stopMarkers = Markers.start()
	local menuOpen = false
	local function toggleMenu(value: boolean)
		menuOpen = value
		player.PlayerGui:SetAttribute("HudMenuOpen", value)
	end
	local function barButton(name: string, icon: string, action: () -> ()): TextButton
		local b = Button.create(canvas, "", UDim2.new(), UDim2.fromOffset(48, 48), action, true)
		b.Name, b.BackgroundColor3 = name, Theme.Colors.HUD
		local face = b:FindFirstChild("Face") :: Frame
		face.BackgroundTransparency = Theme.Glass.HUD
		local round = face:FindFirstChildOfClass("UICorner")
		if round then
			round.CornerRadius = UDim.new(0.5, 0)
		end
		local sheen = face:FindFirstChildOfClass("UIGradient")
		if sheen then
			sheen:Destroy()
		end
		Icons.create(face, icon, 13, 13, 22, Theme.Colors.HUDText)
		return b
	end
	local phone = barButton("Phone", "Phone", function()
		toggleMenu(false)
		callbacks.openPhone()
	end)
	local menu = barButton("Menu", "Menu", function()
		toggleMenu(not menuOpen)
	end)
	local popup = hudCard("MenuActions")
	popup.ZIndex, popup.Visible = 20, false
	local menuList = Instance.new("ScrollingFrame")
	menuList.Name, menuList.Size, menuList.CanvasSize =
		"MenuList", UDim2.fromScale(1, 1), UDim2.new()
	menuList.BackgroundTransparency, menuList.BorderSizePixel, menuList.ScrollBarThickness = 1, 0, 4
	menuList.AutomaticCanvasSize, menuList.Parent = Enum.AutomaticSize.Y, popup
	local menuLayout = Instance.new("UIListLayout")
	menuLayout.Padding, menuLayout.SortOrder, menuLayout.Parent =
		UDim.new(0, 4), Enum.SortOrder.LayoutOrder, menuList
	local menuPad = Instance.new("UIPadding")
	menuPad.PaddingTop, menuPad.PaddingBottom, menuPad.PaddingLeft, menuPad.PaddingRight =
		UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 6), UDim.new(0, 1)
	menuPad.Parent = menuList
	local menuRows = {}
	local function menuItem(id: string, key: string, order: number, action: () -> ())
		local b = Button.create(
			menuList,
			L10n.text(key),
			UDim2.new(),
			UDim2.new(1, -5, 0, 48),
			function()
				toggleMenu(false)
				action()
			end,
			true
		)
		b.Name, b.LayoutOrder = id, order
		b.BackgroundColor3, b.TextSize = Theme.Colors.Raised, 16
		menuRows[b] = key
		-- Picture on the left, words left-aligned: scannable before the child can read.
		local pictures = {
			Map = "Map",
			Tasks = "Quest",
			Help = "Level",
			LeaveRoom = "Exit",
		}
		local face = b:FindFirstChild("Face")
		local caption = face and face:FindFirstChild("Caption")
		local glyphs = { AudioSettings = "⚙️", Friends = "👥" }
		if face and caption and caption:IsA("TextLabel") and (pictures[id] or glyphs[id]) then
			if pictures[id] then
				Picture.create(face, pictures[id], 10, 10, 28)
			else
				local glyph =
					E.label(face, glyphs[id], 8, 0, 32, 48, 22, Theme.Colors.Ink, Theme.Fonts.Body)
				glyph.Name, glyph.TextXAlignment = "Glyph", Enum.TextXAlignment.Center
				glyph:SetAttribute("LocalizationVerbatim", true)
			end
			caption.Position, caption.Size = UDim2.fromOffset(48, 0), UDim2.new(1, -56, 1, 0)
			caption.TextXAlignment = Enum.TextXAlignment.Left
		end
		return b
	end
	menuItem("Map", "Hud.Map", 1, map.open)
	local overlay: Frame? = nil
	local function closeQuest()
		if overlay then
			overlay:Destroy()
			overlay = nil
		end
	end
	local function details()
		if not state or not state.Quest then
			return
		end
		closeQuest()
		callbacks.closePanel()
		overlay = E.frame(
			gui,
			"QuestOverlay",
			UDim2.fromScale(0, 0),
			UDim2.fromScale(1, 1),
			Theme.Colors.Scrim
		)
		overlay.ZIndex, overlay.BackgroundTransparency, overlay.Active = 60, 0.5, true
		local card, list = Journal.create(overlay)
		local heading = E.label(
			card,
			L10n.text("Text.a39e986c0b35"),
			20,
			8,
			1,
			48,
			25,
			Theme.Colors.Ink,
			Theme.Fonts.Heading
		)
		heading.Size = UDim2.new(1, -94, 0, 48)
		local close = Button.create(
			card,
			"×",
			UDim2.new(1, -62, 0, 10),
			UDim2.fromOffset(48, 48),
			closeQuest,
			true
		)
		close.Name = "CloseQuest"
		local q = state.Quest
		E.label(list, q.Title, 0, 0, 1, 32, 20, Theme.Colors.Ink, Theme.Fonts.Strong)
		E.label(list, q.Text, 0, 34, 1, 42, 16, Theme.Colors.Muted)
		Button.create(
			list,
			L10n.text("Text.b26be5210e94"),
			UDim2.fromOffset(0, 82),
			UDim2.new(1, -10, 0, 48),
			function()
				destination, destinationTitle = q.Target, q.Title
				callbacks.navigate(destination, destinationTitle)
				closeQuest()
			end
		)
		local y = 140
		if q.Id == "FirstJob" then
			Button.create(
				list,
				L10n.text("Text.babd80d5a253"),
				UDim2.fromOffset(0, y),
				UDim2.new(1, -10, 0, 48),
				function()
					destination, destinationTitle = state.Factory, L10n.text("Text.06629fd2c5d7")
					closeQuest()
				end,
				true
			)
			y += 58
		end
		if q.CanLater then
			Button.create(
				list,
				L10n.text("Text.f6d32fef1c3a"),
				UDim2.fromOffset(0, y),
				UDim2.new(1, -10, 0, 48),
				function()
					callbacks.request("QuestLater", q.Id)
					closeQuest()
				end,
				true
			)
			y += 62
		end
		local currentShown = false
		for _, chapter in q.Chapters do
			-- Done steps fade back, the current one is highlighted, later ones stay quiet.
			local current = not chapter.Done and not currentShown
			currentShown = currentShown or current
			E.label(
				list,
				(if chapter.Done then "✓  " elseif current then "•  " else "    ")
					.. chapter.Title,
				0,
				y,
				1,
				30,
				16,
				if chapter.Done
					then Theme.Colors.Muted
					elseif current then Theme.Colors.AccentEdge
					else Theme.Colors.Ink,
				if current then Theme.Fonts.Heading else Theme.Fonts.Strong
			)
			y += 34
			if chapter.Skipped and not chapter.Done then
				Button.create(
					list,
					L10n.text("Text.02dbadc5e5a9"),
					UDim2.fromOffset(0, y),
					UDim2.new(1, -10, 0, 48),
					function()
						callbacks.request("QuestResume", chapter.Id)
						closeQuest()
					end,
					true
				)
				y += 58
			end
		end
		for _, item in list:GetChildren() do
			if item:IsA("GuiObject") then
				item.LayoutOrder = item.Position.Y.Offset
				if item:IsA("TextLabel") then
					item.Size = UDim2.new(1, -10, 0, item.Size.Y.Offset)
					item.TextWrapped, item.AutomaticSize = true, Enum.AutomaticSize.Y
				end
			end
		end
		local rows = Instance.new("UIListLayout")
		rows.SortOrder, rows.Padding, rows.Parent = Enum.SortOrder.LayoutOrder, UDim.new(0, 6), list
		list.CanvasSize, list.AutomaticCanvasSize = UDim2.new(), Enum.AutomaticSize.Y
		Motion.enter(card)
	end
	openQuest.Activated:Connect(details)
	menuItem("Tasks", "Hud.Tasks", 2, details)
	local function openPage(id: string)
		closeQuest()
		Pages.open(player.PlayerGui, id)
	end
	for i, row in
		{
			{ "AudioSettings", "PX.Settings" },
			{ "Help", "PX.Help" },
			{ "Friends", "PX.Friends" },
		}
	do
		menuItem(row[1], row[2], i + 2, function()
			openPage(row[1])
		end)
	end
	local leave = menuItem("LeaveRoom", "PX.Exit", 6, function()
		local remote = game:GetService("ReplicatedStorage"):FindFirstChild("InteriorInteraction")
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer("LeaveRoom")
		end
	end)
	local dailyChip = Button.create(
		canvas,
		L10n.text("Today.Title"),
		UDim2.new(),
		UDim2.fromOffset(118, 48),
		function()
			toggleMenu(false)
			openPage("Daily")
		end,
		true
	)
	dailyChip.Name, dailyChip.TextSize = "DailyGoals", 14
	dailyChip.BackgroundColor3 = Theme.Colors.HUD
	dailyChip.Face.BackgroundTransparency = Theme.Glass.HUD
	-- Hunger: a food chip under the daily goals. Green when full, red and pulsing when
	-- it is time to eat. Tapping it explains where to buy food.
	local hunger =
		E.frame(canvas, "Hunger", UDim2.new(), UDim2.fromOffset(118, 30), Theme.Colors.HUD)
	hunger.BackgroundTransparency = Theme.Glass.HUD
	E.corner(hunger, 10)
	local hungerIcon =
		E.label(hunger, "🍕", 6, 0, 22, 30, 16, Theme.Colors.HUDText, Theme.Fonts.Strong)
	hungerIcon.TextXAlignment = Enum.TextXAlignment.Center
	local hungerTrack = E.frame(
		hunger,
		"Track",
		UDim2.fromOffset(32, 11),
		UDim2.new(1, -78, 0, 8),
		Theme.Colors.Raised
	)
	E.corner(hungerTrack, 4)
	local hungerFill =
		E.frame(hungerTrack, "Fill", UDim2.new(), UDim2.fromScale(1, 1), Theme.Colors.HUDAccessory)
	E.corner(hungerFill, 4)
	local hungerValue =
		E.label(hunger, "", 0, 0, 40, 30, 14, Theme.Colors.HUDText, Theme.Fonts.Numbers)
	hungerValue.AnchorPoint, hungerValue.Position = Vector2.new(1, 0), UDim2.new(1, -6, 0, 0)
	hungerValue.TextXAlignment = Enum.TextXAlignment.Right
	local hungerTap = Instance.new("TextButton")
	hungerTap.Name, hungerTap.Text, hungerTap.BackgroundTransparency, hungerTap.Size =
		"HungerHelp", "", 1, UDim2.fromScale(1, 1)
	hungerTap.Parent = hunger
	local hungerWarned = false
	local function hungerToast()
		require(script.Parent.Parent.ui.Toast).create(gui, L10n.text("PX.HungryHint"), 6)
	end
	hungerTap.Activated:Connect(hungerToast)
	local emotes = barButton("Emotes", "Emotes", function()
		openPage("Emotes")
	end)
	local pageListener = Pages.connect(player.PlayerGui, function(page)
		if page == "Journal" then
			details()
		elseif page == "Map" then
			map.open()
		end
	end)
	local rewards = RewardQueue.create(gui, callbacks.request, function()
		return player.PlayerGui:GetAttribute("DealerOverlay") == true
			or player.PlayerGui:GetAttribute("ArrivalActive") == true
			or player.PlayerGui:GetAttribute("WelcomeTourActive") == true
			or player.PlayerGui:GetAttribute("CivicOverlay") == true
			or overlay ~= nil
			or callbacks.panelOpen()
			or player.PlayerGui:GetAttribute("CityMapOpen") == true
	end)
	local offeredDay: number? = nil
	local observedMarks: any = nil
	local newsDay: number? = nil
	local lastBalance: number? = nil
	local cancelCount: (() -> ())? = nil
	local function taskCue(): any
		if not state then
			return nil
		end
		return state.Refuel
			or state.TestDrive
			or (state.Exam and state.Exam.Phase == "Practice" and state.Exam)
			or state.Order
			or state.FactoryTask
			or state.OccupationTask
			or (state.TransportWork and state.TransportWork.Task)
			or (state.Taxi and state.Taxi.Trip)
	end
	local function cueText(task: any): string
		if state.TestDrive then
			local n = math.max(0, math.ceil(state.TestDrive.EndsAt - workspace:GetServerTimeNow()))
			return string.format(L10n.text("Text.f356cf57324d"), math.floor(n / 60), n % 60)
		end
		if state.Refuel then
			return L10n.text("Text.1f64ab005239") .. math.round(state.Refuel.Progress * 100) .. "%"
		end
		local text = task.Title or task.Destination or L10n.text("Text.a91309e78c3a")
		if task == state.Order and task.Address and task.Title then
			-- A bare building name ("Training workshop") reads like a new quest to a child.
			text = L10n.format("PX.DeliverTo", { place = L10n.display(task.Title) })
			if task.Apartment then
				text ..= " · " .. L10n.format(
					"PX.Apartment",
					{ number = task.Apartment, floor = task.Floor or 1 }
				)
			end
		end
		if state.Job and state.CourierProgress then
			return string.format("%s · %d/10", text, state.CourierProgress)
		end
		return text
	end
	local api = {}
	api.notice = rewards.notice
	function api.update(snapshot: any)
		local priorQuest = state and state.Quest and state.Quest.Id
		state = snapshot
		local today = state.DailyQuests and state.DailyQuests.Today
		if today and observedMarks then
			for id in today.Marks do
				if not observedMarks[id] then
					rewards.notice(
						L10n.format("Today.NewMark", { badge = L10n.text("Badge." .. id) }),
						3.3,
						"Reward"
					)
				end
			end
		end
		if state.Ready then
			observedMarks = if today then today.Marks else {}
		end
		if today and state.CityNews and newsDay ~= today.Day then
			newsDay = today.Day
			rewards.notice(require(script.Parent.CityNews).summary(state.CityNews), 4.5)
		end
		map.state(snapshot)
		if state.Quest and priorQuest ~= state.Quest.Id then
			destination, destinationTitle = state.Quest.Target, state.Quest.Title
			closeQuest()
		end
		if state.Ready then
			if lastBalance ~= state.Balance then
				if cancelCount then
					cancelCount()
				end
				cancelCount =
					Motion.count(balance, lastBalance or state.Balance, state.Balance, L10n.money)
				lastBalance = state.Balance
			end
			level.Text = L10n.text("Hud.Level")
				.. " "
				.. tostring(state.Career and state.Career.Level or 1)
			local progress = math.clamp(state.Career and state.Career.Progress or 0, 0, 1)
			if progress ~= shownProgress then
				-- A level-up resets the bar; fill from empty instead of sliding back.
				if progress < shownProgress then
					xpFill.Size = UDim2.fromScale(0, 1)
				end
				shownProgress = progress
				game:GetService("TweenService")
					:Create(
						xpFill,
						TweenInfo.new(0.6, Enum.EasingStyle.Quad),
						{ Size = UDim2.fromScale(progress, 1) }
					)
					:Play()
			end
		else
			balance.Text = L10n.text("Text.2b8bfb293fef")
		end
		local task = taskCue()
		local showTask = task ~= nil
		title.Text = if showTask
			then cueText(task)
			else state.Quest and state.Quest.Title or L10n.text("Text.b3133f084796")
		rewards.update(state.QuestRewards)
	end
	function api.destination(target: Vector3?, caption: string?)
		destination, destinationTitle = target, caption or ""
	end
	function api.quest()
		details()
	end
	function api.map()
		closeQuest()
		callbacks.closePanel()
		map.open()
	end
	local elapsed = 0
	local connection = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		local size = gui.AbsoluteSize
		if size.X < 240 or size.Y < 160 then
			return
		end
		local l = Layout.measure(size.X, size.Y, Input.TouchEnabled)
		local wide = size.X >= 900
		summary.Position, summary.Size =
			UDim2.fromOffset(l.margin, l.margin), UDim2.fromOffset(l.info, l.infoH)
		clock.Visible = true
		clock.Position = if wide
			then UDim2.fromOffset(l.info - 56, 0)
			else UDim2.fromOffset(l.mapSize + l.gap, l.mapY - l.margin)
		clock.Size = UDim2.fromOffset(51, if wide then l.infoH else 24)
		clock.TextXAlignment = Enum.TextXAlignment.Center
		clock.BackgroundColor3, clock.BackgroundTransparency =
			Theme.Colors.HUD, if wide then 1 else Theme.Glass.HUD
		clock.Text = string.sub(game.Lighting.TimeOfDay, 1, 5)
		balance.Size = UDim2.fromOffset(if wide then 92 else 86, l.infoH)
		level.Position = UDim2.fromOffset(if wide then 126 else 124, 9)
		level.Size = UDim2.fromOffset(if wide then 46 else 52, 22)
		quest.Size, quest.Position =
			UDim2.fromOffset(l.questWidth, l.questH), UDim2.fromOffset(l.questX, l.questY)
		phone.Position, menu.Position =
			UDim2.fromOffset(l.phoneX, l.margin), UDim2.fromOffset(l.menuX, l.margin)
		-- The phone button appears once a phone is bought in «Связист».
		phone.Visible = state ~= nil and state.Civic ~= nil and state.Civic.Phone == true
		map.card.Size, map.card.Position =
			UDim2.fromOffset(l.mapSize, l.mapSize), UDim2.fromOffset(l.margin, l.mapY)
		map.gps.Size, map.gps.Position =
			UDim2.fromOffset(l.mapSize, l.gpsH), UDim2.fromOffset(l.margin, l.gpsY)
		local panelY = l.margin + l.button + l.gap
		leave.Visible = player:GetAttribute("InteriorId") ~= nil
		local popupHeight =
			math.min(if leave.Visible then 6 * 52 + 12 else 5 * 52 + 12, size.Y - panelY - 12)
		popup.Position, popup.Size =
			UDim2.new(1, -l.margin - 200, 0, panelY), UDim2.fromOffset(200, popupHeight)
		dailyChip.Position =
			UDim2.fromOffset(l.margin + l.mapSize + l.gap, l.mapY + (if wide then 0 else 26))
		-- On phones the chip must stay left of the quest bar and the toasts below it.
		local chipX = l.margin + l.mapSize + l.gap
		-- Both chips stay left of the quest card, whatever the radar size.
		local chipWidth = math.clamp(l.questX - chipX - 8, 64, 118)
		dailyChip.Size = if wide
			then UDim2.fromOffset(chipWidth, 48)
			else UDim2.fromOffset(chipWidth, 36)
		local today = state and state.DailyQuests and state.DailyQuests.Today
		dailyChip.Visible = today ~= nil
			and not menuOpen
			and not player.PlayerGui:GetAttribute("TransitDoorAction")
		local full = player:GetAttribute("Hunger")
		hunger.Visible = type(full) == "number"
			and not menuOpen
			and not player.PlayerGui:GetAttribute("TransitDoorAction")
		if hunger.Visible then
			-- Under the GPS strip, in the radar column; on short screens next to the radar.
			local underGps = l.gpsY + l.gpsH + l.gap
			local chipW
			if underGps + 30 <= l.pedalY - l.gap then
				chipW = l.mapSize
				hunger.Position = UDim2.fromOffset(l.margin, underGps)
			else
				chipW = dailyChip.Size.X.Offset
				local below = if dailyChip.Visible
					then dailyChip.Position.Y.Offset + dailyChip.Size.Y.Offset + 6
					else dailyChip.Position.Y.Offset
				hunger.Position = UDim2.fromOffset(chipX, below)
			end
			hunger.Size = UDim2.fromOffset(chipW, 30)
			hungerValue.Visible = chipW >= 110
			hungerTrack.Size = if chipW >= 110
				then UDim2.new(1, -78, 0, 8)
				else UDim2.new(1, -40, 0, 8)
			local value = math.clamp(full :: number, 0, 100)
			hungerFill.Size = UDim2.fromScale(value / 100, 1)
			hungerFill.BackgroundColor3 = if value > 50
				then Theme.Colors.HUDAccessory
				elseif value > 25 then Theme.Colors.Warning
				else Theme.Colors.Danger
			hungerValue.Text = tostring(value) .. "%"
			hunger.BackgroundColor3 = if value <= 25 and os.clock() % 1 < 0.5
				then Theme.Colors.DangerSoft
				else Theme.Colors.HUD
			if value <= 25 and not hungerWarned then
				hungerWarned = true
				hungerToast()
			elseif value > 40 then
				hungerWarned = false
			end
		end
		emotes.Position = UDim2.fromOffset(l.menuX, if l.portrait then l.mapY else panelY)
		emotes.Visible = not menuOpen and not player.PlayerGui:GetAttribute("TransitDoorAction")
		popup.Visible = menuOpen
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		map.update(if root then root.CFrame else nil, destination, {})
		local task = taskCue()
		local distanceTarget = destination
		local caption = destinationTitle ~= "" and destinationTitle
			or (task and cueText(task))
			or (state and state.Quest and state.Quest.Title)
			or ""
		if task and (state.TestDrive or state.Refuel) then
			caption = cueText(task)
		end
		title.Text = L10n.display(caption)
		local indoors = player:GetAttribute("InteriorId") ~= nil
			or player:GetAttribute("HomeOwnerId") ~= nil
		-- Inside the building the goal belongs to: no "go outside" and no street distance.
		local entrance = player:GetAttribute("InteriorEntrancePosition")
		local goalHere = indoors
			and distanceTarget ~= nil
			and typeof(entrance) == "Vector3"
			and (Vector3.new(entrance.X, 0, entrance.Z) - Vector3.new(
					distanceTarget.X,
					0,
					distanceTarget.Z
				)).Magnitude
				< 45
		-- Interior rooms sit far below the city; a target down there is in this room.
		local roomGoal = indoors and distanceTarget ~= nil and distanceTarget.Y < -150
		local streetGoal = indoors and not goalHere and not roomGoal
		distance.Text = if goalHere and not roomGoal
			then ""
			elseif streetGoal then L10n.text("Text.a8a515ef44cb")
			elseif root and distanceTarget then L10n.distance(
				(root.Position - distanceTarget).Magnitude * 0.28
			)
			else ""
		local dw = if distance.Text ~= ""
			then math.clamp(distance.TextBounds.X + 12, 55, if streetGoal then 135 else 84)
			else 3
		local questGoal = state ~= nil
			and state.Quest ~= nil
			and not task
			and (destinationTitle == "" or destinationTitle == state.Quest.Title)
		-- Inside the right building the street directions are useless: say who to walk up to.
		local hintText = if questGoal
				and (goalHere or roomGoal)
				and state.Quest.InsideText
			then L10n.display(state.Quest.InsideText)
			elseif questGoal and state.Quest.Text then L10n.display(state.Quest.Text)
			else ""
		hint.Text = hintText
		hint.Visible = hintText ~= ""
		if hint.Visible then
			title.Position = UDim2.fromOffset(48, 6)
			title.Size = UDim2.fromOffset(l.questWidth - 50 - dw, 22)
			hint.Position = UDim2.fromOffset(48, 29)
			hint.Size = UDim2.fromOffset(l.questWidth - 50 - dw, 36)
		else
			title.Position = UDim2.fromOffset(48, 0)
			title.Size = UDim2.fromOffset(l.questWidth - 50 - dw, l.questH)
		end
		setQuestPicture(
			if task and state.Order
				then "Courier"
				elseif task then "Work"
				elseif
					state
					and state.Quest
					and type(state.Quest.Icon) == "string"
				then state.Quest.Icon
				else "Quest"
		)
		distance.Position, distance.Size =
			UDim2.fromOffset(l.questWidth - dw - 5, 0), UDim2.fromOffset(dw, l.questH)
		local doors = player.PlayerGui:GetAttribute("TransitDoorAction") == true
		quest.Visible = not doors and caption ~= ""
		local panelOpen = callbacks.panelOpen() or ModalState.blocked(player.PlayerGui)
		canvas.Visible = not panelOpen and player.PlayerGui:GetAttribute("VehicleMenuOpen") ~= true
		if not canvas.Visible and menuOpen then
			toggleMenu(false)
		end
		map.card.Visible = not panelOpen
		map.gps:SetAttribute("Allowed", not panelOpen)
		rewards.tick()
		if
			today
			and today.Ready
			and offeredDay ~= today.Day
			and canvas.Visible
			and not menuOpen
			and not overlay
			and not player.PlayerGui:GetAttribute("NoticeVisible")
			and not player.PlayerGui:GetAttribute("WelcomeTourActive")
			and not player.PlayerGui:GetAttribute("ArrivalActive")
			and not player.PlayerGui:GetAttribute("DrivingActive")
		then
			offeredDay = today.Day
			openPage("LoginGift")
		end
		player.PlayerGui:SetAttribute("HUDOverlay", overlay ~= nil or rewards.isOpen())
	end)
	local stopLanguage = L10n.changed(function()
		for b, key in menuRows do
			b.Text = L10n.text(key)
		end
		dailyChip.Text = L10n.text("Today.Title")
		if state then
			if cancelCount then
				cancelCount()
			end
			if state.Ready then
				balance.Text = L10n.money(state.Balance)
			end
			api.update(state)
		end
	end)
	local input = Input.InputBegan:Connect(function(key, processed)
		if processed then
			return
		end
		if key.KeyCode == Enum.KeyCode.M and not callbacks.panelOpen() and not rewards.isOpen() then
			closeQuest()
			map.open()
		elseif key.KeyCode == Enum.KeyCode.Escape then
			toggleMenu(false)
			closeQuest()
		end
	end)
	function api.destroy()
		connection:Disconnect()
		input:Disconnect()
		pageListener:Disconnect()
		stopLanguage()
		toggleMenu(false)
		stopMarkers()
		if cancelCount then
			cancelCount()
		end
		rewards.destroy()
		closeQuest()
		map.destroy()
		canvas:Destroy()
		player.PlayerGui:SetAttribute("HUDOverlay", false)
	end
	return api
end
return HUD
