--!strict
local Art = require(script.Parent.Art)
local E = require(script.Parent.UI.Elements)
local Theme = require(script.Parent.UI.Theme)
local Map = {}
Map.POIs = {
	{ "Passport", "Паспорт", Vector2.new(-3, 356), "Город" },
	{ "Bank", "Банк", Vector2.new(-58, 125), "Город" },
	{ "Phone", "Связь", Vector2.new(403, 99), "Магазины" },
	{ "Courier", "Курьер", Vector2.new(-145, 326), "Работа" },
	{ "Factory", "Завод", Vector2.new(-445, 317), "Работа" },
	{ "School", "Автошкола", Vector2.new(435, 390), "Транспорт" },
	{ "Dealer", "Автосалон", Vector2.new(195, 105), "Транспорт" },
	{ "Fuel", "Заправка", Vector2.new(270, 111), "Транспорт" },
	{ "Impound", "Штрафстоянка", Vector2.new(-500, 450), "Транспорт" },
}
Map.Player = Vector2.new(-35, 315)
Map.Goal = Map.POIs[1][3] :: Vector2 -- One entrance target for HUD, map and marker.
Map.Waypoint = nil :: Vector2?
local MIN = Vector2.new(-1120, -729)
local SPAN = 2240
local PIXELS = 1024 -- Roblox's uploaded raster resolution (source PNG is 2048px)
function Map.uv(point: Vector2): Vector2
	return (point - MIN) / SPAN
end
function Map.radar(
	parent: Instance,
	x: number,
	y: number,
	diameter: number,
	range: number,
	heading: number
)
	local frame = E.frame(
		parent,
		"Radar",
		UDim2.fromOffset(x, y),
		UDim2.fromOffset(diameter, diameter),
		Color3.fromHex("0B1524")
	)
	E.corner(frame, diameter)
	E.stroke(frame, Color3.fromHex("DCE7ED"), 3)
	frame.BackgroundTransparency = 0.08
	local map = Instance.new("ImageLabel")
	map.Size, map.Position = UDim2.fromOffset(diameter - 8, diameter - 8), UDim2.fromOffset(4, 4)
	map.BackgroundTransparency, map.Image, map.ImageTransparency = 1, Art.Images.Map, 0.08
	local crop = range * 2 / SPAN * PIXELS
	local center = Map.uv(Map.Player) * PIXELS
	map.ImageRectOffset, map.ImageRectSize = center - Vector2.one * crop / 2, Vector2.one * crop
	map.Rotation, map.Parent = -heading, frame
	E.corner(map, diameter)
	local radius = diameter / 2 - 16
	local angle = math.rad(heading)
	local function project(point: Vector2): Vector2
		local delta = (point - Map.Player) / range * radius
		return Vector2.new(
			delta.X * math.cos(angle) + delta.Y * math.sin(angle),
			-delta.X * math.sin(angle) + delta.Y * math.cos(angle)
		)
	end
	for _, poi in Map.POIs do
		local delta = project(poi[3] :: Vector2)
		if delta.Magnitude < radius - 10 and poi[1] ~= "Passport" then
			Art.icon(
				frame,
				poi[1] :: string,
				diameter / 2 + delta.X - 11,
				diameter / 2 + delta.Y - 11,
				22
			)
		end
	end
	local function special(point: Vector2, icon: string, size: number)
		local delta = project(point)
		if delta.Magnitude > radius then
			delta = delta.Unit * radius
		end
		Art.icon(
			frame,
			icon,
			diameter / 2 + delta.X - size / 2,
			diameter / 2 + delta.Y - size / 2,
			size
		)
	end
	special(Map.Goal, "Quest", 30)
	if Map.Waypoint then
		special(Map.Waypoint, "Map", 26)
	end
	local player = Art.icon(frame, "Player", diameter / 2 - 15, diameter / 2 - 15, 30)
	player.Rotation = 0 -- Static demo avatar faces along the preview camera.
	local north = project(Map.Player + Vector2.new(0, -range))
	local n = E.label(
		frame,
		"N",
		diameter / 2 + north.X - 8,
		diameter / 2 + north.Y - 10,
		16,
		20,
		14,
		Color3.new(1, 1, 1),
		Theme.Fonts.Strong
	)
	n.TextXAlignment = Enum.TextXAlignment.Center
	return frame
