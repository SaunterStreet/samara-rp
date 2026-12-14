--!strict
-- Native map strokes from CityRegistry/RoadGraph; no external texture upload.
local Drawing = {}
-- Five floats per undirected stroke. The HUD and the open map share one buffer.
local STRIDE = 20
function Drawing.roads(registry: any): buffer
	local graph = registry.RoadGraph
	local count = 0
	-- Only drivable roads: the pedestrian graph drew every pavement as a stray grey line.
	local function wanted(edge: any): boolean
		return (not registry.Manual or edge[1] <= edge[2]) and not edge[5]
	end
	for _, edge in graph.edges do
		if wanted(edge) then
			count += 1
		end
	end
	local data = buffer.create(count * STRIDE)
	local offset = 0
	for _, edge in graph.edges do
		if not wanted(edge) then
			continue
		end
		local a, b = graph.nodes[edge[1]], graph.nodes[edge[2]]
		buffer.writef32(data, offset, a[1])
		buffer.writef32(data, offset + 4, a[2])
		buffer.writef32(data, offset + 8, b[1])
		buffer.writef32(data, offset + 12, b[2])
		buffer.writef32(data, offset + 16, math.clamp(edge[4] * 0.6, 8, 22))
		offset += STRIDE
	end
	return data
end
local function pointAt(data: buffer, offset: number): Vector2
	return Vector2.new(buffer.readf32(data, offset), buffer.readf32(data, offset + 4))
end
-- A spawn plaza can be hundreds of studs from the nearest drivable centreline.
-- Share this zoom with the projected roads, destinations and player arrow.
function Drawing.minimumRadarRadius(roads: buffer): (Vector2) -> number
	local previous: Vector2? = nil
	local radius = 140
	return function(point: Vector2): number
		if not previous or (point - previous).Magnitude > 24 then
			previous = point
			local nearest = math.huge
			for offset = 0, buffer.len(roads) - STRIDE, STRIDE do
				local a, b = pointAt(roads, offset), pointAt(roads, offset + 8)
				local ab = b - a
				local t = math.clamp((point - a):Dot(ab) / math.max(0.001, ab:Dot(ab)), 0, 1)
				nearest = math.min(nearest, (point - a - ab * t).Magnitude)
			end
			radius = if nearest < math.huge then math.clamp(nearest * 1.55 + 48, 140, 1300) else 140
		end
		return radius
	end
end
local Theme = require(script.Parent.Parent.ui.Theme)
local function stroke(parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name, frame.AnchorPoint, frame.BorderSizePixel, frame.Active =
		"RoadGraphStroke", Vector2.one * 0.5, 0, false
	frame.BackgroundColor3, frame.Parent = Theme.Colors.Road, parent
	return frame
end
function Drawing.full(parent: ImageLabel, registry: any, roads: buffer)
	parent.Image, parent.BackgroundTransparency, parent.BackgroundColor3 =
		"", 0, Theme.Colors.MapGround
	for offset = 0, buffer.len(roads) - STRIDE, STRIDE do
		local a, b = pointAt(roads, offset), pointAt(roads, offset + 8)
		local delta = b - a
		local line = stroke(parent)
		local center = ((a + b) / 2 - registry.Map.Min) / registry.Map.Span
		line.Position, line.Size, line.Rotation =
			UDim2.fromScale(center.X, center.Y),
			UDim2.fromScale(
				delta.Magnitude / registry.Map.Span,
				buffer.readf32(roads, offset + 16) / registry.Map.Span
			),
			math.deg(math.atan2(delta.Y, delta.X))
	end
end
local function clip(a: Vector2, b: Vector2, radius: number): (Vector2?, Vector2?)
	local d = b - a
	local aa = d:Dot(d)
	if aa < 0.0001 then
		return nil, nil
	end
	local bb, cc = 2 * a:Dot(d), a:Dot(a) - radius * radius
	local disc = bb * bb - 4 * aa * cc
	if disc < 0 then
		return nil, nil
	end
	local first, last =
		math.max(0, (-bb - math.sqrt(disc)) / (2 * aa)),
		math.min(1, (-bb + math.sqrt(disc)) / (2 * aa))
	if first >= last then
		return nil, nil
	end
	return a + d * first, a + d * last
end
function Drawing.radar(
	parent: ImageLabel,
	roads: buffer
): (Vector2, Vector2, Vector2, number, number, { Vector3 }?) -> ()
	parent.Image, parent.BackgroundTransparency, parent.BackgroundColor3 =
		"", 0, Theme.Colors.MapGround
	local lines = {}
	return function(
		center: Vector2,
		right: Vector2,
		forward: Vector2,
		radius: number,
		diameter: number,
		route: { Vector3 }?
	)
		local count = 0
		local pixels = diameter / 2 - 15
		local function project(p: Vector2): Vector2
			local d = p - center
			return Vector2.new(d:Dot(right), -d:Dot(forward)) * pixels / radius
		end
		for offset = 0, buffer.len(roads) - STRIDE, STRIDE do
			local start, finish = pointAt(roads, offset), pointAt(roads, offset + 8)
			local reach = radius * 1.5
			if
				math.max(start.X, finish.X) < center.X - reach
				or math.min(start.X, finish.X) > center.X + reach
				or math.max(start.Y, finish.Y) < center.Y - reach
				or math.min(start.Y, finish.Y) > center.Y + reach
			then
				continue
			end
			local width = math.max(3, buffer.readf32(roads, offset + 16) * pixels / radius)
			local a, b =
				clip(project(start), project(finish), math.max(1, diameter / 2 - 7 - width / 2))
			if a and b then
				count += 1
				local line = lines[count]
				if not line then
					line = stroke(parent)
					lines[count] = line
				end
				line.BackgroundColor3, line.ZIndex = Theme.Colors.Road, 1
				local middle, delta = (a + b) / 2 + Vector2.one * (diameter - 8) / 2, b - a
				line.Visible, line.Position, line.Size, line.Rotation =
					true,
					UDim2.fromOffset(middle.X, middle.Y),
					UDim2.fromOffset(delta.Magnitude, width),
					math.deg(math.atan2(delta.Y, delta.X))
			end
		end
		if route then
			for i = 1, #route - 1 do
				local a, b = route[i], route[i + 1]
				local function display(p: Vector3): Vector2
					local offset = Vector2.new(p.X, p.Z) - center
					return Vector2.new(offset:Dot(right), -offset:Dot(forward)) * pixels / radius
				end
				local s, e = clip(display(a), display(b), math.max(1, diameter / 2 - 8))
				if s and e then
					count += 1
					local line = lines[count] or stroke(parent)
					lines[count] = line
					local mid, delta = (s + e) / 2 + Vector2.one * (diameter - 8) / 2, e - s
					line.BackgroundColor3, line.ZIndex = Theme.Colors.Route, 2
					line.Position, line.Size, line.Rotation, line.Visible =
						UDim2.fromOffset(mid.X, mid.Y),
						UDim2.fromOffset(delta.Magnitude + 4, 7),
						math.deg(math.atan2(delta.Y, delta.X)),
						true
				end
			end
		end
		for i = count + 1, #lines do
			lines[i].Visible = false
		end
	end
end
return Drawing
