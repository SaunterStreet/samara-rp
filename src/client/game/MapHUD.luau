--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Layout = require(script.Parent.Parent.ui.HUDLayout)
local Theme = require(script.Parent.Parent.ui.Theme)
local SharedWorld = game:GetService("ReplicatedStorage").Shared.world
local Map = table.clone(require(SharedWorld.WorldGeography))
local registry = require(SharedWorld.CityRegistry).active()
local manual = registry and registry.Manual
local Expansion = require(SharedWorld.ProductionLayout)
Map.Min, Map.Max =
	Vector2.new(Expansion.Min[1], Expansion.Min[2]), Vector2.new(Expansion.Max[1], Expansion.Max[2])
Map.Buildings, Map.Roads, Map.Districts, Map.Locations =
	table.clone(Map.Buildings),
	table.clone(Map.Roads),
	table.clone(Map.Districts),
	table.clone(Map.Locations)
Map.Coast = {}
for _, point in Expansion.Coast do
	table.insert(Map.Coast, Vector2.new(point[1], point[2]))
end
for _, building in Expansion.Buildings do
	table.insert(Map.Buildings, building)
end
for _, road in if manual then {} else Expansion.Roads do
	table.insert(Map.Roads, { Points = { road.A, road.B }, Width = road.Width })
end
for _, district in Expansion.Districts do
	table.insert(
		Map.Districts,
		{ Title = district.Name, Position = Vector3.new(table.unpack(district.Position)) }
	)
end
for id, hub in Expansion.CivicHubs do
	Map.Locations[id] = Vector3.new(table.unpack(hub.Position))
end
for id, hub in Expansion.JobHubs do
	Map.Locations[id] = Vector3.new(table.unpack(hub.Position))
end
local MapHUD = {}
local extent = Map.Max - Map.Min
local C = {
	land = Color3.fromRGB(109, 126, 108),
	block = Color3.fromRGB(55, 67, 65),
	road = Color3.fromRGB(237, 231, 210),
	edge = Color3.fromRGB(59, 70, 68),
	water = Color3.fromRGB(57, 109, 134),
	ink = Color3.fromRGB(25, 43, 47),
	white = Color3.fromRGB(247, 241, 222),
	job = Color3.fromRGB(223, 153, 70),
	landmark = Color3.fromRGB(106, 189, 172),
	target = Color3.fromRGB(255, 210, 72),
	player = Color3.fromRGB(120, 231, 242),
}
function MapHUD.project(position: Vector3): Vector2
	return (Vector2.new(position.X, position.Z) - Map.Min) / extent
end
local function frame(name: string, parent: Instance, color: Color3): Frame
	local f = Instance.new("Frame")
	f.Name, f.BackgroundColor3, f.BorderSizePixel, f.Parent = name, color, 0, parent
	return f
end
local function text(name: string, parent: Instance, value: string, size: number): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.Text, t.TextSize, t.FontFace =
		name, L10n.display(value), math.max(14, size), Theme.Fonts.Strong
	t.TextColor3, t.BackgroundTransparency, t.Parent = C.white, 1, parent
	return t
end
local function round(object: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(0, radius), object
end
local function badge(parent: Instance, kind: string, color: Color3): Frame
	local b = frame(kind .. "Icon", parent, C.ink)
	b.Size, b.AnchorPoint, b.ZIndex = UDim2.fromOffset(22, 22), Vector2.new(0.5, 0.5), 5
	round(b, 5)
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.Parent = color, 1.5, b
	local function mark(x: number, y: number, w: number, h: number, radius: number?)
		local p = frame("Glyph", b, color)
		p.Position, p.Size, p.ZIndex = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), 6
		if radius then
			round(p, radius)
		end
	end
	if kind == "District" then
		for _, x in { 4, 12 } do
			for _, y in { 4, 12 } do
				mark(x, y, 6, 6, 1)
			end
		end
	elseif kind == "Station" then
		mark(8, 3, 6, 13, 3)
		mark(3, 13, 16, 5)
		mark(10, 0, 2, 6)
	elseif kind == "Rocket" then
		mark(9, 3, 4, 15, 2)
		mark(5, 10, 3, 10, 2)
		mark(14, 10, 3, 10, 2)
	elseif kind == "Theatre" then
		mark(3, 4, 16, 3)
		mark(3, 17, 16, 2)
		for x = 5, 17, 5 do
			mark(x, 8, 2, 8)
		end
	elseif kind == "Mall" then
		mark(4, 8, 14, 11, 2)
		mark(7, 3, 8, 2)
		mark(7, 4, 2, 5)
		mark(13, 4, 2, 5)
	elseif kind == "Quay" then
		for y = 5, 17, 5 do
			mark(3, y, 16, 2, 1)
		end
	elseif kind == "Dealer" or kind == "Garage" then
		mark(3, 9, 16, 6, 2)
		mark(6, 5, 10, 5, 2)
		mark(4, 15, 3, 3)
		mark(15, 15, 3, 3)
	elseif kind == "School" then
		local t = text("License", b, "B", 16)
		t.Size, t.ZIndex = UDim2.fromScale(1, 1), 6
		t.TextColor3 = color
	elseif kind == "Factory" then
		mark(3, 10, 16, 8)
		mark(4, 5, 3, 8)
		mark(10, 7, 3, 7)
		mark(16, 3, 3, 10)
	else
		mark(4, 5, 14, 13, 2)
		mark(10, 5, 2, 13)
		mark(4, 9, 14, 2)
	end
	return b
