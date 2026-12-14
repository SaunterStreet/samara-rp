--!strict
-- Edit-only. Build with bake_streets.py, then pass decoded streets.json.
local Streets = {}
local up = Vector3.yAxis
local rgb = Color3.fromRGB
local asphalt = rgb(62, 63, 66)
local pavement = rgb(176, 172, 164)
local steel = rgb(81, 88, 88)
local white = rgb(222, 218, 198)

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end

local function style(
	p: BasePart,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	solid: boolean
)
	p.Name, p.Anchored = name, true
	p.Size, p.CFrame, p.Color, p.Material = size, cf, color, mat
	p.CanCollide, p.CanQuery, p.CanTouch = solid, solid, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p:SetAttribute("MapRoad", false)
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	solid: boolean
): Part
	local p = Instance.new("Part")
	style(p, name, size, cf, color, mat, solid)
	p.Parent = parent
	return p
end

local function span(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	mat: Enum.Material,
	solid: boolean
): Part
	local cf = CFrame.lookAt((a + b) * 0.5, b)
	return block(parent, name, Vector3.new(w, h, (b - a).Magnitude), cf, color, mat, solid)
end

local function vec(p: { number }, y: number): Vector3
	return Vector3.new(p[1], y, p[2])
end

local function surface(
	parent: Instance,
	name: string,
	points: { { number } },
	top: number,
	thickness: number,
	color: Color3,
	mat: Enum.Material
)
	local y = top - thickness * 0.5
	local a, b, c = vec(points[1], y), vec(points[2], y), vec(points[3], y)
	if #points == 4 then
		local d = vec(points[4], y)
		local cf = CFrame.lookAt((a + c) * 0.5, (a + c) * 0.5 + b - a)
		block(
			parent,
			name,
			Vector3.new((d - a).Magnitude, thickness, (b - a).Magnitude),
			cf,
			color,
			mat,
			true
		)
		return
	end
	-- Split at the altitude on the longest edge. Wedge local X is thickness,
	-- local Y points to the apex and -Z points along the right-angle base.
	if (c - a).Magnitude > (a - b).Magnitude then
		b, c = c, b
	end
	if (c - b).Magnitude > (a - b).Magnitude then
		a, c = c, a
	end
	local axis = (b - a).Unit
	local foot = a + axis * (c - a):Dot(axis)
	local altitude = c - foot
	if altitude.Magnitude < 0.012 then
		return
	end
	for _, v in { a, b } do
		local leg = v - foot
		if leg.Magnitude < 0.012 then
			continue
		end
		local ly, lz = altitude.Unit, -leg.Unit
		local cf = CFrame.fromMatrix(foot + (altitude + leg) * 0.5, ly:Cross(lz), ly, lz)
		local p = Instance.new("WedgePart")
		style(
			p,
			name,
			Vector3.new(thickness, altitude.Magnitude, leg.Magnitude),
			cf,
			color,
			mat,
			true
		)
		p.Parent = parent
	end
end

local function stripes(parent: Instance, rows: { any }, name: string)
	for _, r in rows do
		local a, b = Vector3.new(r[1], 0.832, r[2]), Vector3.new(r[3], 0.832, r[4])
		local p = span(parent, name, a, b, r[5], 0.05, white, Enum.Material.SmoothPlastic, false)
		p.CastShadow = false
	end
end

local function mapGuides(parent: Instance, rows: { any })
	for _, v in rows do
		local a, b = Vector3.new(v[1], -0.5, v[2]), Vector3.new(v[3], -0.5, v[4])
		local n = math.ceil((b - a).Magnitude / 800)
		for i = 1, n do
			local p = span(
				parent,
				"MapCenterline",
				a:Lerp(b, (i - 1) / n),
				a:Lerp(b, i / n),
				v[5],
				0.05,
				asphalt,
				Enum.Material.Asphalt,
				false
			)
			p.Transparency, p.CastShadow = 1, false
			p:SetAttribute("MapRoad", true)
			p:SetAttribute("RoadAxis", "Z")
			if v[6] then
				p:SetAttribute("Pedestrian", true)
			end
		end
	end
