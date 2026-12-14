--!strict
-- Edit installer. Input is the checked-in order.json. The former paint layer is archived on commit.
local Collection = game:GetService("CollectionService")
local Storage = game:GetService("ServerStorage")
local RoadOrder = {}
local V = Vector3.new
local white = Color3.fromRGB(227, 227, 214)
local yellow = Color3.fromRGB(236, 187, 61)
local dark = Color3.fromRGB(37, 43, 44)
local metal = Color3.fromRGB(131, 139, 137)
local blue = Color3.fromRGB(36, 91, 152)

local function folder(name: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
local function model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode, m.Parent = name, Enum.ModelStreamingMode.Atomic, parent
	return m
end
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
		true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function cylinder(
	parent: Instance,
	name: string,
	depth: number,
	diameter: number,
	cf: CFrame,
	color: Color3
): Part
	local p = part(
		parent,
		name,
		V(depth, diameter, diameter),
		cf * CFrame.Angles(0, math.pi / 2, 0),
		color
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end
local function vertical(
	parent: Instance,
	name: string,
	h: number,
	diameter: number,
	cf: CFrame
): Part
	local p =
		part(parent, name, V(h, diameter, diameter), cf * CFrame.Angles(0, 0, math.pi / 2), metal)
	p.Shape, p.Material, p.CastShadow = Enum.PartType.Cylinder, Enum.Material.Metal, true
	return p
end
local function plateText(p: BasePart, text: string, color: Color3): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.PixelsPerStud, gui.LightInfluence = "Face", Enum.NormalId.Front, 85, 0.2
	gui.SizingMode, gui.MaxDistance, gui.Parent = Enum.SurfaceGuiSizingMode.PixelsPerStud, 230, p
	if text == "" then
		return gui
	end
	local l = Instance.new("TextLabel")
	l.Name, l.BackgroundTransparency, l.Size = "Legend", 1, UDim2.fromScale(1, 1)
	l.Font, l.Text, l.TextScaled, l.TextColor3 = Enum.Font.GothamBold, text, true, color
	l.Parent = gui
	return gui
end
local function shape(
	gui: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	angle: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size =
		Vector2.new(0.5, 0.5), UDim2.fromScale(x, y), UDim2.fromScale(w, h)
	f.Rotation, f.BorderSizePixel, f.BackgroundColor3, f.Parent = angle or 0, 0, color, gui
	return f
end
local function dot(gui: Instance, x: number, y: number, d: number, color: Color3)
	local f = shape(gui, x, y, d, d, color)
	local round = Instance.new("UICorner")
	round.CornerRadius, round.Parent = UDim.new(0.5, 0), f
end
local function walker(gui: Instance, color: Color3, walking: boolean)
	dot(gui, 0.47, 0.18, 0.17, color)
	shape(gui, 0.48, 0.43, 0.16, 0.39, color, if walking then 8 else 0)
	shape(gui, 0.38, 0.42, 0.09, 0.29, color, if walking then 35 else 5)
	shape(gui, 0.60, 0.42, 0.09, 0.27, color, if walking then -47 else -5)
	shape(gui, 0.39, 0.72, 0.10, 0.34, color, if walking then 25 else 3)
	shape(gui, 0.56, 0.73, 0.10, 0.35, color, if walking then -36 else -3)
end
local function customFace(m: Model, cf: CFrame, row: any)
	local kind = row.kind
	local origin = cf * CFrame.new(0, 8.85, -0.16)
	if kind:match("^Limit") then
		cylinder(m, "EnamelRim", 0.12, 3.48, origin, Color3.fromRGB(187, 40, 41))
		cylinder(m, "Enamel", 0.035, 2.86, origin * CFrame.new(0, 0, -0.08), white)
		local face = part(m, "Speed", V(2.32, 1.84, 0.02), origin * CFrame.new(0, 0, -0.12), white)
		face.Transparency = 1
		plateText(face, kind:sub(6), dark)
	elseif kind == "Direction" then
		local rim = part(m, "Rim", V(7.9, 2.5, 0.15), origin, white)
		local plate =
			part(m, "Destination", V(7.67, 2.27, 0.05), rim.CFrame * CFrame.new(0, 0, -0.12), blue)
		plateText(plate, row.text, white)
	elseif kind == "Photo" then
		local board = part(m, "PhotoWarning", V(3.7, 2.34, 0.13), origin, white)
		local gui = plateText(board, "", dark)
		shape(gui, 0.49, 0.56, 0.63, 0.45, dark)
		shape(gui, 0.4, 0.32, 0.23, 0.11, dark)
		dot(gui, 0.53, 0.56, 0.29, white)
		dot(gui, 0.53, 0.56, 0.18, dark)
	else
		local board = part(m, "ResidentialZone", V(3.45, 3.90, 0.15), origin, white)
		local p =
			part(m, "BlueEnamel", V(3.24, 3.69, 0.03), board.CFrame * CFrame.new(0, 0, -0.10), blue)
		local gui = plateText(p, "", white)
		shape(gui, 0.31, 0.32, 0.38, 0.31, white)
		for _, xx in { 0.22, 0.38 } do
			shape(gui, xx, 0.30, 0.08, 0.11, blue)
		end
		shape(gui, 0.34, 0.69, 0.47, 0.14, white)
		shape(gui, 0.35, 0.59, 0.28, 0.13, white)
		for _, xx in { 0.20, 0.48 } do
			dot(gui, xx, 0.77, 0.095, white)
		end
		local symbol = shape(gui, 0.75, 0.54, 0.32, 0.72, blue)
		walker(symbol, white, true)
		if kind == "ResidentialEnd" then
			shape(gui, 0.5, 0.5, 0.09, 1.35, Color3.fromRGB(210, 55, 49), 42)
		end
	end
end
local function makeSign(parent: Instance, palette: Instance, row: any, cf: CFrame, i: number)
	local src = assert(palette:FindFirstChild(row.source), row.source) :: Model
	local m = src:Clone()
	m.Name = string.format("%s_%03d", row.kind, i)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local old, sz = m:GetBoundingBox()
	-- Imported enamel is on local +Z. Our custom sign faces and signal heads use local -Z.
	local target = cf * CFrame.new(0, sz.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
	m:PivotTo(target * old:ToObjectSpace(m:GetPivot()))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		end
	end
	m:SetAttribute("Kind", row.kind)
	m:SetAttribute("PaletteSource", row.source)
	if row.source == "In_Sign_Pole_01" then
		customFace(m, cf, row)
	end
	m.Parent = parent
end
local function makeHead(parent: Instance, row: any, cf: CFrame, index: number): CFrame
	local m = model(string.format("%s_%s_%02d", row.id, row.group, index), parent)
	m:SetAttribute("SignalGroup", row.group)
	m:SetAttribute("JunctionId", row.id)
	local pedestrian = row.kind == "Pedestrian"
	local rail = row.kind == "Tram"
	local h = if pedestrian then 6.25 else 10.2
	local mast = vertical(m, "Mast", h + 0.35, 0.27, cf * CFrame.new(0, (h + 0.35) / 2, 0))
	m.PrimaryPart = mast
	vertical(m, "Foot", 0.25, 0.55, cf * CFrame.new(0, 0.12, 0))
	local base = cf * CFrame.new(0, h, -0.47)
	local width = if rail then 2.95 else 1.36
	local height = if rail or pedestrian then 2.50 else 3.73
	local housing = part(m, "Housing", V(width, height, 0.79), base, dark)
	housing.CastShadow = true
	local function lamp(role: string, x: number, y: number)
		local spot = base * CFrame.new(x, y, -0.45)
		local lens = cylinder(m, role, 0.10, if rail then 0.68 else 0.86, spot, dark)
		lens:SetAttribute("Lamp", role)
		if pedestrian then
			local icon = part(
				m,
				role .. "Symbol",
				V(0.80, 0.82, 0.02),
				spot * CFrame.new(0, 0, -0.065),
				dark
			)
			icon.Transparency = 1
			local g = plateText(icon, "", dark)
			walker(g, Color3.fromRGB(20, 29, 26), role == "Green")
		end
		part(
			m,
			"Visor",
			V(if rail then 0.83 else 1.04, 0.095, 0.58),
			spot * CFrame.new(0, if rail then 0.398 else 0.49, -0.19) * CFrame.Angles(-0.10, 0, 0),
			dark
		)
	end
	if rail then
		for _, x in { -0.90, 0, 0.90 } do
			lamp("RailTop", x, 0.51)
		end
		lamp("RailGo", 0, -0.57)
	elseif pedestrian then
		lamp("Red", 0, 0.57)
		lamp("Green", 0, -0.57)
	else
		lamp("Red", 0, 1.15)
		lamp("Yellow", 0, 0)
		lamp("Green", 0, -1.15)
	end
	Collection:AddTag(m, "RoadSignalHead")
	return cf
end
local function makeCamera(parent: Instance, row: any, cf: CFrame, signal: boolean)
	local m = model(row.id, parent)
	if not signal then
		m.PrimaryPart = vertical(m, "Mast", 9.6, 0.28, cf * CFrame.new(0, 4.8, 0))
	end
	local h = if signal then 8.15 else 9.4
	local arm = part(m, "Mount", V(1.54, 0.21, 0.24), cf * CFrame.new(0.65, h, 0), metal)
	if not m.PrimaryPart then
		m.PrimaryPart = arm
	end
	local body = cf * CFrame.new(1.26, h + 0.32, -0.05) * CFrame.Angles(-0.11, 0, 0)
	part(m, "WeatherCover", V(1.36, 0.18, 2.05), body * CFrame.new(0, 0.48, -0.15), metal)
	part(m, "Housing", V(1.23, 0.91, 1.74), body, Color3.fromRGB(169, 175, 172))
	local front = body * CFrame.new(0, 0, -0.91)
	cylinder(m, "Objective", 0.14, 0.51, front * CFrame.new(-0.27, 0, 0), dark)
	local flash = part(m, "Flash", V(0.40, 0.40, 0.065), front * CFrame.new(0.31, 0, -0.04), dark)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Enabled, light.Parent = 16, 2, false, flash
end
local function trigger(parent: Instance, row: any, at: Vector3)
	local u = V(row.u[1], 0, row.u[2])
	local p = part(
		parent,
		row.id,
		V(row.width, 7, 0.10),
		CFrame.lookAt(at + V(0, 3.5, 0), at + V(0, 3.5, 0) + u),
		dark
	)
	p.Transparency = 1
	p:SetAttribute("EquipmentId", row.id)
	p:SetAttribute("JunctionId", row.junction)
	p:SetAttribute("SignalGroup", row.group)
	p:SetAttribute("SpeedLimit", row.limit)
	p:SetAttribute("Street", row.street)
	p:SetAttribute("Monitored", row.monitored ~= false)
	p:SetAttribute("Mode", row.mode or "Road")
	if row.monitored ~= false then
		Collection:AddTag(p, "RoadCameraTrigger")
	end
end
local function filters(city: Instance, roads: Instance): (RaycastParams, OverlapParams)
	local pavement: { Instance } = { workspace.Terrain }
	local v3 = roads:FindFirstChild("CityV3")
	assert(v3, "City.Roads.CityV3")
	for _, name in { "Asphalt", "Sidewalk", "Median", "TrainingYard" } do
		local f = v3:FindFirstChild(name)
		if f then
			table.insert(pavement, f)
		end
	end
	for _, parent in
		{
			roads:FindFirstChild("Baked_Stage1"),
			v3:FindFirstChild("VolgaBridge"),
			v3:FindFirstChild("EnvironmentSurfaces"),
		}
	do
		if parent then
			for _, p in parent:GetDescendants() do
				if
					p:IsA("BasePart")
					and (
						p.Name:match("^Asphalt")
						or p.Name:match("^Sidewalk")
						or p.Name == "BridgeDeck"
						or p.Name == "Footpath"
					)
				then
					table.insert(pavement, p)
				end
			end
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, pavement, true
	local scenery: { Instance } = {}
	for _, v in city:GetChildren() do
		if v ~= roads and v.Name ~= "Markers" and v.Name ~= "Doors" then
			table.insert(scenery, v)
		end
	end
	for _, name in { "Shelters", "TramAvenue", "TrolleyContactNetwork" } do
		local v = v3:FindFirstChild(name)
		if v then
			table.insert(scenery, v)
		end
	end
	local overlaps = OverlapParams.new()
	overlaps.FilterType, overlaps.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, scenery
	return ray, overlaps
end
local function ground(ray: RaycastParams, x: number, z: number): (Vector3, Instance)
	local hit = workspace:Raycast(V(x, 100, z), V(0, -260, 0), ray)
	assert(hit, ("Нет основания X=%.1f Z=%.1f"):format(x, z))
	return hit.Position, hit.Instance
end
local function newPlacement(ray: RaycastParams, overlaps: OverlapParams, reserved: { Vector3 }?)
	local taken: { [string]: { Vector3 } } = {}
	local function cell(x: number, z: number): string
		return math.floor(x / 10) .. ":" .. math.floor(z / 10)
	end
	for _, p in reserved or {} do
		local key = cell(p.X, p.Z)
		taken[key] = taken[key] or {}
		table.insert(taken[key], p)
	end
	local function clear(p: Vector3, near: number): boolean
		for dx = -1, 1 do
			for dz = -1, 1 do
				for _, v in taken[cell(p.X + 10 * dx, p.Z + 10 * dz)] or {} do
					if (p - v).Magnitude < near then
						return false
					end
				end
			end
		end
		return true
	end
	return function(row: any, gap: number, rail: boolean): (CFrame, number)
		local u = V(row.u[1], 0, row.u[2]).Unit
		local side = V(-u.Z, 0, u.X)
		local along = if row.kind == "Pedestrian" then side else u
		local outside = if row.kind == "Pedestrian" then u else side
		local initial = V(row.at[1], 0, row.at[2])
		local best: CFrame? = nil
		local score = math.huge
		for _, out in (if rail then { 0 } else { 0, 2.5, 5, 8, 12, 16, 21 }) do
			for _, step in { 0, -3.8, 3.8, -7.6, 7.6, -11.4, 11.4, -16, 16 } do
				local q = initial + along * step + outside * out
				local p, support = ground(ray, q.X, q.Z)
				local cf = CFrame.lookAt(p, p - u)
				local area = workspace:GetPartBoundsInBox(
					cf * CFrame.new(0, 5.8, 0),
					V(3, 9.1, 1.65),
					overlaps
				)
				local inRoad = support.Name:match("^Asphalt") or support.Name == "BridgeDeck"
				local cost = if not rail and inRoad then 30 else 0
				for _, hit in area do
					if hit.Transparency < 0.9 and hit.Name ~= "Подход" then
						cost += 1
					end
				end
				if not clear(p, gap) then
					cost += 8
				end
				if cost < score then
					best, score = cf, cost
				end
				if cost == 0 then
					break
				end
			end
			if score == 0 then
				break
			end
		end
		local cf = assert(best, "Нет места для оборудования")
		local key = cell(cf.X, cf.Z)
		local list = taken[key] or {}
		table.insert(list, cf.Position)
		taken[key] = list
		return cf, score
	end
end
function RoadOrder.install(city: Instance, palette: Instance, data: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Установка только в Edit")
	local roads = assert(city:FindFirstChild("Roads"), "City.Roads")
	local originals = assert(palette:FindFirstChild("Signs"), "Palette.Signs")
	local owner = roads:FindFirstChild("OrderEquipment")
	if owner and owner:GetAttribute("RoadOrderVersion") == data.version then
		return owner:GetAttribute("InstallSummary")
	end
	for _, r in data.signs do
		assert(originals:FindFirstChild(r.source), "Не найден знак " .. r.source)
	end
	local stage = folder("RoadOrderStage", nil)
	local groups: { [string]: Folder } = {}
	for _, name in
		{ "Junctions", "Heads", "StopLines", "SpeedCameras", "Cameras", "Signs", "Paint" }
	do
		groups[name] = folder(name, stage)
	end
	local ray, overlaps = filters(city, roads)
	local place = newPlacement(ray, overlaps)
	local function surface(xz: any): Vector3
		local at = ground(ray, xz[1], xz[2])
		return at
	end
	for _, row in data.junctions do
		local j = folder(row.id, groups.Junctions)
		j:SetAttribute("At", V(row.at[1], 0, row.at[2]))
		j:SetAttribute("Offset", row.offset)
		j:SetAttribute("HasTramA", row.tramA)
		j:SetAttribute("HasTramB", row.tramB)
		for _, g in { "VehicleA", "VehicleB", "TramA", "TramB", "Pedestrian" } do
			j:SetAttribute(g, "Red")
		end
	end
	for _, r in data.lines do
		trigger(groups.StopLines, r, surface(r.at))
	end
	for _, r in data.speeds do
		trigger(groups.SpeedCameras, r, surface(r.at))
	end
	local mounts: { [string]: CFrame } = {}
	local blocked = {}
	for i, row in data.heads do
		local cf, score = place(row, 2.8, row.kind == "Tram")
		if score > 0 then
			table.insert(blocked, { row.id, row.at, score })
		end
		makeHead(groups.Heads, row, cf, i)
		if row.equipment then
			mounts[row.equipment] = cf
		end
	end
	for _, r in data.cameras do
		local m = mounts[r.id]
		if m then
			makeCamera(groups.Cameras, r, m, true)
		else
			local cf, s = place(r, 3, false)
			if s > 0 then
				table.insert(blocked, { r.id, r.at, s })
			end
			makeCamera(groups.Cameras, r, cf, false)
		end
	end
	for i, r in data.signs do
		local cf, score = place(r, 3.60, false)
		if score > 0 then
			table.insert(blocked, { r.kind, r.at, score })
		end
		makeSign(groups.Signs, originals, r, cf, i)
	end
	for _, r in data.paint do
		local a = ground(ray, r[1], r[2])
		local b = ground(ray, r[3], r[4])
		local delta = b - a
		local cf = CFrame.lookAt((a + b) / 2 + V(0, 0.034, 0), (a + b) / 2 + V(0, 0.034, 0) + delta)
		local p = part(
			groups.Paint,
			r[6],
			V(r[5], 0.023, delta.Magnitude),
			cf,
			if r[6] == "BusBay" then yellow else white
		)
		p.Material = Enum.Material.SmoothPlastic
	end
	-- Keep adjacent authorities (PolicePosts, DetentionSite and any owner additions) in their original parent.
	local archive = Storage:FindFirstChild("_archive") or folder("_archive", Storage)
	if not owner then
		owner = folder("OrderEquipment", roads)
	end
	local backup = folder("BeforeRoadOrder_" .. DateTime.now().UnixTimestampMillis, archive)
	local oldPaint = roads.CityV3:FindFirstChild("RoadPaint")
	if oldPaint then
		oldPaint.Parent = backup
	end
	for name, new in groups do
		local old = owner:FindFirstChild(name)
		if old then
			old.Parent = backup
		end
		new.Parent = owner
	end
	owner:SetAttribute("RoadOrderVersion", data.version)
	local summary = game:GetService("HttpService"):JSONEncode({
		junctions = #data.junctions,
		signs = #data.signs,
		heads = #data.heads,
		paint = #data.paint,
		cameras = #data.cameras,
		clearanceCandidates = blocked,
	})
	owner:SetAttribute("InstallSummary", summary)
	return summary
end
-- The corrected northern balloon no longer crosses the bridge ramp. Only these
-- rail phases and the eastern entrance to the shared waterfront change in this revision.
function RoadOrder.syncWaterfront(city: Instance, data: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local equipment = city.Roads.OrderEquipment
	if equipment:GetAttribute("RoadOrderVersion") == data.version then
		return { unchanged = true }
	end
	assert(
		(
			equipment:GetAttribute("RoadOrderVersion") == "7982326c8a21119"
			or equipment:GetAttribute("RoadOrderVersion") == "f574e950afe6f45"
		) and data.version == "e81b76043a8c5da",
		"Для другой редакции используйте полную установку RoadOrder"
	)
	local affected = { J_1026_m684 = true, J_1026_m1170 = true, J_1026_m1285 = true }
	local ray, obstacles = filters(city, city.Roads)
	local old = {}
	local reserved = {}
	for _, m in equipment.Heads:GetChildren() do
		if
			affected[m:GetAttribute("JunctionId")]
			and tostring(m:GetAttribute("SignalGroup")):match("^Tram")
		then
			table.insert(old, m)
		else
			local at = m:GetPivot().Position
			local base = ground(ray, at.X, at.Z)
			table.insert(reserved, base)
		end
	end
	for _, m in equipment.Signs:GetChildren() do
		table.insert(reserved, m:GetPivot().Position)
	end
	for _, p in equipment.StopLines:GetChildren() do
		if affected[p:GetAttribute("JunctionId")] and p:GetAttribute("Mode") == "Tram" then
			table.insert(old, p)
		end
	end
	local place = newPlacement(ray, obstacles, reserved)
	local heads, lines, signs, cameras, paint =
		folder("Heads", nil),
		folder("StopLines", nil),
		folder("Signs", nil),
		folder("Cameras", nil),
		folder("Paint", nil)
	local gate = data.waterfront.gate
	local mount: CFrame? = nil
	for i, row in data.heads do
		if affected[row.id] and (row.kind == "Tram" or row.equipment == gate) then
			local cf = place(row, 2.8, row.kind == "Tram")
			makeHead(heads, row, cf, i)
			if row.equipment == gate then
				mount = cf
			end
		end
	end
	for _, row in data.lines do
		if affected[row.junction] and (row.mode == "Tram" or row.id == gate) then
			local at = ground(ray, row.at[1], row.at[2])
			trigger(lines, row, at)
		end
	end
	for i, row in data.signs do
		if row.equipment == gate then
			local cf = place(row, 3.6, false)
			makeSign(signs, workspace.Palette.Signs, row, cf, i)
		end
	end
	for _, row in data.cameras do
		if row.id == gate then
			makeCamera(
				cameras,
				row,
				assert(mount, "Нет опоры входного сигнала"),
				true
			)
		end
	end
	local stroke = data.waterfront.paint
	local a = ground(ray, stroke[1], stroke[2]) + V(0, 0.034, 0)
	local b = ground(ray, stroke[3], stroke[4]) + V(0, 0.034, 0)
	local mid = (a + b) / 2
	local delta = b - a
	part(
		paint,
		"StopLine",
		V(stroke[5], 0.023, delta.Magnitude),
		CFrame.lookAt(mid, mid + delta),
		white
	)
	local archived =
		folder("BeforeWaterfrontSignals_" .. DateTime.now().UnixTimestampMillis, Storage._archive)
	for _, v in old do
		v.Parent = archived
	end
	local count = #lines:GetChildren()
	for _, g in { heads, lines, signs, cameras, paint } do
		for _, v in g:GetChildren() do
			v.Parent = equipment[g.Name]
		end
	end
	for _, row in data.junctions do
		if affected[row.id] then
			local j = equipment.Junctions[row.id]
			j:SetAttribute("HasTramA", row.tramA)
			j:SetAttribute("HasTramB", row.tramB)
		end
	end
	equipment:SetAttribute("RoadOrderVersion", data.version)
	local stats = game:GetService("HttpService")
		:JSONDecode(equipment:GetAttribute("InstallSummary"))
	stats.heads = #equipment.Heads:GetChildren()
	stats.cameras = #equipment.Cameras:GetChildren()
	stats.signs = #equipment.Signs:GetChildren()
	stats.paint = #equipment.Paint:GetChildren()
	equipment:SetAttribute("InstallSummary", game:GetService("HttpService"):JSONEncode(stats))
	return {
		waterfrontPlanes = count,
		heads = stats.heads,
		signs = stats.signs,
		cameras = stats.cameras,
		paint = stats.paint,
	}
end
return RoadOrder