end
local function cartography(parent: Frame, labels: boolean): any
	local layer = frame("CityGeometry", parent, C.land)
	layer.ClipsDescendants = false
	local geometry = {}
	local icons = {}
	local function rect(name: string, center: Vector2, size: Vector2, color: Color3, yaw: number?)
		local f = frame(name, layer, color)
		f.AnchorPoint, f.Rotation = Vector2.new(0.5, 0.5), -(yaw or 0)
		table.insert(geometry, { frame = f, center = center - Map.Min, size = size })
	end
	local function line(a: Vector2, b: Vector2, width: number, color: Color3)
		local f = frame("MapRoad", layer, color)
		f.AnchorPoint, f.Rotation =
			Vector2.new(0.5, 0.5), math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
		table.insert(geometry, {
			frame = f,
			center = (a + b) / 2 - Map.Min,
			size = Vector2.new((b - a).Magnitude + 1, width),
		})
	end
	for x = Map.Min.X, Map.Max.X, 14 do
		if #Map.Coast == 0 then
			break
		end
		local z = Map.Coast[#Map.Coast].Y
		for i = 2, #Map.Coast do
			local a, b = Map.Coast[i - 1], Map.Coast[i]
			if x <= b.X then
				z = a.Y + (b.Y - a.Y) * math.clamp((x - a.X) / (b.X - a.X), 0, 1)
				break
			end
		end
		rect(
			"VolgaWater",
			Vector2.new(x + 7, (Map.Min.Y + z) / 2),
			Vector2.new(15, z - Map.Min.Y),
			C.water
		)
	end
	for _, court in Map.Courtyards do
		rect(
			"Court",
			Vector2.new(court.X, court.Z),
			Vector2.new(court.W, court.D),
			Color3.fromRGB(136, 150, 115)
		)
	end
	for _, b in Map.Buildings do
		rect("Block_" .. b.Id, Vector2.new(b.X, b.Z), Vector2.new(b.W, b.D), C.block, b.Yaw)
	end
	for _, road in Map.Roads do
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			local av, bv = Vector2.new(a[1], a[2]), Vector2.new(b[1], b[2])
			line(av, bv, road.Width + 5, C.edge)
			line(
				av,
				bv,
				road.Width,
				if road.Pedestrian then Color3.fromRGB(191, 170, 126) else C.road
			)
		end
	end
	local function icon(id: string, title: string, position: Vector3, kind: string, color: Color3)
		local b = badge(layer, kind, color)
		b.Name = "MapIcon_" .. id
		local titleLabel: TextLabel? = nil
		if labels then
			titleLabel = text("Name_" .. id, layer, title, 12)
			titleLabel.AnchorPoint, titleLabel.Size, titleLabel.ZIndex =
				Vector2.new(0.5, 0), UDim2.fromOffset(150, 30), 7
			titleLabel.TextWrapped, titleLabel.TextStrokeTransparency = true, 0.1
		end
		table.insert(icons, {
			badge = b,
			label = titleLabel,
			position = MapHUD.project(position) * extent,
			id = id,
			title = title,
			kind = kind,
			color = color,
		})
	end
	if manual then
		for _, p in require(script.Parent.MapPoints).list() do
			icon(p.Id, p.Title, p.Position, p.Icon, C.landmark)
		end
	end
	for _, entry in Map.Landmarks do
		icon(entry.Id, entry.Title, entry.Position, entry.Kind, C.landmark)
	end
	for id, title in
		{
			Depot = L10n.text("Text.a66be1bad885"),
			Factory = L10n.text("Text.0328237beab6"),
			Dealer = L10n.text("Text.03d9959f7b46"),
			Garage = L10n.text("Text.05b98c3c5e1a"),
			School = L10n.text("Text.c1d9a66bacec"),
			Passport = L10n.text("Text.68411af5cade"),
			Bank = L10n.text("Text.c5064d8d87a1"),
			PhoneShop = L10n.text("Text.f1039f476744"),
			Construction = L10n.text("Text.a0f326ab7dfa"),
			Postal = L10n.text("Text.7b359c2de1fc"),
			Mechanic = L10n.text("Text.2d91528f2849"),
		}
	do
		if not manual and id ~= "Garage" and Map.Locations[id] then
			icon(
				id,
				if id == "Dealer" then L10n.text("Text.b11dbcc67835") else title,
				Map.Locations[id],
				id,
				C.job
			)
		end
	end
	if labels then
		for districtIndex, district in Map.Districts do
			local t = text("District", layer, L10n.display(district.Title):upper(), 11)
			t.Size, t.AnchorPoint, t.TextColor3, t.ZIndex =
				UDim2.fromOffset(190, 20), Vector2.new(0.5, 0.5), Color3.fromRGB(210, 217, 193), 3
			table.insert(icons, {
				badge = t,
				position = MapHUD.project(district.Position) * extent,
				district = true,
				id = "District" .. districtIndex,
				title = L10n.text("Text.06ba8afa3c50") .. district.Title,
				kind = "District",
				color = C.landmark,
			})
		end
	end
	return {
		layer = layer,
		icons = icons,
		resize = function(scale: number, compact: boolean?)
			layer.Size = UDim2.fromOffset(extent.X * scale, extent.Y * scale)
			for _, item in geometry do
				item.frame.Position = UDim2.fromOffset(item.center.X * scale, item.center.Y * scale)
				item.frame.Size = UDim2.fromOffset(
					math.max(1, item.size.X * scale),
					math.max(1, item.size.Y * scale)
				)
			end
			for _, item in icons do
				if item.district then
					item.badge.Visible = not compact
				end
				if item.label then
					item.label.Visible = not compact
				end
				item.badge.Position =
					UDim2.fromOffset(item.position.X * scale, item.position.Y * scale)
				if item.label then
					item.label.Position =
						UDim2.fromOffset(item.position.X * scale, item.position.Y * scale + 15)
				end
			end
		end,
	}
end

function MapHUD.create(parent: Instance): any
	local touch = UserInputService.TouchEnabled
	local gui = parent:FindFirstAncestorWhichIsA("ScreenGui")
		or (if parent:IsA("ScreenGui") then parent else nil)
	local directoryPitch, directoryHeight = 48, 44
	local card = frame("Minimap", parent, C.ink)
	local function layoutRadar()
		local size = if gui then gui.AbsoluteSize else workspace.CurrentCamera.ViewportSize
		local l = Layout.measure(size.X, size.Y, UserInputService.TouchEnabled)
		card.Size, card.Position =
			UDim2.fromOffset(l.mapSize, l.mapSize), UDim2.fromOffset(l.margin, l.mapY)
	end
	layoutRadar()
	if gui then
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutRadar)
	end
	round(card, 10)
	local canvas = frame("Map", card, C.land)
	canvas.Position, canvas.Size, canvas.ClipsDescendants =
		UDim2.fromOffset(5, 5), UDim2.new(1, -10, 1, -10), true
	local mini = cartography(canvas, false)
	local north = text("North", canvas, L10n.text("Hud.North"), 14)
	north.Position, north.Size, north.ZIndex = UDim2.new(1, -32, 0, 2), UDim2.fromOffset(30, 18), 10
	local arrow = text("Player", canvas, "▲", 23)
	arrow.AnchorPoint, arrow.Position, arrow.Size, arrow.TextColor3, arrow.ZIndex =
		Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(26, 26), C.player, 15
	local target = text("Target", canvas, "◆", 22)
	target.AnchorPoint, target.Size, target.TextColor3, target.ZIndex =
		Vector2.new(0.5, 0.5), UDim2.fromOffset(24, 24), C.target, 14
	local open = Instance.new("TextButton")
	open.Name, open.Text, open.AutoButtonColor, open.ZIndex = "OpenCityMap", "", false, 20
	open.Size = UDim2.fromScale(1, 1)
	open.BackgroundTransparency, open.TextColor3, open.Parent = 1, C.white, card
	local bigGui = Instance.new("ScreenGui")
	bigGui.Name, bigGui.DisplayOrder, bigGui.ResetOnSpawn, bigGui.Enabled =
		"CityMap", 40, false, false
	bigGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	bigGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	bigGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local backdrop = frame("CityMapBackdrop", bigGui, C.ink)
	backdrop.Size, backdrop.Active = UDim2.fromScale(1, 1), true
	local heading = text("Title", backdrop, L10n.text("Text.96d485f18328"), 19)
	heading.Position, heading.Size, heading.TextXAlignment =
		UDim2.fromOffset(18, 12), UDim2.new(1, -88, 0, 36), Enum.TextXAlignment.Left
	local close = Instance.new("TextButton")
	close.Name, close.Text, close.TextSize, close.FontFace =
		"CloseMap", "×", 27, Theme.Fonts.Strong
	close.Position, close.Size, close.BackgroundColor3, close.TextColor3 =
		UDim2.new(1, -62, 0, 7), UDim2.fromOffset(48, 48), Color3.fromRGB(54, 75, 77), C.white
	close.Parent = backdrop
	round(close, 9)
	local plot = frame("CityPlot", backdrop, C.ink)
	plot.Position, plot.Size, plot.ClipsDescendants =
		UDim2.fromOffset(16, 61), UDim2.new(1, -32, 1, -130), true
	local big = cartography(plot, true)
	local bigPlayer = text("Player", plot, "▲", 24)
	bigPlayer.AnchorPoint, bigPlayer.Size, bigPlayer.TextColor3, bigPlayer.ZIndex =
		Vector2.new(0.5, 0.5), UDim2.fromOffset(28, 28), C.player, 20
	local bigTarget = text("Target", plot, "◆", 24)
	bigTarget.AnchorPoint, bigTarget.Size, bigTarget.TextColor3, bigTarget.ZIndex =
		Vector2.new(0.5, 0.5), UDim2.fromOffset(28, 28), C.target, 19
	local legend = text("Legend", backdrop, L10n.text("Text.a9af1edc43d7"), 11)
	legend.Position, legend.Size, legend.TextWrapped =
		UDim2.new(0, 16, 1, -62), UDim2.new(1, -32, 0, 56), true
	-- Short landscape screens use a scrollable named key beside the map.
	-- Labels on a tiny fitted square overlap even when their text is small.
	local directory = Instance.new("ScrollingFrame")
	directory.Name, directory.BackgroundTransparency, directory.BorderSizePixel =
		"MapDirectory", 1, 0
	directory.ScrollBarThickness, directory.CanvasSize, directory.Parent = 4, UDim2.new(), backdrop
	local selectedPosition: Vector2? = nil
	local selectedName = ""
	local selection = text("SelectedPlace", plot, "◎", 30)
	selection.AnchorPoint, selection.Size, selection.ZIndex, selection.Visible =
		Vector2.new(0.5, 0.5), UDim2.fromOffset(32, 32), 21, false
	local directoryIndex = 0
	for _, item in big.icons do
		local row = Instance.new("TextButton")
		row.Name, row.Text, row.BackgroundColor3, row.BackgroundTransparency =
			"Place_" .. item.id, "", C.edge, 0.35
		row.Position, row.Size, row.Parent =
			UDim2.fromOffset(0, directoryIndex * directoryPitch),
			UDim2.new(1, -6, 0, directoryHeight),
			directory
		round(row, 5)
		local symbol = badge(row, item.kind, item.color)
		symbol.Position = UDim2.fromOffset(15, directoryHeight / 2)
		local name = text("PlaceName", row, item.title, 12)
		name.Position, name.Size, name.TextWrapped, name.TextXAlignment =
			UDim2.fromOffset(32, 0), UDim2.new(1, -36, 1, 0), true, Enum.TextXAlignment.Left
		row.Activated:Connect(function()
			selectedPosition, selectedName, selection.Visible = item.position, item.title, true
		end)
		directoryIndex += 1
	end
	directory.CanvasSize = UDim2.fromOffset(0, directoryIndex * directoryPitch)
	local function setOpen(value: boolean)
		bigGui.Enabled = value
		Players.LocalPlayer.PlayerGui:SetAttribute("CityMapOpen", value)
	end
	open.Activated:Connect(function()
		setOpen(true)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if
			input.KeyCode == Enum.KeyCode.M
			and not processed
			and not UserInputService:GetFocusedTextBox()
		then
			setOpen(not bigGui.Enabled)
		end
		if input.KeyCode == Enum.KeyCode.Escape and bigGui.Enabled then
			setOpen(false)
		end
	end)
	local miniSize, bigSize, backdropSize = Vector2.zero, Vector2.zero, Vector2.zero
	local compact = false
	local miniScale, bigScale, bigOffset = 1, 1, Vector2.zero
	return {
		card = card,
		update = function(playerFrame: CFrame?, goal: Vector3?)
			local size = canvas.AbsoluteSize
			if size ~= miniSize then
				miniSize, miniScale = size, size.X / 320
				mini.resize(miniScale)
			end
			if backdrop.AbsoluteSize ~= backdropSize then
				backdropSize = backdrop.AbsoluteSize
				compact = backdropSize.Y < 720 or backdropSize.X < 1000
				directory.Visible = compact
				if compact then
					local split = math.floor(backdropSize.X * 0.60)
					local top, footer = if touch then 60 else 54, if touch then 102 else 96
					plot.Position, plot.Size =
						UDim2.fromOffset(12, top),
						UDim2.fromOffset(split - 24, math.max(80, backdropSize.Y - footer))
					directory.Position, directory.Size =
						UDim2.fromOffset(split, top),
						UDim2.fromOffset(
							backdropSize.X - split - 12,
							math.max(80, backdropSize.Y - footer)
						)
					legend.Position, legend.Size =
						UDim2.new(0, 12, 1, -38), UDim2.new(1, -24, 0, 34)
					heading.TextSize = 16
				else
					plot.Position, plot.Size = UDim2.fromOffset(16, 61), UDim2.new(1, -32, 1, -130)
					legend.Position, legend.Size =
						UDim2.new(0, 16, 1, -62), UDim2.new(1, -32, 0, 56)
					heading.TextSize = 19
				end
				bigSize = Vector2.zero
			end
			if plot.AbsoluteSize ~= bigSize then
				bigSize = plot.AbsoluteSize
				bigScale = math.min(bigSize.X / extent.X, bigSize.Y / extent.Y)
				big.resize(bigScale, compact)
				bigOffset = (bigSize - extent * bigScale) / 2
				big.layer.Position = UDim2.fromOffset(bigOffset.X, bigOffset.Y)
			end
			if compact then
				legend.Text = if selectedName ~= ""
					then selectedName .. L10n.text("Text.88c167e10e58")
					else L10n.text("Text.c823e233091e")
			else
				legend.Text = L10n.text("Text.a9af1edc43d7")
			end
			if selectedPosition then
				selection.Position = UDim2.fromOffset(
					bigOffset.X + selectedPosition.X * bigScale,
					bigOffset.Y + selectedPosition.Y * bigScale
				)
			end
			local center = if playerFrame
				then MapHUD.project(playerFrame.Position) * extent
				elseif Map.Spawn then MapHUD.project(Map.Spawn) * extent
				else extent / 2
			mini.layer.Position = UDim2.fromOffset(
				size.X / 2 - center.X * miniScale,
				size.Y / 2 - center.Y * miniScale
			)
			arrow.Visible, bigPlayer.Visible = playerFrame ~= nil, playerFrame ~= nil
			if playerFrame then
				local angle =
					math.deg(math.atan2(playerFrame.LookVector.X, -playerFrame.LookVector.Z))
				arrow.Rotation, bigPlayer.Rotation = angle, angle
				bigPlayer.Position = UDim2.fromOffset(
					bigOffset.X + center.X * bigScale,
					bigOffset.Y + center.Y * bigScale
				)
			end
			target.Visible, bigTarget.Visible = goal ~= nil, goal ~= nil
			if goal then
				local destination = MapHUD.project(goal) * extent
				local localPoint = size / 2 + (destination - center) * miniScale
				target.Position = UDim2.fromOffset(
					math.clamp(localPoint.X, 12, math.max(12, size.X - 12)),
					math.clamp(localPoint.Y, 12, math.max(12, size.Y - 12))
				)
				bigTarget.Position = UDim2.fromOffset(
					bigOffset.X + destination.X * bigScale,
					bigOffset.Y + destination.Y * bigScale
				)
			end
		end,
	}
end
return MapHUD