end
function Map.full(parent: Instance, x: number, y: number, w: number, h: number): Frame
	local UIS = game:GetService("UserInputService")
	local viewport = E.frame(
		parent,
		"CityMap",
		UDim2.fromOffset(x, y),
		UDim2.fromOffset(w, h),
		Color3.fromHex("142632")
	)
	viewport.ClipsDescendants, viewport.Active = true, true
	E.corner(viewport, 18)
	local size = math.min(w, h)
	local pan = Vector2.new(w / 2 - size / 2, h / 2 - size / 2)
	local map = Instance.new("ImageLabel")
	map.Image, map.BackgroundTransparency, map.Parent = Art.Images.Map, 1, viewport
	local blips = E.frame(viewport, "MapBlips", UDim2.new(), UDim2.fromScale(1, 1))
	local enabled: { [string]: boolean } = {}
	local function render()
		map.Position, map.Size = UDim2.fromOffset(pan.X, pan.Y), UDim2.fromOffset(size, size)
		blips:ClearAllChildren()
		local function put(point: Vector2, icon: string, s: number)
			local p = pan + Map.uv(point) * size
			Art.icon(blips, icon, p.X - s / 2, p.Y - s / 2, s)
		end
		local placed: { Vector2 } = {}
		for _, poi in Map.POIs do
			if enabled[poi[4] :: string] ~= false then
				local location = pan + Map.uv(poi[3] :: Vector2) * size
				local crowded = false
				for _, previous in placed do
					if (previous - location).Magnitude < 23 then
						crowded = true
					end
				end
				if poi[1] ~= "Passport" and not crowded then
					put(poi[3] :: Vector2, poi[1] :: string, 24)
					table.insert(placed, location)
				end
			end
		end
		put(Map.Goal, "Quest", 40)
		put(Map.Player, "Player", 32)
		if Map.Waypoint then
			put(Map.Waypoint, "Map", 36)
		end
	end
	local dragging = false
	local start = Vector2.zero
	local startPan = Vector2.zero
	local scale = parent:FindFirstAncestorOfClass("ScreenGui")
	local root = scale and scale:FindFirstChild("Canvas")
	local uiScale = root and root:FindFirstChildOfClass("UIScale")
	local factor = if uiScale then uiScale.Scale else 1
	local function pos(input: InputObject): Vector2
		return Vector2.new(input.Position.X, input.Position.Y)
	end
	viewport.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging, start, startPan = true, pos(input), pan
		end
	end)
	local connections = {}
	table.insert(
		connections,
		UIS.InputChanged:Connect(function(input)
			if
				dragging
				and (
					input.UserInputType == Enum.UserInputType.MouseMovement
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				pan = startPan + (pos(input) - start) / factor
				render()
			end
		end)
	)
	table.insert(
		connections,
		UIS.InputEnded:Connect(function(input)
			if
				dragging
				and (
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				)
			then
				dragging = false
				if (pos(input) - start).Magnitude < 6 then
					local at = (pos(input) - viewport.AbsolutePosition) / factor
					local uv = (at - pan) / size
					if uv.X < 0 or uv.X > 1 or uv.Y < 0 or uv.Y > 1 then
						return
					end
					Map.Waypoint = MIN + uv * SPAN
					render()
				end
			end
		end)
	)
	viewport.Destroying:Connect(function()
		for _, c in connections do
			c:Disconnect()
		end
	end)
	local function zoom(mult: number)
		local old = size
		size = math.clamp(size * mult, math.min(w, h), math.min(w, h) * 5)
		pan = Vector2.new(w / 2, h / 2) - (Vector2.new(w / 2, h / 2) - pan) * size / old
		render()
	end
	for _, category in { "Город", "Работа", "Транспорт", "Магазины" } do
		viewport:GetAttributeChangedSignal(category):Connect(function()
			enabled[category] = viewport:GetAttribute(category) ~= false
			render()
		end)
	end
	viewport.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom(if input.Position.Z > 0 then 1.2 else 1 / 1.2)
		end
	end)
	local Button = require(script.Parent.UI.Button)
	Button.create(viewport, "+", UDim2.fromOffset(w - 60, 12), UDim2.fromOffset(48, 48), function()
		zoom(1.25)
	end)
	Button.create(
		viewport,
		"−",
		UDim2.fromOffset(w - 60, 68),
		UDim2.fromOffset(48, 48),
		function()
			zoom(0.8)
		end,
		true
	)
	local credit = E.label(
		viewport,
		"© OpenStreetMap contributors",
		10,
		h - 25,
		w - 20,
		22,
		12,
		Color3.new(1, 1, 1),
		Theme.Fonts.Body
	)
	credit.TextStrokeTransparency = 0.25
	viewport:SetAttribute("MapReady", true)
	render()
	return viewport
end
return Map