end

-- The owner baked Stage1 streets as separate asphalt rectangles trimmed at
-- the sides of each crossing. Their physical top surfaces meet, while their
-- extracted centre lines stop short. Add only authored, invisible map guides.
function Streets.stage1Links(city: Instance, data: any): number
	local roads = city:FindFirstChild("Roads")
	assert(
		roads and roads:FindFirstChild("Baked_Stage1") and roads:FindFirstChild("Parking_Dudo"),
		"Original Stage1 and Dudo parking required"
	)
	local root = roads:FindFirstChild("CityV3")
	assert(root and root:GetAttribute("CityV3Generated"), "Install CityV3 roads first")
	local existing = root:FindFirstChild("Stage1MapJunctions")
	if existing then
		return #existing:GetChildren()
	end
	local rows = data.stage1
	assert(type(rows) == "table" and #rows > 0, "Rebake streets.json: Stage1 guides are missing")
	local container = Instance.new("Folder")
	container.Name = "Stage1MapJunctions"
	mapGuides(container, rows)
	container.Parent = root
	return #container:GetChildren()
end

local function straightBridge(parent: Instance)
	local x = 1026
	local levels = {
		{ -1220, 0.8 },
		{ -1260, 1.2 },
		{ -1340, 6 },
		{ -1500, 21 },
		{ -1580, 24 },
		{ -2090, 24 },
		{ -2160, 21 },
		{ -2340, 5 },
		{ -2430, 1.2 },
		{ -2470, 0.8 },
	}
	for i = 2, #levels do
		local za, ya = levels[i - 1][1], levels[i - 1][2]
		local zb, yb = levels[i][1], levels[i][2]
		local function bar(
			name: string,
			dx: number,
			dy: number,
			w: number,
			h: number,
			col: Color3,
			mat: Enum.Material,
			solid: boolean
		)
			-- Keep ends in the vertical joining plane. A sloped part's horizontal
			-- projection at its upper surface otherwise steps past the next deck.
			local a, b = Vector3.new(x + dx, ya + dy, za), Vector3.new(x + dx, yb + dy, zb)
			local along = (b - a).Unit
			local norm = Vector3.new(1, 0, 0):Cross(along).Unit
			local offset = norm * h * 0.5
			local p = span(parent, name, a - offset, b - offset, w, h, col, mat, solid)
			return p
		end
		bar("BridgeDeck", 0, 0, 62, 1.45, asphalt, Enum.Material.Asphalt, true)
		for _, s in { -1, 1 } do
			bar("Footpath", s * 33.75, 0.5, 5.5, 1.4, pavement, Enum.Material.Concrete, true)
			bar("Parapet", s * 36, 3.3, 0.7, 2.9, rgb(147, 150, 146), Enum.Material.Concrete, true)
			bar("Handrail", s * 36, 4.1, 0.34, 0.36, steel, Enum.Material.Metal, false)
			bar("EdgeLine", s * 28, 0.047, 0.42, 0.05, white, Enum.Material.SmoothPlastic, false).CastShadow =
				false
			bar("Divider", s * 0.54, 0.047, 0.36, 0.05, white, Enum.Material.SmoothPlastic, false).CastShadow =
				false
			for z = za - 10, zb + 9, -26 do
				local yy = ya + (yb - ya) * (z - za) / (zb - za) + 0.033
				block(
					parent,
					"LaneDash",
					Vector3.new(0.36, 0.05, 8),
					CFrame.new(x + 14 * s, yy, z)
						* CFrame.Angles(-math.atan2(yb - ya, zb - za) + math.pi, 0, 0),
					white,
					Enum.Material.SmoothPlastic,
					false
				).CastShadow =
					false
			end
		end
	end
	for z = -1460, -2220, -95 do
		local deck = 24
		for i = 2, #levels do
			local a, b = levels[i - 1], levels[i]
			if z <= a[1] and z >= b[1] then
				deck = a[2] + (b[2] - a[2]) * (z - a[1]) / (b[1] - a[1])
				break
			end
		end
		for _, dx in { -19, 19 } do
			local head, bottom = deck - 6.5, -55
			block(
				parent,
				"RiverPier",
				Vector3.new(6.8, head - bottom, 13),
				CFrame.new(x + dx, (head + bottom) / 2, z),
				rgb(136, 140, 134),
				Enum.Material.Concrete,
				true
			)
			-- Upper bearing seats tie the hammerhead to the deck.
			block(
				parent,
				"Bearing",
				Vector3.new(7, 7, 9),
				CFrame.new(x + dx, deck - 5, z),
				steel,
				Enum.Material.Metal,
				true
			)
		end
		block(
			parent,
			"PierCap",
			Vector3.new(57, 3, 12),
			CFrame.new(x, deck - 5, z),
			rgb(147, 150, 145),
			Enum.Material.Concrete,
			true
		)
	end
end

local function track(parent: Instance, palette: Instance, data: any)
	local info = data.tram
	local z = info.z
	local kit = palette:FindFirstChild("Roads") :: Instance
	local station = kit:FindFirstChild("T6_Stop") :: Model
	assert(station and station:IsA("Model"), "Palette.Roads.T6_Stop missing")
	local railColor = rgb(111, 113, 111)
	local sleeperColor = rgb(87, 78, 69)
	local cuts = { info.west, info.east }
	for _, gap in data.railCross do
		table.insert(cuts, math.clamp(gap[1], info.west, info.east))
		table.insert(cuts, math.clamp(gap[2], info.west, info.east))
	end
	for x = info.west + 200, info.east - 1, 200 do
		table.insert(cuts, x)
	end
	table.sort(cuts)
	local function crossing(x: number): boolean
		for _, gap in data.railCross do
			if x >= gap[1] and x <= gap[2] then
				return true
			end
		end
		return false
	end
	for i = 2, #cuts do
		local a, b = cuts[i - 1], cuts[i]
		if b - a < 0.04 then
			continue
		end
		local x = (a + b) * 0.5
		local atGrade = crossing(x)
		for _, lane in { -7, 7 } do
			if not atGrade then
				block(
					parent,
					"Ballast",
					Vector3.new(b - a, 0.26, 10),
					CFrame.new(x, 0.79, z + lane),
					rgb(111, 109, 102),
					Enum.Material.Pebble,
					false
				)
			end
			for _, g in { -2.7, 2.7 } do
				block(
					parent,
					"Rail",
					Vector3.new(b - a, if atGrade then 0.1 else 0.5, 0.4),
					CFrame.new(x, if atGrade then 0.84 else 1.3, z + lane + g),
					railColor,
					Enum.Material.Metal,
					false
				)
			end
			block(
				parent,
				"T6Wire",
				Vector3.new(b - a, 0.15, 0.15),
				CFrame.new(x, 18.6, z + lane),
				steel,
				Enum.Material.Metal,
				false
			)
		end
	end
	for x = info.west + 3, info.east - 1, 6 do
		if not crossing(x) then
			for _, s in { -7, 7 } do
				block(
					parent,
					"Sleeper",
					Vector3.new(0.95, 0.26, 8),
					CFrame.new(x, 1.01, z + s),
					sleeperColor,
					Enum.Material.Wood,
					false
				)
			end
		end
	end
	for x = info.west + 26, info.east - 1, 76 do
		if not crossing(x) then
			block(
				parent,
				"T6Pole",
				Vector3.new(0.8, 20, 0.8),
				CFrame.new(x, 10.7, z),
				steel,
				Enum.Material.Metal,
				true
			)
			block(
				parent,
				"T6Arm",
				Vector3.new(0.45, 0.4, 18),
				CFrame.new(x, 19, z),
				steel,
				Enum.Material.Metal,
				false
			)
		end
	end
	for index, stop in info.stops do
		local f = folder(parent, "T6_Stop_" .. index)
		f:SetAttribute("Label", stop[2])
		local basis = CFrame.new(stop[1], 0, z) * CFrame.Angles(0, math.pi / 2, 0)
		for _, p in station:GetDescendants() do
			if
				p:IsA("BasePart")
				and (
					string.sub(p.Name, 1, 7) == "Shelter"
					or string.sub(p.Name, 1, 8) == "Platform"
				)
			then
				local copy = p:Clone()
				copy.CFrame = basis * station:GetPivot():ToObjectSpace(p.CFrame)
				copy.Anchored = true
				copy:SetAttribute("MapRoad", false)
				copy.Parent = f
			end
		end
	end
end

local function contacts(parent: Instance, wire: { any })
	for i = 1, #wire - 1 do
		local a, b = wire[i], wire[i + 1]
		local pa, pb = Vector3.new(a[1], 18.5, a[2]), Vector3.new(b[1], 18.5, b[2])
		if (pa - pb).Magnitude < 0.1 then
			continue
		end
		local na = (Vector3.new(a[3], 18.5, a[4]) - pa).Unit
		local nb = (Vector3.new(b[3], 18.5, b[4]) - pb).Unit
		for _, s in { -1.1, 1.1 } do
			span(
				parent,
				"TrolleyWire",
				pa + na * s,
				pb + nb * s,
				0.13,
				0.13,
				steel,
				Enum.Material.Metal,
				false
			)
		end
		-- Endpoints matching an intersection lie inside the turning envelope.
		-- An overhead diagonal span is supported by the neighboring sidewalk poles.
		local prev = wire[if i == 1 then #wire - 1 else i - 1]
		local v = Vector3.new(prev[1], 18.5, prev[2])
		if a[5] == false or (pa - pb).Magnitude < 32 or (pa - v).Magnitude < 32 then
			continue
		end
		local pp = Vector3.new(a[3], 0, a[4])
		block(
			parent,
			"TrolleyPole",
			Vector3.new(0.65, 20, 0.65),
			CFrame.new(pp + up * 10.7),
			steel,
			Enum.Material.Metal,
			true
		)
		span(
			parent,
			"TrolleyArm",
			pp + up * 19.8,
			pa - na * 2.1 + up * 0.4,
			0.18,
			0.18,
			steel,
			Enum.Material.Metal,
			false
		)
	end
end

-- Replace just the overhead lines and poles on an already-baked map.
function Streets.refreshContacts(city: Instance, wire: { any })
	assert(not game:GetService("RunService"):IsRunning(), "Install contact network in Edit")
	local roads = city:FindFirstChild("Roads")
	local root = assert(roads and roads:FindFirstChild("CityV3"), "CityV3 road network required")
	local stage = Instance.new("Folder")
	stage.Name = "TrolleyContactNetwork"
	contacts(stage, wire)
	local old = root:FindFirstChild(stage.Name)
	if old then
		local storage = game:GetService("ServerStorage")
		local archive = storage:FindFirstChild("_archive") or folder(storage, "_archive")
		old.Name = "TrolleyContactNetwork_" .. tostring(os.time())
		old.Parent = archive
	end
	stage.Parent = root
	return #stage:GetChildren()
end

local function busStops(parent: Instance, palette: Instance, rows: { any })
	local options = { "Night_bus_shelter", "In_Old_Soviet_Bus_Stop", "In_Soviet_Bus_Stop" }
	local street = palette:FindFirstChild("Street")
	assert(street, "Palette.Street missing")
	for i, row in rows do
		local source = street:FindFirstChild(options[(i - 1) % #options + 1])
		assert(source and source:IsA("Model"), "Bus shelter missing from palette")
		local clone = source:Clone()
		local cf, size = clone:GetBoundingBox()
		local localBox = clone:GetPivot():ToObjectSpace(cf)
		local base = Vector3.new(row[1], 1.4 + size.Y / 2, row[2])
		local outward = Vector3.new(row[3], 0, row[4])
		clone:PivotTo(CFrame.lookAt(base, base + outward) * localBox:Inverse())
		clone.Name = "BusShelter_" .. i
		for _, p in clone:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p:SetAttribute("MapRoad", false)
			end
		end
		clone.Parent = parent
	end
end

local function training(parent: Instance)
	for _, z in { 972, 984 } do
		block(
			parent,
			"ParkingLine",
			Vector3.new(23, 0.05, 0.4),
			CFrame.new(-713, 0.832, z),
			white,
			Enum.Material.SmoothPlastic,
			false
		)
	end
	for _, xz in
		{
			{ -772, 906 },
			{ -744, 906 },
			{ -705, 906 },
			{ -660, 906 },
			{ -745, 955 },
			{ -739, 986 },
			{
				-690,
				986,
			},
			{
				-626,
				965,
			},
		}
	do
		local p = Vector3.new(xz[1], 0, xz[2])
		block(
			parent,
			"BollardBase",
			Vector3.new(1.25, 0.2, 1.25),
			CFrame.new(p + up * 0.9),
			steel,
			Enum.Material.Rubber,
			false
		)
		block(
			parent,
			"TrainingBollard",
			Vector3.new(0.62, 1.75, 0.62),
			CFrame.new(p + up * 1.85),
			rgb(192, 94, 44),
			Enum.Material.SmoothPlastic,
			false
		)
		block(
			parent,
			"Reflector",
			Vector3.new(0.65, 0.28, 0.65),
			CFrame.new(p + up * 2.23),
			white,
			Enum.Material.SmoothPlastic,
			false
		)
	end
end

-- Replay the two surveyed streetlight moves on an existing place. The original
-- coordinates protect owner-adjusted fixtures and make re-running this harmless.
function Streets.clearBayLights(city: Instance, revisions: any)
	local markers = city:FindFirstChild("Markers")
	local lights = markers and markers:FindFirstChild("Streetlight")
	for _, change in revisions or {} do
		local district = city:FindFirstChild(change.district)
		local layer = district and district:FindFirstChild("CityV3")
		local model = layer and layer:FindFirstChild(change.model)
		local source = Vector2.new(change.from[1], change.from[2])
		local delta = Vector3.new(change.to[1] - source.X, 0, change.to[2] - source.Y)
		if model and model:IsA("Model") then
			local bounds = model:GetBoundingBox()
			if (Vector2.new(bounds.X, bounds.Z) - source).Magnitude < 0.15 then
				model:PivotTo(model:GetPivot() + delta)
			end
		end
		for _, light in if lights then lights:GetChildren() else {} do
			if
				light:IsA("BasePart")
				and light:GetAttribute("Id") == change.id
				and (Vector2.new(light.Position.X, light.Position.Z) - source).Magnitude < 0.15
			then
				light.CFrame += delta
			end
		end
	end
end

function Streets.install(city: Instance, palette: Instance, data: any): Folder
	assert(not game:GetService("RunService"):IsRunning(), "Install roads in Edit")
	local roads = city:FindFirstChild("Roads")
	assert(roads, "City.Roads missing")
	local root = Instance.new("Folder")
	root.Name = "CityV3"
	local configs = {
		Asphalt = { 0.8, 1, asphalt, Enum.Material.Asphalt },
		Sidewalk = { 1.4, 1.6, pavement, Enum.Material.Pavement },
		Median = { 0.8, 1, rgb(107, 117, 91), Enum.Material.Ground },
	}
	for name, rows in data.layers do
		local f = folder(root, name)
		local cfg: any = configs[name]
		for _, points in rows do
			surface(f, name, points, cfg[1], cfg[2], cfg[3], cfg[4])
		end
	end
	local marks = folder(root, "RoadPaint")
	stripes(marks, data.marks, "Line")
	stripes(marks, data.zebras, "Crosswalk")
	track(folder(root, "TramAvenue"), palette, data)
	contacts(folder(root, "TrolleyContactNetwork"), data.trolley)
	busStops(folder(root, "Shelters"), palette, data.shelters)
	training(folder(root, "TrainingYard"))
	straightBridge(folder(root, "VolgaBridge"))
	mapGuides(folder(root, "MapGuides"), data.maps)
	local old = roads:FindFirstChild(root.Name)
	if old then
		assert(
			old:GetAttribute("CityV3Generated") == true,
			"City.Roads.CityV3 is owned by another builder"
		)
		local storage = game:GetService("ServerStorage")
		local archive = storage:FindFirstChild("_archive") or folder(storage, "_archive")
		old.Name = "CityV3Roads_" .. tostring(os.time())
		old.Parent = archive
	end
	root:SetAttribute("CityV3Generated", true)
	root.Parent = roads
	Streets.stage1Links(city, data)
	Streets.clearBayLights(city, data.bayLamps)
	return root
end

local function shoreAt(points: { { number } }, x: number): number
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if x <= b[1] then
			return a[2] + (b[2] - a[2]) * math.clamp((x - a[1]) / (b[1] - a[1]), 0, 1)
		end
	end
	return points[#points][2]
end

function Streets.terrain(terrain: Terrain, shore: any)
	assert(not game:GetService("RunService"):IsRunning(), "Shape river in Edit")
	-- The existing city has flat grass at ground level. Touch only the river
	-- corridor, leaving plazas, foundations and player-made terrain elsewhere.
	-- Clip each write to one compact 4-stud voxel chunk (no global Terrain.Clear).
	local x0, x1 = shore.near[1][1], shore.near[#shore.near][1]
	local minY, maxY = -60, 4
	for x = x0, x1 - 1, 128 do
		local xmax = math.min(x1, x + 128)
		local far = math.min(shoreAt(shore.far, x), shoreAt(shore.far, xmax))
		local near = math.max(shoreAt(shore.near, x), shoreAt(shore.near, xmax))
		for z = math.floor((far - 80) / 128) * 128, math.ceil((near + 80) / 128) * 128 - 1, 128 do
			local region = Region3.new(Vector3.new(x, minY, z), Vector3.new(xmax, maxY, z + 128))
				:ExpandToGrid(4)
			local channels = terrain:ReadVoxelChannels(region, 4, {
				"SolidMaterial",
				"SolidOccupancy",
				"LiquidOccupancy",
			})
			local mats = channels.SolidMaterial
			local solid = channels.SolidOccupancy
			local liquid = channels.LiquidOccupancy
			local first = region.CFrame.Position - region.Size / 2
			for ix = 1, #mats do
				local columns = mats[ix]
				local wx = first.X + (ix - 0.5) * 4
				local north, south = shoreAt(shore.far, wx), shoreAt(shore.near, wx)
				for iz = 1, #columns[1] do
					local wz = first.Z + (iz - 0.5) * 4
					local beach = wx > 1260 and wx < 2240
					local bank = math.max(wz - south, north - wz)
					local edge = if beach then 62 else 34
					if bank > edge then
						continue
					end
					-- Water level -9. Beaches descend gently; the rest of the quay
					-- drops more quickly to provide usable depth under the bridge.
					local slope = if beach then 0.14 else 0.28
					local bed = math.max(
						-49 + 2 * math.sin(wx * 0.009),
						math.min(-0.25, (bank - edge) * slope)
					)
					for iy = 1, #columns do
						local y = first.Y + (iy - 1) * 4
						local rock = math.clamp((bed - y) / 4, 0, 1)
						local water = math.clamp((-9 - y) / 4, 0, 1)
						if rock > 0 then
							mats[ix][iy][iz] = if y + 8 < bed
								then Enum.Material.Rock
								else (if beach or bank < 12
									then Enum.Material.Sand
									else Enum.Material.Grass)
						else
							mats[ix][iy][iz] = Enum.Material.Air
						end
						solid[ix][iy][iz] = rock
						-- Liquid is the water surface level in the cell. Explicitly
						-- clear its solid channel even at the partly filled top cell.
						liquid[ix][iy][iz] = if water > rock then water else 0
					end
				end
			end
			terrain:WriteVoxelChannels(region, 4, {
				SolidMaterial = mats,
				SolidOccupancy = solid,
				LiquidOccupancy = liquid,
			})
		end
	end
end

-- Grade the southern housing band which overlapped an older isolated lake.
-- Clamp the original ground column between the new minimum and maximum:
-- repeating the tool gives the same shore, independently of previous passes.
function Streets.southGround(terrain: Terrain)
	assert(not game:GetService("RunService"):IsRunning(), "Grade housing lots in Edit")
	local minY, maxY = -60, 16
	for x = -2464, 2655, 128 do
		for z = 1320, 1943, 128 do
			local region = Region3.new(Vector3.new(x, minY, z), Vector3.new(x + 128, maxY, z + 128))
			local mats, occ = terrain:ReadVoxels(region, 4)
			for ix = 1, #mats do
				local wx = x + (ix - 0.5) * 4
				local endZ = 1688 + 28 * (1 + math.sin(wx * 0.005)) + 9 * (1 + math.sin(wx * 0.015))
				for iz = 1, #mats[ix][1] do
					local wz = z + (iz - 0.5) * 4
					local weight = math.clamp(
						math.min(
							(wx + 2460) / 110,
							(2660 - wx) / 110,
							(wz - 1336) / 54,
							(endZ + 116 - wz) / 116
						),
						0,
						1
					)
					if weight <= 0 then
						continue
					end
					local oldGround, oldWater = minY, minY
					local originalTop = Enum.Material.Grass
					for iy = 1, #mats[ix] do
						local mat = mats[ix][iy][iz]
						local density = occ[ix][iy][iz]
						if density > 0 and mat ~= Enum.Material.Air then
							local top = minY + 4 * (iy - 1 + density)
							if mat == Enum.Material.Water then
								oldWater = top
							else
								oldGround, originalTop = top, mat
							end
						end
					end
					local height = math.clamp(oldGround, -56 * (1 - weight), 12 * (1 - weight))
					-- Preserve the known water level wherever it stays above the
					-- sloping bed. The entire occupied inner band is dry grass.
					local water = if weight > 0.999 then minY else oldWater
					if weight < 0.999 and math.abs(height - oldGround) < 0.001 then
						continue
					end
					for iy = 1, #mats[ix] do
						local bottom = minY + (iy - 1) * 4
						if bottom < height then
							local land = math.clamp((height - bottom) / 4, 0, 1)
							mats[ix][iy][iz] = if height - bottom > 9
								then Enum.Material.Ground
								elseif weight > 0.70 then Enum.Material.Grass
								elseif oldWater > oldGround + 1 then Enum.Material.Sand
								else originalTop
							occ[ix][iy][iz] = land
						elseif bottom < water then
							mats[ix][iy][iz] = Enum.Material.Water
							occ[ix][iy][iz] = math.clamp((water - bottom) / 4, 0, 1)
						else
							mats[ix][iy][iz] = Enum.Material.Air
							occ[ix][iy][iz] = 0
						end
					end
				end
			end
			terrain:WriteVoxels(region, 4, mats, occ)
		end
	end
end

return Streets
