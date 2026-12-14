--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Input = game:GetService("UserInputService")
local UI = script.Parent.Parent.ui
local E, Button, Card, Icon, Theme =
	require(UI.Elements), require(UI.Button), require(UI.Card), require(UI.Icon), require(UI.Theme)
local Screens = {}
local Assets = require(UI.VisualAssets)
local PanelScroll = require(UI.PanelScroll)
local function picture(parent: Instance, index: number, x: number, y: number, w: number, h: number)
	local image = Instance.new("ImageLabel")
	image.Name, image.Image, image.BackgroundTransparency, image.Active =
		"Situation", Assets.Theory[index], 1, false
	image.Position, image.Size, image.Parent =
		UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), parent
	E.corner(image, 18)
end
function Screens.create(player: Player, request: any, close: any): any
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "DrivingSchool", 45, false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local overlay = E.frame(
		gui,
		"SchoolOverlay",
		UDim2.fromScale(0, 0),
		UDim2.fromScale(1, 1),
		Theme.Colors.Scrim
	)
	overlay.BackgroundTransparency = 0.3
	overlay.Visible = false
	overlay.Active = true
	local instructor = Card.create(gui, UDim2.fromScale(0, 0), UDim2.fromOffset(360, 48))
	instructor.Name, instructor.Visible = "Instructor", false
	local instruction =
		E.label(instructor, "", 10, 0, 340, 48, 16, Theme.Colors.Ink, Theme.Fonts.Strong)
	local saved: any = nil
	local connections = {}
	local function closePanel()
		overlay.Visible = false
		player.PlayerGui:SetAttribute("SchoolOverlay", false)
	end
	local renderKey: string? = nil
	local function render(state: any)
		saved = state
		local key =
			game:GetService("HttpService")
				:JSONEncode({ state.Exam or {}, state.LicenseB == true, tostring(gui.AbsoluteSize) })
		if overlay.Visible and renderKey == key then
			return
		end
		renderKey = key
		for _, v in overlay:GetChildren() do
			v:Destroy()
		end
		local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		if width < 200 or height < 160 then
			return
		end
		overlay.Visible = true
		player.PlayerGui:SetAttribute("SchoolOverlay", true)
		local scale = if Input.TouchEnabled
			then 1
			else math.clamp(math.min(width / 1280, height / 720), 1, 1.5)
		local w, h = math.min(1000, width / scale - 24), math.min(600, height / scale - 20)
		local card = Card.create(overlay, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(w, h))
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		local sc = Instance.new("UIScale")
		sc.Scale, sc.Parent = scale, card
		local quit = Button.create(
			card,
			"×",
			UDim2.new(1, -58, 0, 8),
			UDim2.fromOffset(48, 48),
			function()
				closePanel()
				close()
			end,
			true
		)
		quit.Name = "CloseSchool"
		local exam = state.Exam
		if exam and exam.Phase == "Theory" then
			local compact = Input.TouchEnabled or h < 420
			local narrow = w < 475
			if narrow then
				local imageWidth = math.min(w - 48, 300)
				local imageHeight = math.round(imageWidth * 0.625)
				local contentHeight = imageHeight
					+ 210
					+ #exam.Choices * 70
					+ (if exam.Feedback then 148 else 0)
				local body = PanelScroll.body(card, 56, w, h - 60, contentHeight)
				E.label(
					card,
					L10n.text("Text.894db2126239")
						.. exam.Index
						.. L10n.text("Text.e029cc4b39ce")
						.. exam.Count,
					16,
					4,
					w - 84,
					48,
					22,
					Theme.Colors.Ink,
					Theme.Fonts.Heading
				)
				E.label(
					body,
					exam.Topic or L10n.text("Text.3f8cef4cc810"),
					16,
					2,
					w - 40,
					42,
					16,
					Theme.Colors.Muted
				)
				picture(
					body,
					exam.Scene,
					math.floor((w - imageWidth) / 2),
					47,
					imageWidth,
					imageHeight
				)
				local y = imageHeight + 54
				E.label(
					body,
					exam.Question,
					16,
					y,
					w - 40,
					88,
					18,
					Theme.Colors.Ink,
					Theme.Fonts.Heading
				)
				y += 94
				for i, choice in exam.Choices do
					if exam.Feedback and i ~= exam.SelectedChoice and i ~= exam.CorrectChoice then
						continue
					end
					local answer = Button.create(
						body,
						choice,
						UDim2.fromOffset(16, y),
						UDim2.fromOffset(w - 40, 62),
						function()
							if not exam.Feedback then
								request("TheoryAnswer", exam.Index .. ":" .. i)
							end
						end,
						true
					)
					answer.Name, answer.TextSize = "TheoryChoice" .. i, 16
					if exam.Feedback then
						answer.BackgroundColor3 = if i == exam.CorrectChoice
							then Theme.Colors.SuccessSoft
							else Theme.Colors.WarningSoft
					end
					y += 70
				end
				if exam.Feedback then
					E.label(body, exam.Feedback, 16, y, w - 40, 84, 16)
					local nextQuestion = Button.create(
						body,
						L10n.text("Text.ea58bb0bc6d4"),
						UDim2.fromOffset(16, y + 92),
						UDim2.fromOffset(w - 40, 48),
						function()
							request("TheoryNext")
						end
					)
					nextQuestion.Name = "TheoryNext"
				end
				return
			end
			if compact and h < 320 then
				-- Keep every answer reachable when Roblox's top bar reduces landscape height.
				local contentHeight = math.max(320, 150 + #exam.Choices * 52)
				card = PanelScroll.body(card, 0, w, h - 4, contentHeight)
				h, w, quit.ZIndex = contentHeight, w - 5, 5
			end
			local pw = if compact then 224 else 420
			pw = math.min(pw, w * 0.42)
			local x, cw = pw + 48, w - pw - 72
			Icon.create(card, "School", 20, 10, 44)
			E.label(
				card,
				L10n.text("Text.894db2126239")
					.. exam.Index
					.. L10n.text("Text.e029cc4b39ce")
					.. exam.Count,
				74,
				10,
				w - 145,
				38,
				if compact then 25 else 32,
				Theme.Colors.Ink,
				Theme.Fonts.Strong
			)
			E.label(
				card,
				exam.Topic or L10n.text("Text.3f8cef4cc810"),
				24,
				54,
				pw,
				26,
				if compact then 17 else 22,
				Theme.Colors.Muted,
				Theme.Fonts.Strong
			)
			local pictureH = if compact and exam.Feedback then math.max(80, h - 228) else pw * 0.625
			picture(card, exam.Scene, 24, if compact then 84 else 108, pw, pictureH)
			E.label(
				card,
				exam.Question,
				x,
				if compact then 63 else 84,
				cw,
				if compact then (if exam.Feedback then 64 else 70) else 105,
				if compact then 19 else 26,
				Theme.Colors.Ink,
				Theme.Fonts.Heading
			)
			local row = 0
			for i, value in exam.Choices do
				if
					compact
					and exam.Feedback
					and i ~= exam.SelectedChoice
					and i ~= exam.CorrectChoice
				then
					continue
				end
				row += 1
				local b = Button.create(
					card,
					value,
					UDim2.fromOffset(
						x,
						(if compact then (if exam.Feedback then 135 else 139) else 212)
							+ (row - 1) * (if compact then 52 else 83)
					),
					UDim2.fromOffset(cw, 48),
					function()
						if not exam.Feedback then
							request("TheoryAnswer", exam.Index .. ":" .. i)
						end
					end,
					true
				)
				b.Name, b.TextSize = "TheoryChoice" .. i, if compact then 16 else 20
				if exam.Feedback and (i == exam.SelectedChoice or i == exam.CorrectChoice) then
					local stroke = b.Face:FindFirstChildOfClass("UIStroke")
					if stroke then
						stroke.Color, stroke.Thickness =
							if i == exam.CorrectChoice
								then Theme.Colors.Success
								else Theme.Colors.Danger,
							3
					end
				end
			end
			if exam.Feedback then
				local explanation = exam.Feedback
				if exam.FeedbackCorrect then
					local prefix = L10n.text("Text.305e6faf5d5a")
					if explanation:sub(1, #prefix) == prefix then
						explanation = explanation:sub(#prefix + 1)
					end
				end
				local feedback = Card.create(
					card,
					UDim2.fromOffset(24, if compact then h - 130 else 395),
					UDim2.fromOffset(pw, if compact then 118 else 124),
					if exam.FeedbackCorrect
						then Theme.Colors.SuccessSoft
						else Theme.Colors.WarningSoft
				)
				E.label(
					feedback,
					if exam.FeedbackCorrect
						then L10n.text("Text.b4e9e7856d60")
						else L10n.text("Text.6093bcfad6c6"),
					12,
					4,
					pw - 24,
					if compact then 42 else 26,
					19,
					if exam.FeedbackCorrect then Theme.Colors.Success else Theme.Colors.Warning,
					Theme.Fonts.Strong
				)
				E.label(
					feedback,
					explanation,
					12,
					if compact then 49 else 31,
					pw - 24,
					if compact then 66 else 78,
					if compact then 14 else 19,
					Theme.Colors.Ink,
					Theme.Fonts.Body
				)
				local b = Button.create(
					card,
					L10n.text("Text.ea58bb0bc6d4"),
					UDim2.fromOffset(x, if compact then h - 56 else h - 76),
					UDim2.fromOffset(cw, 48),
					function()
						request("TheoryNext")
					end
				)
				b.Name = "TheoryNext"
			else
				E.label(
					card,
					L10n.text("Text.e620b32aed1a"),
					24,
					if compact then 237 else 409,
					pw,
					70,
					if compact then 15 else 19,
					Theme.Colors.Muted,
					Theme.Fonts.Body
				)
			end
		else
			local short = h < 325
			Icon.create(
				card,
				if state.LicenseB then "Book" else "Car",
				28,
				if short then 10 else 24,
				if short then 42 else 52
			)
			E.label(
				card,
				if state.LicenseB
					then L10n.text("Text.a5d4d7e6a4ec")
					else L10n.text("Text.01a59558a598"),
				if short then 82 else 92,
				if short then 8 else 24,
				w - 170,
				if short then 44 else 52,
				if short then 23 else 28,
				Theme.Colors.Ink,
				Theme.Fonts.Heading
			)
			E.label(
				card,
				if state.LicenseB
					then L10n.text("Text.a6c3299e5285")
					elseif exam then exam.Title or L10n.text("Text.9ce2df161dc1")
					else L10n.text("Text.b170ef34ff24"),
				28,
				if short then 58 else 90,
				w - 56,
				if short then 54 else 76,
				if short then 18 else 20,
				Theme.Colors.Ink,
				Theme.Fonts.Strong
			)
			E.label(
				card,
				if exam
						and (
							exam.Phase == "Practice"
							or exam.Phase == "PracticeFailed"
							or exam.Phase == "Award"
						)
					then L10n.text("Text.ea443393873a") .. exam.Points .. " / 5"
					elseif exam and exam.Phase == "TheoryFailed" then L10n.text(
						"Text.d0c205b7eb25"
					) .. exam.Errors .. L10n.text("Text.2ddb48046861")
					else L10n.text("Text.aa7339467b2a"),
				28,
				if short then 114 else 166,
				w - 56,
				if short then 42 else 40,
				16,
				Theme.Colors.Muted
			)
			if not (exam and exam.Phase == "Award") then
				local practice = exam
					and (exam.Phase == "PracticeReady" or exam.Phase == "PracticeFailed")
				local running = exam and exam.Phase == "Practice"
				local b = Button.create(
					card,
					if running
						then L10n.text("Text.10b5fe66f577")
						elseif practice then L10n.text("Text.76755fcb342d")
						elseif state.LicenseB then L10n.text("Text.0c6e6674fbac")
						else L10n.text("Text.de16262803e3"),
					UDim2.fromOffset(28, h - 72),
					UDim2.fromOffset(w - 56, 52),
					function()
						request(
							if running
								then "PracticeCancel"
								elseif practice then "PracticeStart"
								else "TheoryStart"
						)
					end
				)
				b.Name = "SchoolPrimary"
			end
		end
	end
	instructor.Position = UDim2.new(0.5, -180, 0, 72)
	local api = {}
	function api.update(state: any)
		saved = state
		local exam = state.Exam
		instructor.Visible = not Input.TouchEnabled
			and exam ~= nil
			and exam.Phase == "Practice"
			and exam.Penalty ~= nil
			and not player.PlayerGui:GetAttribute("HUDOverlay")
			and not player.PlayerGui:GetAttribute("CityMapOpen")
			and not player.PlayerGui:GetAttribute("ArrivalActive")
			and not player.PlayerGui:GetAttribute("SchoolOverlay")
			and not player.PlayerGui:GetAttribute("CivicOverlay")
		if instructor.Visible then
			instruction.Text = exam.Penalty
		end
	end
	function api.render(state: any)
		render(state)
	end
	function api.close()
		closePanel()
	end
	local function layout()
		local touch = Input.TouchEnabled
		local w = if touch then math.max(160, gui.AbsoluteSize.X - 468) else 360
		instructor.Size = UDim2.fromOffset(w, 48)
		instructor.Position = if touch
			then UDim2.fromOffset(114, 68)
			else UDim2.new(0.5, -180, 0, 72)
		instruction.TextSize = if touch then 14 else 16
		instruction.Size = UDim2.new(1, -20, 1, 0)
	end
	layout()
	table.insert(
		connections,
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			layout()
			if overlay.Visible and saved then
				render(saved)
			end
		end)
	)
	for _, name in { "HUDOverlay", "CivicOverlay", "SchoolOverlay", "CityMapOpen", "ArrivalActive" } do
		table.insert(
			connections,
			player.PlayerGui:GetAttributeChangedSignal(name):Connect(function()
				if saved then
					api.update(saved)
				end
			end)
		)
	end
	function api.destroy()
		for _, c in connections do
			c:Disconnect()
		end
		closePanel()
		gui:Destroy()
	end
	return api
end
return Screens
