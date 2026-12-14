--!strict
-- Command Bar, Edit. Existing markers and authored pieces keep their transforms.
assert(not game:GetService("RunService"):IsRunning(), "Остановите Play")
local city = assert(workspace:FindFirstChild("City"), "Нет Workspace.City")
local roads = assert(city:FindFirstChild("Roads"), "Нет City.Roads")
local library = game.ServerStorage:FindFirstChild("TramBuilder")
local function folder(parent: Instance, name: string): Instance
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name, f.Parent = name, parent
	end
	return f
end
local function bounds(x: Instance): (CFrame, Vector3)
	if x:IsA("Model") then
		return x:GetBoundingBox()
	end
	local p = x :: BasePart
	return p.CFrame, p.Size
end
local history = game:GetService("ChangeHistoryService")
local record = history:TryBeginRecording("AutoCityMarkers")
local root = folder(city, "Markers")
local created = 0
local function add(kind: string, cf: CFrame, attrs: any)
	local group = folder(root, kind)
	for _, p in group:GetChildren() do
		if
			(attrs.Id and p:GetAttribute("Id") == attrs.Id)
			or (
				attrs.Route
				and p:GetAttribute("Route") == attrs.Route
				and p:GetAttribute("Order") == attrs.Order
			)
		then
			return
		end
	end
	local p = Instance.new("Part")
	p.Name = kind .. "_" .. (attrs.Id or attrs.Route .. "_" .. attrs.Order)
	p.Size, p.CFrame, p.Anchored, p.Transparency, p.CanCollide, p.CanTouch, p.CanQuery =
		Vector3.one, cf, true, 1, false, false, false
	for k, v in attrs do
		p:SetAttribute(k, v)
	end
	p:SetAttribute("AutoPlaced", true)
	p.Parent = group
	created += 1
end
local function guides(piece: any): { Vector3 }?
	local function read(x: Instance, source: CFrame, target: CFrame): { Vector3 }?
		local nodes = {}
		for _, g in x:GetDescendants() do
			local n = tonumber(g.Name:match("^Path_?(%d+)$") or g.Name:match("^Node_?(%d+)$") or "")
			if g.Name == "TrackStart" or g.Name == "Start" then
				n = 0
			end
			if g.Name == "TrackEnd" or g.Name == "End" then
				n = 10000
			end
			if not n or not (g:IsA("Attachment") or g:IsA("BasePart")) then
				continue
			end
			local pos = if g:IsA("Attachment") then g.WorldPosition else g.Position
			table.insert(nodes, { n, target:PointToWorldSpace(source:PointToObjectSpace(pos)) })
		end
		table.sort(nodes, function(a, b)
			return a[1] < b[1]
		end)
		if #nodes < 2 then
			return nil
		end
		local pts = {}
		for _, node in nodes do
			table.insert(pts, node[2])
		end
		return pts
	end
	local pivot = piece:GetPivot()
	local provided = read(piece, pivot, pivot)
	if provided then
		return provided
	end
	local template = library
		and library:FindFirstChild(piece:GetAttribute("Template") or piece.Name, true)
	if template and (template:IsA("Model") or template:IsA("BasePart")) then
		provided = read(template, template:GetPivot(), pivot)
		if provided then
			return provided
		end
	end
	local bed = piece:FindFirstChild("Bed", true) or piece:FindFirstChild("TrackBed", true)
	local cf, size = bounds(if bed and bed:IsA("BasePart") then bed else piece)
	if
		piece.Name:lower():find("curve")
		or piece.Name:lower():find("turn")
		or math.max(size.X, size.Z) < 1.5 * math.min(size.X, size.Z)
	then
		return nil
	end
	local v = if size.X > size.Z then cf.XVector * size.X / 2 else cf.ZVector * size.Z / 2
	return { cf.Position - v, cf.Position + v }
end
local pieces, buses = {}, {}
local incomplete = false
local objects = city:GetDescendants()
table.sort(objects, function(a, b)
	local an, bn = a:GetFullName(), b:GetFullName()
	if an ~= bn then
		return an < bn
	end
	if (a:IsA("Model") or a:IsA("BasePart")) and (b:IsA("Model") or b:IsA("BasePart")) then
		local x, y = a:GetPivot().Position, b:GetPivot().Position
		return x.X < y.X or (x.X == y.X and (x.Z < y.Z or (x.Z == y.Z and x.Y < y.Y)))
	end
	return false
end)
for _, obj in objects do
	if not (obj:IsA("Model") or obj:IsA("BasePart")) or obj:IsDescendantOf(root) then
		continue
	end
	local ancestor = obj.Parent
	local nested = false
	while ancestor and ancestor ~= city do
		if ancestor.Name:match("^T6_") or ancestor:GetAttribute("MarkerKind") then
			nested = true
			break
		end
		ancestor = ancestor.Parent
	end
	if nested then
		continue
	end
	local n = obj.Name:lower()
	local kind = obj:GetAttribute("MarkerKind")
	if obj:IsDescendantOf(roads) and obj.Name:match("^T6_") then
		local pts = guides(obj)
		if pts then
			table.insert(pieces, { obj = obj, pts = pts })
		else
			incomplete = true
			warn("Укажите Path_1…Path_N для " .. obj:GetFullName())
		end
	elseif kind == "Streetlight" or n:match("^streetlight") or n:match("^streetlamp") then
		local cf, size = bounds(obj)
		local pos = cf.Position
		local id = string.format(
			"Lamp_%d_%d_%d",
			math.round(pos.X * 10),
			math.round(pos.Y * 10),
			math.round(pos.Z * 10)
		)
		add("Streetlight", cf * CFrame.new(0, size.Y / 2, 0), { Id = id })
	elseif kind == "BusStop" or n:match("^bus_?stop") then
		table.insert(buses, obj)
	end
