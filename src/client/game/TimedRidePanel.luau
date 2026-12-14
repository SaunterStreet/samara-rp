--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Tween = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local L = require(Replicated.Shared.localization.Text)
local Theme = require(script.Parent.Parent.ui.Theme)
local Feedback = require(script.Parent.Parent.ui.SoundFeedback)
local RidePanel = {}

local function fitRow(button: TextButton)
	local previousText, previousWidth = nil, 0
	local function update()
		local text, width = button.Text, button.AbsoluteSize.X
		if not button.Parent or width <= 0 or (text == previousText and width == previousWidth) then
			return
		end
		previousText, previousWidth = text, width
		local params = Instance.new("GetTextBoundsParams")
		params.Text, params.Font, params.Size, params.Width =
			text, button.FontFace, button.TextSize, width
		local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		params:Destroy()
		if ok and button.Parent and button.Text == text and button.AbsoluteSize.X == width then
			button.Size = UDim2.new(1, -6, 0, math.max(48, math.ceil(bounds.Y) + 4))
		end
	end
	button:GetPropertyChangedSignal("Text"):Connect(update)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
	task.defer(update)
end

function RidePanel.start()
	local event = Replicated:WaitForChild("TimedRide") :: RemoteEvent
	local plan = event:WaitForChild("Diagram") :: StringValue
	local lines = game:GetService("HttpService"):JSONDecode(plan.Value)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "CityTimetable", 2100, false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	require(script.Parent.WelcomeRide).start(event, playerGui)
	gui.Parent = playerGui
	local backdrop = Instance.new("Frame")
	backdrop.Size, backdrop.BorderSizePixel = UDim2.fromScale(1, 1), 0
	backdrop.BackgroundColor3, backdrop.BackgroundTransparency = Theme.Colors.HUD, 0.23
	backdrop.Active, backdrop.Visible, backdrop.Parent = true, false, gui
	local panel = Instance.new("Frame")
	panel.AnchorPoint, panel.Position, panel.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.91, 0.8)
	panel.BackgroundColor3, panel.Visible, panel.Parent = Theme.Colors.Surface, false, gui
	panel:GetPropertyChangedSignal("Visible"):Connect(function()
		backdrop.Visible = panel.Visible
		playerGui:SetAttribute("TimetableOpen", panel.Visible)
		Feedback.play(if panel.Visible then "UIOpen" else "UIClose")
	end)
	local bounds = Instance.new("UISizeConstraint")
	bounds.MaxSize, bounds.Parent = Vector2.new(560, 620), panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, Theme.Radius.Card), panel
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency, list.BorderSizePixel, list.Position, list.Size =
		1, 0, UDim2.fromOffset(14, 52), UDim2.new(1, -28, 1, -67)
	list.AutomaticCanvasSize, list.CanvasSize, list.ScrollBarThickness, list.Parent =
		Enum.AutomaticSize.Y, UDim2.new(), 4, panel
	local layout = Instance.new("UIListLayout")
	layout.Padding, layout.SortOrder, layout.Parent =
		UDim.new(0, 5), Enum.SortOrder.LayoutOrder, list
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency, title.Position, title.Size =
		1, UDim2.fromOffset(16, 0), UDim2.new(1, -76, 0, 50)
	title.FontFace, title.TextColor3, title.TextXAlignment, title.TextSize, title.Parent =
		Theme.Fonts.Heading, Theme.Colors.Ink, Enum.TextXAlignment.Left, 22, panel
	title.TextWrapped = true
	local close = Instance.new("TextButton")
	close.Text, close.TextSize, close.Size, close.Position, close.BackgroundTransparency, close.Parent =
		"×", 30, UDim2.fromOffset(48, 48), UDim2.new(1, -50, 0, 2), 1, panel
	-- A visible close cross: without a colour it rendered near-invisible on the light card.
	close.TextColor3, close.FontFace = Theme.Colors.Ink, Theme.Fonts.Strong
	close.Activated:Connect(function()
		panel.Visible = false
	end)
	local overlay = Instance.new("Frame")
	overlay.Size, overlay.BackgroundColor3, overlay.BackgroundTransparency, overlay.ZIndex, overlay.Parent =
		UDim2.fromScale(1, 1), Color3.new(), 1, 30, gui
	local revision = 0
	local booking: { line: string, origin: string, destination: string }? = nil
	local shownStage, shownData, selectedLine
	local liveStop: TextButton? = nil
	local liveArrival: TextButton? = nil
	game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, player)
		if player == Players.LocalPlayer and prompt:GetAttribute("LiveTransitBoard") then
			panel.Visible = false
		end
	end)
	local function reset()
		revision += 1
		liveStop, liveArrival = nil, nil
		for _, item in list:GetChildren() do
			if item ~= layout then
				item:Destroy()
			end
		end
		list.CanvasPosition = Vector2.zero
		panel.Visible = true
	end
	local function row(value: string, click: (() -> ())?): TextButton
		local b = Instance.new("TextButton")
		b.Size, b.Text, b.TextWrapped, b.TextSize, b.FontFace =
			UDim2.new(1, -6, 0, 48), value, true, 16, Theme.Fonts.Strong
		b.TextColor3, b.BackgroundColor3, b.BackgroundTransparency =
			if click then Color3.new(1, 1, 1) else Theme.Colors.Ink,
			Theme.Colors.ButtonAccent,
			if click then 0 else 1
		b.AutoButtonColor, b.LayoutOrder, b.Parent = click ~= nil, #list:GetChildren(), list
		b.Active, b.Selectable = click ~= nil, click ~= nil
		fitRow(b)
		if click then
			local c = Instance.new("UICorner")
			c.Parent = b
			b.Activated:Connect(click)
		end
		return b
	end
	local function map(mapLines: any, selection: any)
		-- Keep the first 48 px route button and its list spacing in view.
		local height = math.clamp(math.floor(list.AbsoluteSize.Y) - 58, 40, 176)
		local canvas = Instance.new("Frame")
		canvas.Size, canvas.BackgroundColor3, canvas.ClipsDescendants, canvas.LayoutOrder, canvas.Parent =
			UDim2.new(1, -6, 0, height), Theme.Colors.Canvas, true, 0, list
		local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
		for _, line in mapLines do
			for _, p in line.Points do
				local v = Vector2.new(p[1], p[2])
				lo = lo:Min(v)
				hi = hi:Max(v)
			end
		end
		if not (#mapLines > 0 and hi.X > lo.X and hi.Y > lo.Y) then
			return
		end
		local w = math.max(160, list.AbsoluteSize.X - 6)
		local size = Vector2.new(w, height)
		local scale = math.min((w - 16) / (hi.X - lo.X), (height - 16) / (hi.Y - lo.Y))
		for _, line in mapLines do
			local previous
			for idx, p in line.Points do
				local point = (Vector2.new(p[1], p[2]) - (hi + lo) / 2) * scale + size / 2
				if previous and (point - previous).Magnitude < 3 and idx < #line.Points then
					continue
				end
				if previous then
					local delta = point - previous
					local part = Instance.new("Frame")
					part.AnchorPoint, part.BorderSizePixel = Vector2.new(0.5, 0.5), 0
					part.Size, part.Position, part.Rotation =
						UDim2.fromOffset(delta.Magnitude, if line == selection then 4 else 2),
						UDim2.fromOffset((point.X + previous.X) / 2, (point.Y + previous.Y) / 2),
						math.deg(math.atan2(delta.Y, delta.X))
					part.BackgroundColor3, part.BackgroundTransparency =
						Color3.fromHex(line.Color),
						if selection and selection ~= line then 0.78 else 0.05
					part.ZIndex, part.Parent = if selection == line then 3 else 2, canvas
				end
				previous = point
			end
		end
	end
	local names = {
		Bus = "Text.7210c3bccbad",
		Tram = "Text.0f3896cbf7b0",
		Trolley = "Text.4945dacba4c7",
		Minibus = "Text.50c0f977920b",
	}
	local function showLines(data: any, selected: any)
		reset()
		selectedLine = selected
		title.Text = L.text("Text.ffb5de063133")
		map(lines, selected)
		for _, line in lines do
			local onLine = data.Origin == nil
			for _, stop in line.Stops do
				if stop.Id == data.Origin then
					onLine = true
				end
			end
			if not onLine then
				continue
			end
			local caption = L.text(names[line.Kind])
				.. " №"
				.. line.Number
				.. " · "
				.. L.display(line.From)
				.. " — "
				.. L.display(line.To)
			if selected ~= line then
				if not selected then
					row(caption, function()
						showLines(data, line)
					end)
				end
			else
				row(caption .. " · " .. L.plural(#line.Stops, "Stop"), nil)
				local downstream = false
				for _, stop in line.Stops do
					local choose = if downstream
						then function()
							booking =
								{ line = line.Id, origin = data.Origin, destination = stop.Id }
							event:FireServer("Book", line.Id, data.Origin, stop.Id)
						end
						else nil
					row(L.display(stop.Name), choose)
					if stop.Id == data.Origin then
						downstream = true
					end
				end
				row(L.text("Text.7ddc0058d3fd"), function()
					showLines(data, nil)
				end)
			end
		end
	end
	local statuses = {
		Cancelled = "Text.cbf3952e09ce",
		Unavailable = "Text.6f23f4772922",
		NoFunds = "Text.4a81e023126f",
	}
	local function showArrival(data: any)
		if liveStop and liveArrival then
			liveStop.Text = L.format("Text.b9205bac5e6d", { stop = data.NextStop })
			liveArrival.Text = L.format("Text.0bbeef8bb716", {
				driver = data.Driver,
				time = L.plural(data.Seconds, "Second"),
				distance = L.distance(data.Distance * 0.28),
			})
		end
	end
	local function render(stage: string, data: any)
		if stage == "Fade" then
			panel.Visible = false
			Tween:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 0 }):Play()
			local old = revision
			task.delay(12, function()
				if revision == old then
					overlay.BackgroundTransparency = 1
				end
			end)
			return
		end
		Tween:Create(overlay, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		-- The timetable needs the tall card; a status of two or three rows gets a compact one
		-- instead of a mostly empty screen.
		panel.Size = if stage == "Lines"
			then UDim2.fromScale(0.91, 0.8)
			else UDim2.new(0.91, 0, 0, if stage == "Waiting" then 250 else 190)
		if stage == "Lines" then
			showLines(data, selectedLine)
			return
		end
		reset()
		title.Text = L.text("Text.f2a372ecf171")
		if stage == "Waiting" then
			row(
				L.text(if data.Kind == "Taxi" then "Text.f26bf67f2e38" else "Text.c58b60a9fbd6"),
				nil
			)
			local timer = row("", nil)
			local token = revision
			task.spawn(function()
				while token == revision and timer.Parent do
					timer.Text = L.format("Text.72375a8adfe2", {
						place = L.display(data.Name),
						time = L.plural(
							math.max(0, math.ceil(data.Due - workspace:GetServerTimeNow())),
							"Second"
						),
						fare = L.money(data.Fare),
					})
					task.wait(0.35)
				end
			end)
			row(L.text("Text.1db31b069c11"), function()
				event:FireServer("Cancel")
			end)
		elseif stage == "Live" then
			liveStop, liveArrival = row("", nil), row("", nil)
			showArrival(data)
			local token = revision
			task.spawn(function()
				while token == revision and panel.Visible and booking do
					task.wait(4)
					if token == revision and panel.Visible and booking then
						event:FireServer(
							"Status",
							booking.line,
							booking.origin,
							booking.destination
						)
					end
				end
			end)
		elseif stage == "Arrived" then
			row(L.format("Text.20c6538c100b", { place = L.display(data) }), nil)
		elseif statuses[stage] then
			row(L.text(statuses[stage]), nil)
		end
	end
	event.OnClientEvent:Connect(function(stage: string, data: any)
		if stage == "TourBoarding" or stage == "Tour" or stage == "TourArrived" then
			revision += 1
			shownStage, booking = nil, nil
			panel.Visible = false
			overlay.BackgroundTransparency = 1
			return
		end
		if stage == "LiveUpdate" then
			if panel.Visible and shownStage == "Live" then
				shownData = data
				showArrival(data)
			end
			return
		end
		shownStage, shownData, selectedLine = stage, data, nil
		if stage == "Waiting" then
			Feedback.play(if data.Kind == "Taxi" then "PhoneMessage" else "TaskNotice")
		elseif stage == "NoFunds" or stage == "Unavailable" then
			Feedback.play("UIError")
		elseif stage == "Live" then
			Feedback.play("Notice")
		end
		render(stage, data)
	end)
	local function refresh()
		if not panel.Visible or not shownStage then
			return
		end
		local position = list.CanvasPosition
		render(shownStage, shownData)
		list.CanvasPosition = position
	end
	local disconnect = L.changed(refresh)
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if shownStage == "Lines" then
			refresh()
		end
	end)
	gui.Destroying:Once(function()
		disconnect()
		playerGui:SetAttribute("TimetableOpen", false)
	end)
end
return RidePanel
