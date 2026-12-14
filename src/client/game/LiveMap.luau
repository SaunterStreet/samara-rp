--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Points = require(script.Parent.MapPoints)
local News = require(script.Parent.CityNews)
local UI = script.Parent.Parent.ui
local E, Card, Icon, Button, Theme =
	require(UI.Elements), require(UI.Card), require(UI.Icon), require(UI.Button), require(UI.Theme)
local Modal = require(UI.ModalState)
local Assets = require(UI.VisualAssets)
local LiveMap = {}
local MIN, SPAN, PIXELS = Vector2.new(-1120, -729), 2240, 1024
local registry = require(game.ReplicatedStorage.Shared.world.CityRegistry).active()
if registry then
	MIN, SPAN = registry.Map.Min, registry.Map.Span
end
local function flat(v: Vector3): Vector2
	return Vector2.new(v.X, v.Z)
end
local function uv(v: Vector2): Vector2
	return (v - MIN) / SPAN
end
local Geometry = require(script.Parent.CityMapGeometry)
local function image(parent: Instance): ImageLabel
	local im = Instance.new("ImageLabel")
	im.Name, im.Image, im.BackgroundTransparency, im.Active = "Geography", Assets.Map, 1, false
	im.Parent = parent
	return im
end
function LiveMap.create(parent: Instance, player: Player): any
	local connections: { RBXScriptConnection } = {}
	local navigation = if registry and registry.Manual
		then require(script.Parent.Parent.world.QuestNavigation).new(registry)
		else nil
	local assigned = require(script.Parent.Parent.world.AssignedVehicle).new(player)
	local route: { Vector3 } = {}
	local function frameAtDoor(cf: CFrame?): CFrame?
		local entrance = player:GetAttribute("InteriorEntrancePosition")
		if cf and player:GetAttribute("InteriorId") and typeof(entrance) == "Vector3" then
			return CFrame.new(entrance) * cf.Rotation
		end
		return cf
	end
	local roads = if registry then Geometry.roads(registry) else nil
	local minimumRadius = if roads then Geometry.minimumRadarRadius(roads) else nil
	local rootFrame: CFrame? = nil
	local goal: Vector3? = nil
	local ownMark: Vector2? = nil
	local homeGui = player:WaitForChild("PlayerGui")
	local pois = Points.list()
	local fullPOIs = pois
	local newsDay: number? = nil
	local card = E.frame(
		parent,
		"Minimap",
		UDim2.fromOffset(12, 100),
		UDim2.fromOffset(166, 166),
		Theme.Colors.HUD
	)
	card.BackgroundTransparency = Theme.Glass.HUD
	local ring = Instance.new("UICorner")
	ring.CornerRadius, ring.Parent = UDim.new(0.5, 0), card
	local rim = E.stroke(card, Color3.new(1, 1, 1), 1)
	rim.Transparency = 0.86
	local raster = image(card)
	raster.Position, raster.Size = UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8)
	local disc = Instance.new("UICorner")
	disc.CornerRadius, disc.Parent = UDim.new(0.5, 0), raster
	local drawRadar = if roads then Geometry.radar(raster, roads) else nil
	local north = E.label(
		card,
		L10n.text("Hud.North"),
		0,
		0,
		18,
		18,
		13,
		Theme.Colors.HUDAccessory,
		Theme.Fonts.Heading
	)
	north.AnchorPoint, north.TextXAlignment, north.ZIndex =
		Vector2.one * 0.5, Enum.TextXAlignment.Center, 9
	north.BackgroundColor3, north.BackgroundTransparency = Theme.Colors.HUD, 0
	E.corner(north, 9)
	local homeIcon = Icon.create(card, "Home", 0, 0, 22)
	homeIcon.Name = "MyHomeRadar"
	homeIcon.ZIndex = 6
	homeIcon.Visible = false
	local playerIcon, goalIcon, userIcon, carIcon =
		Icon.create(card, "Player", 0, 0, 28),
		Icon.create(card, "Quest", 0, 0, 28),
		Icon.create(card, "Map", 0, 0, 25),
		Icon.create(card, "Car", 0, 0, 24)
	playerIcon.ZIndex, goalIcon.ZIndex, userIcon.ZIndex, carIcon.ZIndex = 8, 7, 6, 5
	local nearGoal =
		E.frame(card, "NearbyObjective", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(20, 20))
	nearGoal.AnchorPoint, nearGoal.ZIndex, nearGoal.Visible = Vector2.one * 0.5, 7, false
	E.corner(nearGoal, 20)
	E.stroke(nearGoal, Theme.Colors.HUDAccessory, 2)
	local miniPOIs: { [number]: Frame } = {}
	local credit =
		E.label(card, "© OpenStreetMap", 0, 0, 180, 16, 10, Color3.new(1, 1, 1), Theme.Fonts.Body)
	credit.TextStrokeTransparency = 0.3
	credit.Visible = not registry
	-- GPS strip under the radar: next manoeuvre and the distance to it.
	local HUDIcons = require(UI.HUDIcons)
	local gps =
		E.frame(parent, "GPSStrip", UDim2.new(), UDim2.fromOffset(166, 30), Theme.Colors.HUD)
	gps.BackgroundTransparency, gps.Visible = Theme.Glass.HUD, false
	gps:SetAttribute("Allowed", true)
	E.corner(gps, 10)
	local gpsRim = E.stroke(gps, Color3.new(1, 1, 1), 1)
	gpsRim.Transparency = 0.88
	local gpsText = E.label(gps, "", 34, 0, 120, 30, 15, Theme.Colors.HUDText, Theme.Fonts.Numbers)
	gpsText.Name, gpsText.TextWrapped = "GPSDistance", false
	local gpsIcon: Frame? = nil
	local gpsKind = ""
	local function setGpsIcon(kind: string, edge: number)
		if kind == gpsKind and gpsIcon then
			return
		end
		gpsKind = kind
		if gpsIcon then
			gpsIcon:Destroy()
		end
		gpsIcon = HUDIcons.create(gps, kind, 8, 0, edge, Theme.Colors.Route)
	end
	local function flat3(v: Vector3): Vector2
		return Vector2.new(v.X, v.Z)
	end
	-- Walk the polyline from the player's projection to the first bend over 35 degrees.
	local function manoeuvre(path: { Vector3 }, from: Vector3): (string?, number)
		if #path < 2 then
			return nil, 0
		end
		local p = flat3(from)
		local best, at, proj = math.huge, 1, flat3(path[1])
		for i = 1, #path - 1 do
			local a, b = flat3(path[i]), flat3(path[i + 1])
			local d = b - a
			local t = math.clamp((p - a):Dot(d) / math.max(0.001, d:Dot(d)), 0, 1)
			local q = a + d * t
			local gap = (p - q).Magnitude
			if gap < best then
				best, at, proj = gap, i, q
			end
		end
		local travelled = (flat3(path[at + 1]) - proj).Magnitude
		for k = at + 1, #path - 1 do
			local inbound = flat3(path[k]) - flat3(path[k - 1])
			local outbound = flat3(path[k + 1]) - flat3(path[k])
			if inbound.Magnitude > 0.5 and outbound.Magnitude > 0.5 then
				local u, v = inbound.Unit, outbound.Unit
				local angle = math.deg(math.acos(math.clamp(u:Dot(v), -1, 1)))
				if angle > 35 then
					local cross = u.X * v.Y - u.Y * v.X
					return if cross > 0 then "TurnRight" else "TurnLeft", travelled
				end
			end
			travelled += outbound.Magnitude
		end
		return "Straight", travelled
	end
	local opener = Instance.new("TextButton")
	opener.Name, opener.Text, opener.BackgroundTransparency, opener.ZIndex = "OpenMap", "", 1, 15
	opener:SetAttribute("HudHitOverlay", true)
	opener.Parent = parent
	local big = Instance.new("ScreenGui")
	big.Name, big.DisplayOrder, big.ResetOnSpawn, big.Enabled = "CityMap", 60, false, false
	big.ScreenInsets, big.ZIndexBehavior, big.Parent =
		Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling, player.PlayerGui
	local backdrop =
		E.frame(big, "Backdrop", UDim2.new(), UDim2.fromScale(1, 1), Theme.Colors.Scrim)
	backdrop.Active, backdrop.BackgroundTransparency = true, 0.3
	local canvas = E.frame(backdrop, "Canvas", UDim2.new(), UDim2.new())
	local bigScale = Instance.new("UIScale")
	bigScale.Parent = canvas
	local panel = Card.create(canvas, UDim2.new(), UDim2.new())
	Icon.create(panel, "Map", 20, 10, 44)
	local titleLabel = E.label(
		panel,
		L10n.text("Text.36a0392ab8d4"),
		76,
		8,
		400,
		44,
		28,
		Theme.Colors.Ink,
		Theme.Fonts.Heading
	)
	local viewport =
		E.frame(panel, "CityPlot", UDim2.fromOffset(16, 120), UDim2.new(), Theme.Colors.MapGround)
	viewport.ClipsDescendants = true
	E.corner(viewport, 18)
	local fullRaster = image(viewport)
	local blips = E.frame(viewport, "Blips", UDim2.new(), UDim2.fromScale(1, 1))
	local fullIcons: { [string]: Frame } = {}
	local surface = Instance.new("TextButton")
	surface.Name, surface.Text, surface.BackgroundTransparency, surface.Size, surface.ZIndex, surface.Parent =
		"MapSurface", "", 1, UDim2.fromScale(1, 1), 10, viewport
	local filters: { [string]: boolean } = {
		City = true,
		Work = true,
		Car = true,
		Shop = true,
	}
	local filterButtons = {}
	local mapCenter, zoom = (MIN + Vector2.one * SPAN / 2), 1
	local creditHeight = 22
	local plotSize, windowW, windowH = Vector2.new(1, 1), 1000, 600
	local dragging, pointer, start, panStart =
		false, nil :: InputObject?, Vector2.zero, Vector2.zero
	local textWidths: { [string]: number } = {}
	local routeLines = {}
	local function fullDraw()
		if not big.Enabled then
			return
		end
		local pixelsPerStud = math.max(plotSize.X, plotSize.Y) / SPAN * zoom
		local mapSize = SPAN * pixelsPerStud
		-- Keep the drawn city under the whole window instead of panning into empty space.
		local half = plotSize / 2 / pixelsPerStud
		local low, high = MIN + half, MIN + Vector2.one * SPAN - half
		mapCenter = Vector2.new(
			if low.X <= high.X then math.clamp(mapCenter.X, low.X, high.X) else (low.X + high.X) / 2,
			if low.Y <= high.Y then math.clamp(mapCenter.Y, low.Y, high.Y) else (low.Y + high.Y) / 2
		)
		local origin = plotSize / 2 + (MIN - mapCenter) * pixelsPerStud
		fullRaster.Position, fullRaster.Size =
			UDim2.fromOffset(origin.X, origin.Y), UDim2.fromOffset(mapSize, mapSize)
		for i = 1, #route - 1 do
			local a, b = flat(route[i]), flat(route[i + 1])
			local delta = (b - a) * pixelsPerStud
			local mid = plotSize / 2 + ((a + b) / 2 - mapCenter) * pixelsPerStud
			local line = routeLines[i]
			if not line then
				line = E.frame(blips, "GPS", UDim2.new(), UDim2.new(), Theme.Colors.Route)
				line.AnchorPoint = Vector2.one * 0.5
				routeLines[i] = line
			end
			line.Visible = true
			line.Position = UDim2.fromOffset(mid.X, mid.Y)
			line.Size = UDim2.fromOffset(delta.Magnitude + 4, 6)
			line.ZIndex = 3
			line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
		end
		for i = math.max(1, #route), #routeLines do
			routeLines[i].Visible = false
		end
		for _, frame in fullIcons do
			frame.Visible = false
		end
		local function put(key: string, position: Vector2, kind: string, extent: number)
			local p = plotSize / 2 + (position - mapCenter) * pixelsPerStud
			if p.X < -30 or p.Y < -30 or p.X > plotSize.X + 30 or p.Y > plotSize.Y + 30 then
				return
			end
			if
				p.X - extent / 2 < plotSize.X - 68
				and p.Y + extent / 2 > plotSize.Y - creditHeight - 2
			then
				return
			end
			local frame = fullIcons[key]
			if not frame then
				frame = Icon.create(blips, kind, 0, 0, extent)
				fullIcons[key] = frame
			end
			frame.Position, frame.Visible =
				UDim2.fromOffset(p.X - extent / 2, p.Y - extent / 2), true
			return frame
		end
		local placed: { Vector2 } = {}
		-- Reserve the zoom, reset and compass column before positioning any names.
		local rectangles: { Rect } = { Rect.new(plotSize.X - 68, 0, plotSize.X, plotSize.Y) }
		local home = homeGui:GetAttribute("OwnedHomePosition")
		if typeof(home) == "Vector3" then
			local projected = (flat(home) - mapCenter) * pixelsPerStud
			local pin = put("MyHome", flat(home), "Home", 29)
			if pin then
				pin.Name = "MyHomePin"
				local caption = pin:FindFirstChild("HomeLabel") :: TextLabel?
				if not caption then
					caption = Instance.new("TextLabel")
					caption.Name = "HomeLabel"
					caption.Parent = pin
					caption.Size, caption.Position =
						UDim2.fromOffset(84, 19), UDim2.new(0.5, -42, 1, 0)
					caption.BackgroundTransparency, caption.TextSize, caption.Font =
						1, 15, Enum.Font.GothamBold
					caption.TextColor3, caption.TextStrokeTransparency = Color3.new(1, 1, 1), 0.14
				end
				caption.Text = L10n.text("Estate.MyMap")
				table.insert(placed, projected)
				local pt = plotSize / 2 + projected
				table.insert(
					rectangles,
					Rect.new(pt - Vector2.new(39, 16), pt + Vector2.new(39, 33))
				)
			end
		end
		local captions = {}
		-- District names settle after the place icons, so a name never covers a pin.
		local districts: { { frame: Frame, center: Vector2, width: number } } = {}
		local icons: { Rect } = table.clone(rectangles)
		for _, district in (if registry then registry.Map.Districts else {}) or {} do
			local at = plotSize / 2 + (flat(district.Position) - mapCenter) * pixelsPerStud
			local name = L10n.display(district.Title)
			local width = math.clamp(utf8.len(name) * 8 + 10, 55, 176)
			if
				at.X > width / 2
				and at.X < plotSize.X - 70 - width / 2
				and at.Y > 15
				and at.Y < plotSize.Y - creditHeight - 13
			then
				local key = "District_" .. district.Title
				local f = fullIcons[key]
				if not f then
					f = E.frame(
						blips,
						"DistrictName",
						UDim2.new(),
						UDim2.fromOffset(width, 22),
						Theme.Colors.HUD
					)
					f.BackgroundTransparency = 0.16
					E.corner(f, 5)
					local l = E.label(
						f,
						"",
						0,
						0,
						width,
						22,
						14,
						Theme.Colors.HUDText,
						Theme.Fonts.Strong
					)
					l.Name = "DistrictTitle"
					l.TextXAlignment = Enum.TextXAlignment.Center
					fullIcons[key] = f
				end
				f.Visible = true
				f.Size = UDim2.fromOffset(width, 22)
				f.Position = UDim2.fromOffset(at.X - width / 2, at.Y - 11)
				f.DistrictTitle.Text = name
				f.DistrictTitle.Size = UDim2.fromScale(1, 1)
				table.insert(districts, { frame = f, center = at, width = width })
			end
		end
		for _, p in fullPOIs do
			if
				(filters[p.Category] or (p.Also and filters[p.Also]))
				and not (goal and (p.Position - goal).Magnitude < 18)
			then
				local projected = (flat(p.Position) - mapCenter) * pixelsPerStud
				local crowded = false
				for _, prior in placed do
					if (prior - projected).Magnitude < 25 then
						crowded = true
						break
					end
				end
				if not crowded then
					local pin = put(p.Id, flat(p.Position), p.Icon, 28)
					if pin then
						News.mark(pin, p.NewsPercent or 0)
						local centre = projected + plotSize / 2
						table.insert(
							icons,
							Rect.new(centre - Vector2.new(15, 15), centre + Vector2.new(15, 15))
						)
					end
					if pin and registry and registry.Manual then
						local caption = pin:FindFirstChild("PlaceLabel") :: TextLabel?
						if not caption then
							caption = Instance.new("TextLabel")
							caption.Name, caption.BackgroundTransparency, caption.Size, caption.Position =
								"PlaceLabel",
								1,
								UDim2.fromOffset(140, 18),
								UDim2.new(0.5, -70, 1, 0)
							caption.TextColor3, caption.TextStrokeTransparency, caption.TextSize, caption.Font =
								Color3.new(1, 1, 1), 0.25, 14, Enum.Font.GothamMedium
							caption.Parent = pin
						end
						local title = L10n.display(p.Title or "")
						if (p.NewsPercent or 0) > 0 then
							title ..= " +" .. tostring(p.NewsPercent) .. "%"
						end
						caption.Text, caption.Visible = title, false
						if not textWidths[title] then
							local bounds = game:GetService("TextService"):GetTextSize(
								title,
								14,
								Enum.Font.GothamMedium,
								Vector2.new(4000, 24)
							)
							textWidths[title] = math.ceil(bounds.X) + 4
						end
						local at = projected + plotSize / 2
						table.insert(
							rectangles,
							Rect.new(at - Vector2.new(14, 14), at + Vector2.new(14, 14))
						)
						table.insert(
							captions,
							{ label = caption, center = at, width = textWidths[title] }
						)
					end
					table.insert(placed, projected)
				end
			end
		end
		local function clear(box: Rect): boolean
			for _, other in icons do
				if
					box.Min.X < other.Max.X
					and other.Min.X < box.Max.X
					and box.Min.Y < other.Max.Y
					and other.Min.Y < box.Max.Y
				then
					return false
				end
			end
			return true
		end
		for _, d in districts do
			local spot: Rect? = nil
			for _, shift in { 0, -24, 24, -46, 46 } do
				local at = d.center + Vector2.new(0, shift)
				local box =
					Rect.new(at - Vector2.new(d.width / 2, 11), at + Vector2.new(d.width / 2, 11))
				if at.Y > 11 and at.Y < plotSize.Y - creditHeight - 13 and clear(box) then
					spot = box
					break
				end
			end
			d.frame.Visible = spot ~= nil
			if spot then
				d.frame.Position = UDim2.fromOffset(spot.Min.X, spot.Min.Y)
				table.insert(rectangles, spot)
				table.insert(icons, spot)
			end
		end
		-- Place names only in open space. The icon remains available when another
		-- translated name is wider at this zoom level.
		for _, item in captions do
			local captionLow = item.center + Vector2.new(-item.width / 2, 15)
			local captionHigh = captionLow + Vector2.new(item.width, 18)
			if
				captionLow.X < 0
				or captionLow.Y < 0
				or captionHigh.X > plotSize.X
				or captionHigh.Y > plotSize.Y - creditHeight - 2
			then
				continue
			end
			local clearArea = true
			for _, r in rectangles do
				if
					captionLow.X < r.Max.X
					and captionHigh.X > r.Min.X
					and captionLow.Y < r.Max.Y
					and captionHigh.Y > r.Min.Y
				then
					clearArea = false
					break
				end
			end
			if clearArea then
				item.label.Size, item.label.Position =
					UDim2.fromOffset(item.width, 18), UDim2.new(0.5, -item.width / 2, 1, 1)
				item.label.Visible = true
				table.insert(rectangles, Rect.new(captionLow, captionHigh))
			end
		end
		if goal then
			put("Quest", flat(goal), "Quest", 38)
		end
		if ownMark then
			put("Waypoint", ownMark, "Map", 32)
		end
		if rootFrame then
			local p = put("Player", flat(rootFrame.Position), "Player", 30)
			if p then
				p.Rotation = math.deg(math.atan2(rootFrame.LookVector.X, -rootFrame.LookVector.Z))
			end
		end
	end
	local function setNews(edition: any)
		if not edition or newsDay == edition.Day then
			return
		end
		newsDay = edition.Day
		-- Preserve normal map order, including within the in-demand group.
		local regular, featured = {}, {}
		for i, point in pois do
			point.NewsPercent = News.percent(edition, point)
			table.insert(if point.NewsPercent > 0 then featured else regular, point)
			if miniPOIs[i] then
				News.mark(miniPOIs[i], point.NewsPercent)
			end
		end
		table.move(regular, 1, #regular, #featured + 1, featured)
		fullPOIs = featured
		fullDraw()
	end
	local rs = game:GetService("ReplicatedStorage")
	table.insert(
		connections,
		rs:GetAttributeChangedSignal("CityNews"):Connect(function()
			setNews(News.current())
		end)
	)
	setNews(News.current())
	local function close()
		big.Enabled, dragging, pointer = false, false, nil
		fullRaster:ClearAllChildren()
		blips:ClearAllChildren()
		table.clear(fullIcons)
		table.clear(routeLines)
		table.clear(textWidths)
		player.PlayerGui:SetAttribute("CityMapOpen", false)
	end
	local function open()
		if big.Enabled then
			close()
			return
		end
		if Modal.blocked(player.PlayerGui) then
			return
		end
		if roads then
			Geometry.full(fullRaster, registry, roads)
		end
		big.Enabled = true
		player.PlayerGui:SetAttribute("CityMapOpen", true)
		mapCenter, zoom = if rootFrame then flat(rootFrame.Position) else mapCenter, 1
		fullDraw()
	end
	opener.Activated:Connect(open)
	table.insert(
		connections,
		homeGui:GetAttributeChangedSignal("ShowOwnedHome"):Connect(function()
			local home = homeGui:GetAttribute("OwnedHomePosition")
			if typeof(home) ~= "Vector3" then
				return
			end
			if not big.Enabled then
				open()
			end
			if big.Enabled then
				mapCenter, zoom = flat(home), 2.5
				ownMark = nil
				homeGui:SetAttribute("NavigationPin", home)
				fullDraw()
			end
		end)
	)
	local closeButton =
		Button.create(panel, "×", UDim2.new(1, -62, 0, 10), UDim2.fromOffset(48, 48), close, true)
	closeButton.Name = "CloseMap"
	for i, row in
		{
			{ "City", L10n.text("Text.29ac06d87dcc") },
			{ "Work", L10n.text("Text.e0cd22932fe3") },
			{ "Car", L10n.text("Text.20f9adf72966") },
			{ "Shop", L10n.text("Text.f9d8c7ad0351") },
		}
	do
		local b = Button.create(panel, row[2], UDim2.new(), UDim2.fromOffset(120, 48), nil, true)
		b.Name = "Filter" .. i
		b.TextSize = 15
		b:SetAttribute("FilterEnabled", true)
		local drawing = Icon.create(b.Face, row[1], 7, 6, 36)
		local caption = b.Face:FindFirstChild("Caption") :: TextLabel
		caption.Position, caption.Size, caption.TextSize =
			UDim2.fromOffset(44, 0), UDim2.new(1, -48, 1, 0), 15
		b.Activated:Connect(function()
			filters[row[1]] = not filters[row[1]]
			b:SetAttribute("FilterEnabled", filters[row[1]])
			b.BackgroundColor3, b.TextColor3 =
				if filters[row[1]] then Theme.Colors.AccentSoft else Theme.Colors.Disabled,
				if filters[row[1]] then Theme.Colors.Ink else Theme.Colors.Muted
			local art = drawing:FindFirstChild("Drawing") :: ImageLabel
			art.ImageTransparency = if filters[row[1]] then 0 else 0.65
			fullDraw()
		end)
		filterButtons[i] = b
	end
	local zoomIn = Button.create(
		viewport,
		"+",
		UDim2.new(1, -60, 0, 12),
		UDim2.fromOffset(48, 48),
		function()
			zoom = math.min(8, zoom * 1.25)
			fullDraw()
		end
	)
	local zoomOut = Button.create(
		viewport,
		"−",
		UDim2.new(1, -60, 0, 68),
		UDim2.fromOffset(48, 48),
		function()
			zoom = math.max(0.45, zoom / 1.25)
			fullDraw()
		end,
		true
	)
	zoomIn.Name, zoomOut.Name, zoomIn.ZIndex, zoomOut.ZIndex = "ZoomIn", "ZoomOut", 12, 12
	local clear = Button.create(
		viewport,
		"",
		UDim2.new(1, -60, 1, -62),
		UDim2.fromOffset(48, 48),
		function()
			ownMark = nil
			player.PlayerGui:SetAttribute("NavigationPin", nil)
			fullDraw()
		end,
		true
	)
	clear.Name, clear.ZIndex = "ClearWaypoint", 12
	Icon.create(clear.Face, "Reset", 8, 8, 32)
	local fullCredit = E.label(
		viewport,
		if registry then L10n.text("Text.d40b512027c5") else L10n.text("Text.65e4968f92da"),
		10,
		0,
		600,
		22,
		12,
		Color3.new(1, 1, 1),
		Theme.Fonts.Body
	)
	fullCredit.ZIndex, fullCredit.TextStrokeTransparency = 11, 0.2
	local function layout()
		local width, height = big.AbsoluteSize.X, big.AbsoluteSize.Y
		local factor = if Input.TouchEnabled
			then 1
			else math.clamp(math.min(width / 1280, height / 720), 1, 2)
		bigScale.Scale = factor
		canvas.Size = UDim2.fromOffset(width / factor, height / factor)
		windowW, windowH = math.min(1180, width / factor - 24), math.min(650, height / factor - 20)
		panel.Position, panel.Size =
			UDim2.fromOffset((width / factor - windowW) / 2, (height / factor - windowH) / 2),
			UDim2.fromOffset(windowW, windowH)
		local filterColumns = if windowW < 490 then 2 else 4
		titleLabel.TextSize = if filterColumns == 2 then 20 else 28
		titleLabel.Size = UDim2.fromOffset(windowW - 148, 48)
		creditHeight = if filterColumns == 2 then 40 else 22
		local plotY = if filterColumns == 2 then 176 else 120
		viewport.Position = UDim2.fromOffset(16, plotY)
		plotSize = Vector2.new(windowW - 32, windowH - plotY - 14)
		viewport.Size = UDim2.fromOffset(plotSize.X, plotSize.Y)
		-- A short phone map still needs three separate 48 px targets.
		zoomIn.Position = UDim2.new(1, -60, 0, 4)
		zoomOut.Position = UDim2.new(1, -60, 0, 60)
		clear.Position = UDim2.new(1, -60, 0, math.max(116, plotSize.Y - 60))
		for i, b in filterButtons do
			local fw = (windowW - 32 - 8 * (filterColumns - 1)) / filterColumns
			b.Position, b.Size =
				UDim2.fromOffset(
					16 + (i - 1) % filterColumns * (fw + 8),
					62 + math.floor((i - 1) / filterColumns) * 56
				),
				UDim2.fromOffset(fw, 48)
		end
		fullCredit.Position, fullCredit.Size =
			UDim2.fromOffset(10, plotSize.Y - creditHeight - 2),
			UDim2.fromOffset(plotSize.X - 80, creditHeight)
		fullDraw()
	end
	connections[#connections + 1] = big:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	surface.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			dragging, pointer = true, input
			start, panStart = Vector2.new(input.Position.X, input.Position.Y), mapCenter
		end
	end)
	connections[#connections + 1] = Input.InputChanged:Connect(function(input)
		if not dragging or not big.Enabled then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch and input ~= pointer then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			and input.UserInputType ~= Enum.UserInputType.MouseMovement
		then
			return
		end
		local pixelsPerStud = math.max(plotSize.X, plotSize.Y) / SPAN * zoom
		mapCenter = panStart
			- (Vector2.new(input.Position.X, input.Position.Y) - start)
				/ (bigScale.Scale * pixelsPerStud)
		fullDraw()
	end)
	connections[#connections + 1] = Input.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.Touch and input ~= pointer then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.Touch
			and input.UserInputType ~= Enum.UserInputType.MouseButton1
		then
			return
		end
		dragging, pointer = false, nil
		local point = Vector2.new(input.Position.X, input.Position.Y)
		if (point - start).Magnitude < 6 and big.Enabled then
			local pixelsPerStud = math.max(plotSize.X, plotSize.Y) / SPAN * zoom
			ownMark = mapCenter
				+ ((point - viewport.AbsolutePosition) / bigScale.Scale - plotSize / 2)
					/ pixelsPerStud
			player.PlayerGui:SetAttribute("NavigationPin", Vector3.new(ownMark.X, 0, ownMark.Y))
			fullDraw()
		end
	end)
	surface.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom * (if input.Position.Z > 0 then 1.2 else 1 / 1.2), 0.45, 8)
			fullDraw()
		end
	end)
	layout()
	local redrawIn, radarIn = 0, 0
	local radius, elapsed, ownedCar = 115, 0, nil :: BasePart?
	connections[#connections + 1] = Run.RenderStepped:Connect(function(dt)
		if not rootFrame then
			return
		end
		local root = player.Character
			and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			rootFrame = frameAtDoor(root.CFrame)
		end
		assigned.update(dt)
		if navigation and rootFrame then
			route = navigation.update(
				dt,
				rootFrame.Position,
				if ownMark then Vector3.new(ownMark.X, 0, ownMark.Y) else goal,
				player:GetAttribute("InteriorId") ~= nil
			)
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local wanted = if humanoid and humanoid.SeatPart
			then 220 + math.min(90, humanoid.SeatPart.AssemblyLinearVelocity.Magnitude) * 1.2
			else 115
		if minimumRadius and rootFrame then
			wanted = math.max(wanted, minimumRadius(flat(rootFrame.Position)))
		end
		radius += (wanted - radius) * (1 - math.exp(-dt / 0.3))
		redrawIn -= dt
		if big.Enabled and redrawIn <= 0 then
			fullDraw()
			redrawIn = 0.2
		end
		local ancestor = parent:FindFirstChildOfClass("UIScale")
		local factor = if ancestor then ancestor.Scale else 1
		local d = card.AbsoluteSize.X / factor
		credit.Position, credit.Size = UDim2.fromOffset(1, d + 3), UDim2.fromOffset(d + 6, 16)
		opener.Position, opener.Size = card.Position, card.Size
		opener.Visible = card.Visible
		local cf = rootFrame :: CFrame
		local camera = workspace.CurrentCamera
		local forward = if camera then flat(camera.CFrame.LookVector) else flat(cf.LookVector)
		forward = if forward.Magnitude > 0.001 then forward.Unit else Vector2.new(0, -1)
		local right = Vector2.new(-forward.Y, forward.X)
		local heading = math.deg(math.atan2(forward.X, -forward.Y))
		local center = flat(cf.Position)
		local crop = radius * 2 / SPAN * PIXELS
		if drawRadar then
			radarIn -= dt
			if radarIn <= 0 then
				radarIn = 1 / 24
				drawRadar(center, right, forward, radius, d, route)
			end
			credit.Visible = false
		else
			raster.ImageRectSize, raster.ImageRectOffset, raster.Rotation =
				Vector2.one * crop, uv(center) * PIXELS - Vector2.one * crop / 2, -heading
		end
		local compactRadar = d < 96
		local target = if ownMark then Vector3.new(ownMark.X, 0, ownMark.Y) else goal
		local kind, ahead = nil, 0
		if target and #route >= 2 then
			kind, ahead = manoeuvre(route, cf.Position)
		end
		if target then
			local remaining = (flat(target) - center).Magnitude
			if remaining < 40 or not kind then
				kind, ahead = "Flag", remaining
			end
		end
		gps.Visible = kind ~= nil and card.Visible and gps:GetAttribute("Allowed") ~= false
		if gps.Visible then
			local h = gps.AbsoluteSize.Y / factor
			local edge = math.floor(h - 8)
			setGpsIcon(kind :: string, edge)
			if gpsIcon then
				gpsIcon.Position = UDim2.fromOffset(9, (h - edge) / 2)
			end
			gpsText.Position = UDim2.fromOffset(edge + 16, 0)
			gpsText.Size = UDim2.new(1, -(edge + 22), 1, 0)
			gpsText.TextSize = if h < 28 then 14 else 15
			gpsText.Text = L10n.distance(math.max(1, ahead * 0.28))
		end
		local claimed = {}
		local function hasRoom(at: Vector2, extent: number): boolean
			for _, slot in claimed do
				local gap = (extent + slot.extent) * 0.5 + 2
				if math.abs(slot.at.X - at.X) < gap and math.abs(slot.at.Y - at.Y) < gap then
					return false
				end
			end
			return true
		end
		local function place(frame: Frame, point: Vector2?, clampEdge: boolean, extent: number)
			frame.Visible = point ~= nil
			if not point then
				return
			end
			local delta = point - center
			local p = Vector2.new(delta:Dot(right), -delta:Dot(forward)) * (d / 2 - 15) / radius
			if p.Magnitude > d / 2 - 16 then
				if not clampEdge then
					frame.Visible = false
					return
				end
				p = p.Unit * (d / 2 - 16)
			end
			if not hasRoom(p, extent) then
				frame.Visible = false
				if frame == goalIcon then
					nearGoal.Visible = true
				end
				return
			end
			table.insert(claimed, { at = p, extent = extent })
			frame.Size = UDim2.fromOffset(extent, extent)
			frame.Position = UDim2.fromOffset((d - extent) / 2 + p.X, (d - extent) / 2 + p.Y)
		end
		nearGoal.Visible = false
		local playerSize = if compactRadar then 17 else 22
		nearGoal.Size = UDim2.fromOffset(playerSize + 4, playerSize + 4)
		place(playerIcon, center, true, playerSize)
		playerIcon.Rotation = math.deg(math.atan2(cf.LookVector.X, -cf.LookVector.Z)) - heading
		place(goalIcon, if goal then flat(goal) else nil, true, if compactRadar then 20 else 26)
		place(userIcon, ownMark, true, if compactRadar then 13 else 17)
		local home = homeGui:GetAttribute("OwnedHomePosition")
		place(
			homeIcon,
			if typeof(home) == "Vector3" then flat(home) else nil,
			false,
			if compactRadar then 14 else 18
		)
		local n = Vector2.new(Vector2.new(0, -1):Dot(right), -Vector2.new(0, -1):Dot(forward))
			* (d / 2 - 10)
		north.Visible = hasRoom(n, 14)
		north.Position = UDim2.fromOffset(d / 2 + n.X, d / 2 + n.Y)
		if north.Visible then
			table.insert(claimed, { at = n, extent = 14 })
		end
		elapsed += dt
		if elapsed >= 1 then
			elapsed, ownedCar = 0, nil
			local vehicles = workspace:FindFirstChild("Vehicles")
			if vehicles then
				for _, m in vehicles:GetChildren() do
					if
						m:IsA("Model")
						and m:GetAttribute("OwnerUserId") == player.UserId
						and m:GetAttribute("VehicleKind") == "Personal"
						and m.PrimaryPart
						and (m.PrimaryPart.Position - cf.Position).Magnitude > 12
					then
						ownedCar = m.PrimaryPart
						break
					end
				end
			end
		end
		place(
			carIcon,
			if ownedCar and ownedCar.Parent then flat(ownedCar.Position) else nil,
			false,
			if compactRadar then 12 else 16
		)
		local visibleRadius = radius * (d / 2 - 16) / math.max(1, d / 2 - 15)
		for i, p in pois do
			local position = flat(p.Position)
			local distance = (position - center).Magnitude
			local enabled = (filters[p.Category] or (p.Also and filters[p.Also]))
				and not (goal and (p.Position - goal).Magnitude < 18)
			local icon = miniPOIs[i]
			if enabled and distance <= visibleRadius then
				if not icon then
					icon = Icon.create(card, p.Icon, 0, 0, 23)
					icon.ZIndex = 4
					miniPOIs[i] = icon
					News.mark(icon, p.NewsPercent or 0)
				end
				place(icon, position, false, if compactRadar then 11 else 15)
			elseif icon then
				icon.Visible = false
				-- A small margin avoids rebuilding a pin while it crosses the radar rim.
				if not enabled or distance > visibleRadius * 1.25 then
					icon:Destroy()
					miniPOIs[i] = nil
				end
			end
		end
	end)
	task.spawn(function()
		local ids = { Assets.Icons, Assets.Controls }
		if not registry then
			table.insert(ids, Assets.Map)
		end
		local ok, reason = pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(ids)
		end)
		if not ok then
			warn("[UIV2] Artwork preload: " .. tostring(reason))
		end
	end)
	return {
		card = card,
		gps = gps,
		open = open,
		close = close,
		state = function(snapshot: any)
			setNews(News.current() or snapshot.CityNews)
			if snapshot.CivicFlow then
				for _, p in pois do
					if p.Id == "Passport" then
						p.Position = snapshot.CivicFlow.PassportEntry or p.Position
					end
				end
			end
		end,
		update = function(cf: CFrame?, target: Vector3?, _path: { Vector2 })
			rootFrame, goal = frameAtDoor(cf), if target and target.Y > -150 then target else nil
		end,
		destroy = function()
			assigned.destroy()
			if navigation then
				navigation.destroy()
			end
			close()
			for _, c in connections do
				c:Disconnect()
			end
			big:Destroy()
			opener:Destroy()
			gps:Destroy()
			card:Destroy()
		end,
	}
end
return LiveMap