end
-- Walk joined endpoints. A branch, gap or ambiguous orientation needs a manual choice.
local function links(i: number, side: number): { any }
	local pts = pieces[i].pts
	local p = pts[if side == 1 then 1 else #pts]
	local hits = {}
	for j, other in pieces do
		if i == j then
			continue
		end
		for s = 1, 2 do
			if (p - other.pts[if s == 1 then 1 else #other.pts]).Magnitude <= 2 then
				table.insert(hits, { j, s })
			end
		end
	end
	return hits
end
if #pieces > 0 and not incomplete then
	local first, side, found = 1, 1, false
	local adjacency = {}
	for i in pieces do
		adjacency[i] = { links(i, 1), links(i, 2) }
		for k = 1, 2 do
			if #adjacency[i][k] > 1 then
				incomplete = true
			end
			if #adjacency[i][k] == 0 and not found then
				first, side, found = i, k, true
			end
		end
	end
	local ordered, visited = {}, {}
	local i = first
	while not incomplete and not visited[i] do
		visited[i] = true
		local piece = pieces[i]
		table.insert(ordered, { piece, side })
		local nextPiece = adjacency[i][3 - side][1]
		if not nextPiece then
			break
		end
		i, side = nextPiece[1], nextPiece[2]
	end
	if #ordered == #pieces and not incomplete then
		local index, stop, last = 0, 0, nil
		for _, entry in ordered do
			local piece, s = entry[1], entry[2]
			for j = 1, #piece.pts do
				local p = piece.pts[if s == 1 then j else #piece.pts + 1 - j]
				if not last or (p - last).Magnitude > 0.1 then
					index += 1
					add("Waypoint", CFrame.new(p), { Route = "Tram", Order = index })
					last = p
				end
			end
			if piece.obj.Name:match("^T6_Stop") then
				stop += 1
				local cf, size = bounds(piece.obj)
				local sideVector = if size.X > size.Z then cf.ZVector else cf.XVector
				local platform = piece.obj:FindFirstChild("Platform", true)
				local pos = if platform and platform:IsA("BasePart")
					then platform.Position + Vector3.yAxis * platform.Size.Y / 2
					else cf.Position + sideVector * (math.min(size.X, size.Z) / 2 + 2)
				add("Stop", CFrame.new(pos), {
					Route = "Tram",
					Order = stop,
					Label = piece.obj:GetAttribute("Label") or "Остановка " .. stop,
				})
			end
		end
	else
		warn(
			"Путь T6 разорван или ветвится. Поставьте Waypoint и Stop вручную."
		)
	end
end
local busPath = {}
local waypoints = root:FindFirstChild("Waypoint")
if waypoints then
	for _, p in waypoints:GetChildren() do
		if
			p:IsA("BasePart")
			and p:GetAttribute("Route") == "Bus"
			and typeof(p:GetAttribute("Order")) == "number"
		then
			table.insert(busPath, p)
		end
	end
end
table.sort(busPath, function(a, b)
	return a:GetAttribute("Order") < b:GetAttribute("Order")
end)
local function distanceAlong(p: Vector3): number
	local best, at, length = math.huge, 0, 0
	for i = 2, #busPath do
		local a, b = busPath[i - 1].Position, busPath[i].Position
		local d = b - a
		if d.Magnitude == 0 then
			continue
		end
		local t = math.clamp((p - a):Dot(d) / d:Dot(d), 0, 1)
		local distance = (p - a - d * t).Magnitude
		if distance < best then
			best, at = distance, length + t * d.Magnitude
		end
		length += d.Magnitude
	end
	return at
end
if #buses > 0 and #busPath >= 2 then
	table.sort(buses, function(a, b)
		return distanceAlong(a:GetPivot().Position) < distanceAlong(b:GetPivot().Position)
	end)
	for i, obj in buses do
		add("Stop", obj:GetPivot(), {
			Route = "Bus",
			Order = i,
			Label = obj:GetAttribute("Label") or "Остановка " .. i,
		})
	end
elseif #buses > 0 then
	warn(
		"Найдены автобусные павильоны. Для порядка остановок задайте Waypoint с Route=Bus."
	)
end
if record then
	history:FinishRecording(record, Enum.FinishRecordingOperation.Commit)
end
print("Добавлено маркеров: " .. created .. ". Запустите validate_city.")
