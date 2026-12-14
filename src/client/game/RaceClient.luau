--!strict
local Players = game:GetService("Players")
local Tags = game:GetService("CollectionService")
local Replicated = game:GetService("ReplicatedStorage")
local Text = require(Replicated.Shared.localization.Text)
local UI = script.Parent.Parent.ui
local Layout, Modal = require(UI.HUDLayout), require(UI.ModalState)
local Client = {}
local cream, amber = Color3.fromRGB(251, 244, 223), Color3.fromRGB(246, 192, 102)
local function line(
	parent: Instance,
	name: string,
	y: number,
	height: number,
	color: Color3
): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.Position, t.Size = name, UDim2.fromScale(0.025, y), UDim2.fromScale(0.95, height)
	t.BackgroundTransparency, t.TextColor3, t.Font, t.TextScaled, t.Text =
		1, color, Enum.Font.GothamBold, true, ""
	t.Parent = parent
	return t
end
local function face(part: BasePart): SurfaceGui
	local s = Instance.new("SurfaceGui")
	s.Name, s.Face, s.SizingMode, s.PixelsPerStud =
		"RaceLettering", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 34
	s.LightInfluence, s.MaxDistance, s.Adornee, s.Parent = 0.15, 180, part, part
	return s
end
local function seconds(value: number): string
	return Text.format("Race.Time", { time = Text.number(value, 2) })
end
function Client.start(): () -> ()
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.ResetOnSpawn, screen.DisplayOrder, screen.Parent =
		"SamaraRaceHUD", false, 3, pg
	local ribbon = Instance.new("TextLabel")
	ribbon.Name, ribbon.AnchorPoint, ribbon.Position =
		"LapClock", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 56)
	ribbon.BackgroundColor3, ribbon.BackgroundTransparency, ribbon.TextColor3 =
		Color3.fromRGB(27, 55, 62), 0.04, cream
	ribbon.Font, ribbon.TextSize, ribbon.Visible, ribbon.Parent =
		Enum.Font.GothamMedium, 13, false, screen
	ribbon.TextWrapped = true
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0, 7), ribbon
	local entries: { [Instance]: any } = {}
	local connections = {}
	local function install(part: Instance)
		if entries[part] or not part:IsA("BasePart") then
			return
		end
		local s = face(part)
		local p = part
		local refresh: () -> ()
		local marker: BillboardGui? = nil
		if Tags:HasTag(part, "SamaraRaceBoard") then
			local header = line(s, "Title", 0.015, 0.18, amber)
			local rows = {}
			for i = 1, 5 do
				local row = line(s, "Rank" .. i, 0.215 + (i - 1) * 0.15, 0.132, cream)
				row.TextXAlignment = Enum.TextXAlignment.Left
				table.insert(rows, row)
			end
			refresh = function()
				header.Text = Text.text("Race.Ranking")
				for i, label in rows do
					local who, score = p:GetAttribute("Name" .. i), p:GetAttribute("Time" .. i)
					label.Text = if typeof(who) == "string" and typeof(score) == "number"
						then tostring(i) .. ".   " .. who .. "    " .. seconds(score)
						elseif i == 1 then Text.text("Race.Empty")
						else ""
				end
			end
		else
			local id = p:GetAttribute("Gate")
			local lettering = line(s, "GateNumber", 0.05, 0.9, cream)
			local b = Instance.new("BillboardGui")
			b.Name, b.Adornee, b.StudsOffsetWorldSpace, b.MaxDistance =
				"NextRaceGate", p, Vector3.new(0, 2.5, 0), 145
			b.Size, b.AlwaysOnTop, b.Parent = UDim2.fromOffset(66, 25), false, p
			local tag = line(b, "Target", 0, 1, amber)
			tag.TextStrokeTransparency = 0.12
			marker = b
			refresh = function()
				lettering.Text = if id == 1 then Text.text("Race.Start") else tostring(id)
				b.Enabled = player:GetAttribute("RaceGate") == id
				tag.Text = if id == 1
					then "▼ " .. Text.text("Race.Finish")
					else "▼ " .. tostring(id)
			end
		end
		local con = part:GetAttributeChangedSignal("Revision"):Connect(refresh)
		entries[part] = { surface = s, marker = marker, refresh = refresh, connection = con }
		refresh()
	end
	local function remove(part: Instance)
		local entry = entries[part]
		if not entry then
			return
		end
		entries[part] = nil
		entry.connection:Disconnect()
		entry.surface:Destroy()
		if entry.marker then
			entry.marker:Destroy()
		end
	end
	for _, tag in { "SamaraRaceGate", "SamaraRaceBoard" } do
		table.insert(connections, Tags:GetInstanceAddedSignal(tag):Connect(install))
		table.insert(connections, Tags:GetInstanceRemovedSignal(tag):Connect(remove))
		for _, p in Tags:GetTagged(tag) do
			install(p)
		end
	end
	local active = false
	local function draw()
		local now = workspace:GetServerTimeNow()
		local started, gate = player:GetAttribute("RaceStarted"), player:GetAttribute("RaceGate")
		local at, last, best =
			player:GetAttribute("RaceResultAt"),
			player:GetAttribute("RaceLastLap"),
			player:GetAttribute("RaceBestLap")
		local result = typeof(at) == "number"
			and now - at < 7
			and typeof(last) == "number"
			and typeof(best) == "number"
		local lap = typeof(started) == "number" and typeof(gate) == "number"
		local nearby = player:GetAttribute("RaceNearby") == true
		ribbon.Visible = (result or lap or nearby)
			and not Modal.blocked(pg)
			and not pg:GetAttribute("HudMenuOpen")
			and not pg:GetAttribute("VehicleMenuOpen")
		if ribbon.Visible then
			local size = screen.AbsoluteSize
			local layout =
				Layout.measure(size.X, size.Y, game:GetService("UserInputService").TouchEnabled)
			local emotesY = if layout.portrait
				then layout.mapY
				else layout.margin + layout.button + layout.gap
			local afterControls = emotesY + layout.button + layout.gap
			ribbon.AnchorPoint = if layout.portrait then Vector2.new(0.5, 0) else Vector2.new(1, 0)
			ribbon.Position = if layout.portrait
				then UDim2.new(
					0.5,
					0,
					0,
					math.max(afterControls, layout.questY + layout.questH + 64)
				)
				else UDim2.new(1, -layout.margin, 0, afterControls)
			ribbon.Size = UDim2.fromOffset(
				if layout.portrait
					then math.min(250, size.X - 24)
					else math.clamp(math.floor(size.X * 0.25), 136, 250),
				32
			)
			ribbon.Text = if result
				then Text.format("Race.Result", { lap = seconds(last), best = seconds(best) })
				elseif lap then seconds(math.max(0, now - started)) .. "   ·   " .. (if gate
						== 1
					then Text.text("Race.Finish")
					else Text.format("Race.Next", { gate = gate }))
				else Text.text("Race.Approach")
		end
		return result or lap
	end
	local function update()
		if player:GetAttribute("RaceGate") and pg:GetAttribute("WeekendDirections") then
			pg:SetAttribute("WeekendDirections", nil)
		end
		for _, e in entries do
			e.refresh()
		end
		if draw() and not active then
			active = true
			task.spawn(function()
				while screen.Parent and draw() do
					task.wait(0.15)
				end
				active = false
			end)
		end
	end
	for _, attr in { "RaceGate", "RaceStarted", "RaceResultAt", "RaceNearby" } do
		table.insert(connections, player:GetAttributeChangedSignal(attr):Connect(update))
	end
	for _, attr in Modal.Attributes do
		table.insert(connections, pg:GetAttributeChangedSignal(attr):Connect(update))
	end
	for _, attr in { "HudMenuOpen", "VehicleMenuOpen", "WeekendDirections" } do
		table.insert(connections, pg:GetAttributeChangedSignal(attr):Connect(update))
	end
	table.insert(connections, screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(update))
	local locale = Text.changed(update)
	update()
	return function()
		locale()
		for _, c in connections do
			c:Disconnect()
		end
		for part in entries do
			remove(part)
		end
		screen:Destroy()
	end
end
return Client
