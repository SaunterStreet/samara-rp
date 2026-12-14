--!strict
-- Edit-only installation for the two public infill districts and their street life.
local Storage = game:GetService("ServerStorage")
local Plan = require(script.Parent.NeighborhoodPlan)
local Residents = require(script.Parent.NeighborhoodResidents)
local M = {}
local revision = 1
local green = Color3.fromRGB(81, 117, 82)
local gravel = Color3.fromRGB(113, 111, 98)
local steel = Color3.fromRGB(91, 99, 99)
local wood = Color3.fromRGB(112, 87, 64)
local paint = Color3.fromRGB(220, 220, 201)
local function folder(p: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, p
	return f
end
local function solid(
	p: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	collide: boolean?
): Part
	local v = Instance.new("Part")
	v.Name, v.Size, v.CFrame, v.Color, v.Material = name, size, cf, color, material
	v.Anchored, v.CanTouch, v.CanCollide, v.CanQuery = true, false, collide == true, collide == true
	v.TopSurface, v.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	v.Parent = p
	return v
end
local function strip(
	p: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	height: number,
	color: Color3,
	material: Enum.Material
)
	local v = (b - a)
	if v.Magnitude < 0.08 then
		return
	end
	solid(
		p,
		name,
		CFrame.lookAt((a + b) / 2, b),
		Vector3.new(width, height, v.Magnitude),
		color,
		material
	)
end
local function relative(cf: CFrame, x: number, y: number, z: number): Vector3
	return cf:PointToWorldSpace(Vector3.new(x, y, z))
end
local function template(palette: Instance, name: string): Model?
	for _, s in { "Buildings", "Street", "Nature", "Vehicles" } do
		local group = palette:FindFirstChild(s)
		local m = group and group:FindFirstChild(name)
		if m and m:IsA("Model") then
			return m
		end
	end
	local v = palette:FindFirstChild(name, true)
	return if v and v:IsA("Model") then v else nil
end
local function prefab(
	palette: Instance,
	parent: Instance,
	src: string,
	name: string,
	pose: CFrame,
	scale: number
): Model
	local input = assert(template(palette, src), "Palette model missing: " .. src)
	local m = input:Clone()
	m.Name, m.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	if scale ~= 1 then
		m:ScaleTo(m:GetScale() * scale)
	end
	local b, size = m:GetBoundingBox()
	m:PivotTo(pose * CFrame.new(0, size.Y * 0.5, 0) * b:ToObjectSpace(m:GetPivot()))
	for _, v in m:GetDescendants() do
		if v:IsA("BasePart") then
			v.Anchored = true
			v.CanTouch = false
			if v:IsA("MeshPart") then
				v.RenderFidelity = Enum.RenderFidelity.Automatic
				local skin = v:FindFirstChildOfClass("SurfaceAppearance")
				if skin and skin.ColorMap ~= "" and v.TextureID ~= "" then
					v.TextureID = ""
				end
			end
		elseif v:IsA("Script") or v:IsA("LocalScript") then
			v:Destroy()
		end
	end
	m:SetAttribute("PaletteSource", src)
	m.Parent = parent
	return m
end
local function floor(city: Instance, at: Vector3): RaycastResult?
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { city, workspace.Terrain }
	ray.RespectCanCollide = true
	return workspace:Raycast(at + Vector3.yAxis * 6, -Vector3.yAxis * 16, ray)
end
local function openSpace(city: Instance, at: Vector3, height: number, width: number): boolean
	local q = OverlapParams.new()
	q.FilterType = Enum.RaycastFilterType.Include
	q.FilterDescendantsInstances = { city }
	for _, v in
		workspace:GetPartBoundsInBox(
			CFrame.new(at + Vector3.yAxis * (0.25 + height / 2)),
			Vector3.new(width, height, width),
			q
		)
	do
		if v.Transparency < 0.94 or v.CanCollide then
			return false
		end
	end
	return true
end
local function terrain(x: number, z: number): number
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { workspace.Terrain }
	local s = workspace:Raycast(Vector3.new(x, 30, z), -Vector3.yAxis * 57, ray)
	assert(s and s.Material ~= Enum.Material.Water, "Missing dry ground")
	return s.Position.Y
end
local function surveyPlot(city: Instance, row: any)
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, { city, workspace.Terrain }, true
	local pose = CFrame.new(row.x, 0, row.z) * CFrame.Angles(0, math.rad(row.yaw), 0)
	for x = -row.w / 2, row.w / 2, 7 do
		for z = -row.d / 2, row.d / 2, 7 do
			local floorHit =
				workspace:Raycast(pose * Vector3.new(x, 45, z), -Vector3.yAxis * 63, ray)
			assert(
				floorHit
					and floorHit.Instance == workspace.Terrain
					and floorHit.Material ~= Enum.Material.Water,
				"Occupied plot " .. row.kind .. " at " .. tostring(pose * Vector3.new(x, 0, z))
			)
		end
	end
end
local function paths(parent: Folder)
	local walk = folder(parent, "PublicPaths")
	for _, row in Plan.Paths do
		local coords = row.points
		for i = 2, #coords do
			local a, b = coords[i - 1], coords[i]
			local p = Vector3.new(a[1], terrain(a[1], a[2]) + 0.052, a[2])
			local q = Vector3.new(b[1], terrain(b[1], b[2]) + 0.052, b[2])
			strip(
				walk,
				row.id,
				p,
				q,
				if row.id == "Warehouse" then 7 else 3.8,
				0.09,
				gravel,
				Enum.Material.Pebble
			)
		end
	end
end
local function addRail(p: Folder, base: CFrame, palette: Instance)
	local ballast = solid(
		p,
		"Ballast",
		base * CFrame.new(0, 0.09, 0),
		Vector3.new(154, 0.22, 11),
		gravel,
		Enum.Material.Pebble
	)
	ballast.CastShadow = false
	for x = -74, 74, 4 do
		solid(
			p,
			"Sleeper",
			base * CFrame.new(x, 0.28, 0),
			Vector3.new(0.65, 0.23, 7.4),
			wood,
			Enum.Material.Wood
		)
	end
	for _, z in { -2.6, 2.6 } do
		solid(
			p,
			"Rail",
			base * CFrame.new(0, 0.56, z),
			Vector3.new(153, 0.4, 0.22),
			steel,
			Enum.Material.Metal
		)
	end
	for i, xx in { -44, -9, 28 } do
		local at = base * CFrame.new(xx, 0, 0)
		solid(
			p,
			"FreightDeck",
			at * CFrame.new(0, 2.6, 0),
			Vector3.new(32, 0.8, 8.5),
			Color3.fromRGB(78, 79, 69),
			Enum.Material.CorrodedMetal,
			true
		)
		for _, x in { -11.9, -8.1, 8.1, 11.9 } do
			for _, z in { -2.6, 2.6 } do
				local wheel = solid(
					p,
					"FlangedWheel",
					at * CFrame.new(x, 1.37, z) * CFrame.Angles(0, math.pi / 2, 0),
					Vector3.new(0.48, 1.7, 1.7),
					steel,
					Enum.Material.Metal
				)
				wheel.Shape = Enum.PartType.Cylinder
			end
		end
		if i ~= 2 then
			prefab(
				palette,
				p,
				"Night_shipping_container",
				"FreightContainer",
				at * CFrame.new(0, 3.02, 0),
				0.88
			)
		end
	end
	for _, xx in { -75, 75 } do
		for _, zz in { -2.5, 2.5 } do
			solid(
				p,
				"BufferPost",
				base * CFrame.new(xx, 1.25, zz),
				Vector3.new(0.6, 2.1, 0.6),
				steel,
				Enum.Material.Metal,
				true
			)
		end
		solid(
			p,
			"BufferBeam",
			base * CFrame.new(xx, 2.2, 0),
			Vector3.new(0.8, 0.62, 7.8),
			wood,
			Enum.Material.Wood,
			true
		)
	end
end
local function field(p: Folder, at: CFrame)
	local pitch = solid(
		p,
		"SchoolPitch",
		at * CFrame.new(0, 0.045, 0),
		Vector3.new(113, 0.14, 63),
		green,
		Enum.Material.Grass
	)
	pitch.CastShadow = false
	local function mark(x: number, z: number, xx: number, zz: number)
		strip(
			p,
			"Chalk",
			relative(at, x, 0.123, z),
			relative(at, xx, 0.123, zz),
			0.21,
			0.012,
			paint,
			Enum.Material.SmoothPlastic
		)
	end
	for _, z in { -28, 28 } do
		mark(-51, z, 51, z)
	end
	for _, x in { -51, 0, 51 } do
		mark(x, -28, x, 28)
	end
	for i = 1, 20 do
		local a, b = (i - 1) * math.pi / 10, i * math.pi / 10
		mark(math.cos(a) * 7, math.sin(a) * 7, math.cos(b) * 7, math.sin(b) * 7)
	end
	for _, side in { -1, 1 } do
		local x = side * 51
		local inner = x - side * 12
		mark(inner, -15, inner, 15)
		mark(x, -15, inner, -15)
		mark(x, 15, inner, 15)
		for _, z in { -6.2, 6.2 } do
			solid(
				p,
				"GoalPost",
				at * CFrame.new(x, 3.45, z),
				Vector3.new(0.25, 6.7, 0.25),
				paint,
				Enum.Material.Metal,
				true
			)
			strip(
				p,
				"GoalStay",
				relative(at, x, 6.65, z),
				relative(at, x + side * 3.5, 0.35, z),
				0.14,
				0.14,
				steel,
				Enum.Material.Metal
			)
		end
		solid(
			p,
			"Crossbar",
			at * CFrame.new(x, 6.75, 0),
			Vector3.new(0.28, 0.28, 12.65),
			paint,
			Enum.Material.Metal,
			true
		)
		for k = -5, 5, 2 do
			strip(
				p,
				"GoalNet",
				relative(at, x, 6.6, k),
				relative(at, x + side * 3.5, 0.3, k),
				0.045,
				0.045,
				paint,
				Enum.Material.Fabric
			)
		end
		for j = 1, 3 do
			local fraction = j / 4
			strip(
				p,
				"GoalNet",
				relative(at, x + side * 3.5 * fraction, 6.6 * (1 - fraction), -6.2),
				relative(at, x + side * 3.5 * fraction, 6.6 * (1 - fraction), 6.2),
				0.045,
				0.045,
				paint,
				Enum.Material.Fabric
			)
		end
	end
end
local function buildLot(palette: Instance, parent: Folder, row: any): Folder
	local group = folder(parent, row.kind)
	local at = CFrame.new(row.x, terrain(row.x, row.z), row.z)
		* CFrame.Angles(0, math.rad(row.yaw), 0)
	group:SetAttribute("Ground", at)
	if row.kind == "Rail" then
		addRail(group, at, palette)
	elseif row.kind == "Containers" then
		solid(
			group,
			"LoadingApron",
			at * CFrame.new(0, 0.045, 0),
			Vector3.new(62, 0.12, 32),
			gravel,
			Enum.Material.Concrete
		)
		for i, lot in { { -19, -6, 0 }, { 4, -6, 0 }, { 19, 7, 0 }, { -17, 7, 0 }, { 4, -6, 7.58 } } do
			prefab(
				palette,
				group,
				"Night_shipping_container",
				"Cargo" .. i,
				at * CFrame.new(lot[1], lot[3] + 0.12, lot[2]),
				0.90
			)
		end
	elseif row.kind == "Boiler" then
		prefab(palette, group, row.source, "BoilerHouse", at * CFrame.new(-6, 0, 0), 0.95)
		prefab(
			palette,
			group,
			"Night_chimneys",
			"ChimneyStack",
			at * CFrame.new(23, 0, 0) * CFrame.Angles(0, math.pi / 2, 0),
			0.42
		)
	elseif row.kind == "Gate" then
		prefab(palette, group, row.source, "WatchHouse", at * CFrame.new(-5, 0, 3), 0.78)
		prefab(
			palette,
			group,
			"Night_metal_fence_gate",
			"WorksGate",
			at * CFrame.new(5, 0, -7),
			0.80
		)
		prefab(
			palette,
			group,
			"modular_chainlink_fence",
			"FenceFront",
			at * CFrame.new(-6.8, 0, -7),
			0.39
		)
		prefab(
			palette,
			group,
			"modular_chainlink_fence",
			"FenceReturn",
			at * CFrame.new(11.2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0),
			0.5
		)
	elseif row.kind == "Field" then
		field(group, at)
	elseif row.kind == "Garages" then
		prefab(palette, group, row.source, "SageGarage", at * CFrame.new(-15.5, 0, 0), 0.92)
		prefab(
			palette,
			group,
			"Night_metal_garage_Sand",
			"SandGarage",
			at * CFrame.new(15, 0, 0),
			0.92
		)
	elseif row.kind == "Park" then
		strip(
			group,
			"GravelWalk",
			relative(at, -24, 0.047, 15),
			relative(at, 1, 0.047, 3),
			4,
			0.09,
			gravel,
			Enum.Material.Pebble
		)
		strip(
			group,
			"GravelWalk",
			relative(at, 1, 0.047, 3),
			relative(at, 19, 0.047, -24),
			4,
			0.09,
			gravel,
			Enum.Material.Pebble
		)
		for i, r in { { -15, -13, 0.76 }, { 14, 14, 0.88 }, { -19, 19, 0.93 }, { 11, -19, 0.81 } } do
			prefab(
				palette,
				group,
				({ "Tree_Birch", "Tree_Poplar", "Bush_Spreading", "Tree_Maple" })[i],
				"ParkPlant" .. i,
				at * CFrame.new(r[1], 0, r[2]) * CFrame.Angles(0, i * 1.6, 0),
				r[3]
			)
		end
		for i, x in { -10, 8 } do
			prefab(
				palette,
				group,
				"Night_bench_park",
				"ParkBench" .. i,
				at
					* CFrame.new(x, 0, if i == 1 then 12 else -10)
					* CFrame.Angles(0, if i == 1 then 0.5 else -1, 0),
				1
			)
		end
	else
		local scale = if row.kind == "Warehouse"
			then 0.90
			elseif row.kind == "FlatsTwo" then 0.90
			else 0.97
		prefab(palette, group, row.source, row.kind, at, scale)
	end
	return group
end
local waters = {
	{ "RiverFishing", "Fishing" },
	{ "IceCreamVendor", "Vendor" },
	{ "CafeGuest", "Reader" },
	{ "BeachPairA", "Friend" },
	{ "BeachPairB", "Resting" },
	{ "VillageShopper", "Shopper" },
	{ "VillageWell", "Friend" },
}
local stops = {
	"Tram_2",
	"Tram_4",
	"Tram_6",
	"Tram_8",
	"Bus_1",
	"Bus_2",
	"Bus_4",
	"Minibus_2",
	"Minibus_5",
	"Trolley_1",
	"Trolley_3",
}
local doorRoles = {
	{ "Grocery", "Shopper" },
	{ "Clinic", "Friend" },
	{ "Dealer", "Worker" },
	{ "Workshop", "Sweeper" },
	{ "Sanitation", "Worker" },
	{ "CarCourier", "Worker" },
	{ "Hall", "Reader" },
	{ "School", "Friend" },
	{ "PhoneShop", "Shopper" },
}
local placed = {
	{ 130, 209, "Vendor" },
	{ 150, 225, "Shopper" },
	{ 156, 203, "Shopper" },
	{ -753, 24, "Sweeper" },
	{ -654, -89, "Reader" },
	{ 1640, -350, "Worker" },
	{ 1631, -357, "Worker" },
	{ -788, 879, "Friend" },
}
local function footpoint(city: Instance, desired: Vector3, sidewalk: boolean): Vector3?
	local possible: Vector3? = nil
	-- Tram stop markers sit over the track. Scan outwards to the actual pedestrian surface.
	for _, radius in
		(if sidewalk
			then { 0, 3, 7, 13, 18, 24, 32, 40, 48, 54, 62 }
			else { 0, 2.3, 4.3, 7, 10, 15 })
	do
		for n = 1, if radius == 0 then 1 else 12 do
			local a = n * math.pi / 6
			local point = desired + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius)
			local hit = floor(city, point)
			if
				not hit
				or hit.Material == Enum.Material.Water
				or hit.Normal.Y < 0.85
				or math.abs(hit.Position.Y - desired.Y) > 4.0
			then
				continue
			end
			local path = hit.Instance:GetFullName():lower()
			if
				path:find("asphalt", 1, true)
				or path:find("ballast", 1, true)
				or path:find("rail", 1, true)
				or path:find("roaddeck", 1, true)
			then
				continue
			end
			if not openSpace(city, hit.Position, 4.7, 2.8) then
				continue
			end
			if
				not sidewalk
				or path:find("sidewalk", 1, true)
				or path:find("platform", 1, true)
				or path:find("walk", 1, true)
			then
				return hit.Position
			end
			if not possible and hit.Instance == workspace.Terrain then
				possible = hit.Position
			end
		end
	end
	return possible
end
local function facing(p: Vector3, direction: Vector3): CFrame
	local f = direction * Vector3.new(1, 0, 1)
	return CFrame.lookAt(p, p + (if f.Magnitude > 0.01 then f.Unit else Vector3.zAxis))
end
local function populate(city: Instance, root: Folder): (number, number)
	local actors = root:FindFirstChild("Residents") :: Folder? or folder(root, "Residents")
	local source =
		assert(Storage:FindFirstChild("CitizenAvatars", true), "Baked CitizenAvatars missing")
	local index = 0
	local function add(role: string, pose: CFrame?)
		index += 1
		if not pose or actors:FindFirstChild(string.format("%02d_%s", index, role)) then
			return
		end
		local avatar = assert(
			source:FindFirstChild(string.format("Citizen%02d", 1 + (index * 5) % 9))
		) :: Model
		Residents.place(actors, pose, role, index, avatar)
	end
	local shore = city:FindFirstChild("WaterfrontVillage")
	local anchors = shore and shore:FindFirstChild("SceneAnchors")
	local unresolved = 0
	for _, pair in waters do
		local v = anchors and anchors:FindFirstChild(pair[1])
		if v and v:IsA("BasePart") then
			add(pair[2], v.CFrame)
		else
			add(pair[2], nil)
			unresolved += 1
		end
	end
	local stopFolder = city:FindFirstChild("Markers")
		and (city :: any).Markers:FindFirstChild("Stop")
	for i, name in stops do
		local mark = stopFolder and stopFolder:FindFirstChild("Stop_" .. name)
		local p = if mark and mark:IsA("BasePart")
			then footpoint(city, mark.Position, true)
			else nil
		add(
			if i % 4 == 0 then "Reader" elseif i % 3 == 0 then "Shopper" else "Waiting",
			if p and mark and mark:IsA("BasePart") then facing(p, mark.Position - p) else nil
		)
	end
	local doors = city:FindFirstChild("Doors")
	for _, pair in doorRoles do
		local d = doors and doors:FindFirstChild("TODO_" .. pair[1] .. "_Entrance")
		local p = if d and d:IsA("BasePart")
			then footpoint(
				city,
				d.Position + d.CFrame.LookVector * 8 + d.CFrame.RightVector * 5.4,
				false
			)
			else nil
		add(pair[2], if p and d and d:IsA("BasePart") then facing(p, d.CFrame.RightVector) else nil)
	end
	for _, r in placed do
		local p = footpoint(city, Vector3.new(r[1] :: number, 0, r[2] :: number), false)
		add(
			r[3] :: string,
			if p then facing(p, Vector3.new(math.cos(index), 0, math.sin(index))) else nil
		)
	end
	-- Only public plaza, industrial street and promenade benches; preserve residential courtyards.
	local desiredBenches = {
		{ -968, -55 },
		{ -592, 35 },
		{ -1212, -1119 },
		{ 406, -1014 },
		{ 1274, 148 },
		{ 760, 499 },
		{ 2178, -376 },
		{ 2257, -423 },
	}
	local benches = {}
	for _, district in { "Center", "Business", "Industrial", "Embankment" } do
		local area = city:FindFirstChild(district)
		if area then
			for _, v in area:GetDescendants() do
				if
					v:IsA("Model")
					and v.Name:lower():find("bench", 1, true)
					and not v:FindFirstAncestor("Colliders")
				then
					table.insert(benches, v)
				end
			end
		end
	end
	for _, point in desiredBenches do
		local best: Model? = nil
		local bestDist = 18
		for _, b in benches do
			local cf, size = b:GetBoundingBox()
			local dist = (Vector2.new(cf.X, cf.Z) - Vector2.new(point[1], point[2])).Magnitude
			if dist < bestDist and size.Y > 1.2 then
				bestDist, best = dist, b
			end
		end
		local pose: CFrame? = nil
		if best then
			local cf, size = best:GetBoundingBox()
			local forward = if size.X >= size.Z then cf.LookVector else cf.RightVector
			local base = cf.Position - Vector3.yAxis * (size.Y * 0.5) + forward.Unit * 0.15
			pose = facing(base, forward)
		end
		add("Bench", pose)
	end
	local features = root.Lots
	for _, item in
		{
			{ "Rail", -22, 9, "Worker" },
			{ "Gate", -7, -9, "Worker" },
			{ "Containers", 15, 11, "Worker" },
			{ "Boiler", 5, 20, "Worker" },
			{ "Field", -41, 25, "Friend" },
			{ "Field", 18, -27, "Resting" },
			{ "Park", 7, 1, "Reader" },
			{ "Park", -16, -5, "Friend" },
		}
	do
		local group = features:FindFirstChild(item[1] :: string)
		local cf = group and group:GetAttribute("Ground")
		local desired = if typeof(cf) == "CFrame"
			then cf * Vector3.new(item[2] :: number, 0, item[3] :: number)
			else nil
		local p = if desired then footpoint(city, desired, false) else nil
		add(item[4] :: string, if p then facing(p, cf.Position - p) else nil)
	end
	Residents.benchNeighbors(actors)
	return #actors:GetChildren(), unresolved
end
local function summary(root: Folder): any
	local counts = {}
	local greenFolder = root:FindFirstChild("StreetTrees")
	if greenFolder then
		for _, tree in greenFolder:GetChildren() do
			local species = tree:GetAttribute("PaletteSource") or "unknown"
			counts[species] = (counts[species] or 0) + 1
		end
	end
	return {
		lots = #root.Lots:GetChildren(),
		streetTrees = if greenFolder then #greenFolder:GetChildren() else 0,
		species = counts,
		residents = #root.Residents:GetChildren(),
		missingWaterfrontAnchors = root:GetAttribute("MissingWaterfrontAnchors") or 0,
		revision = revision,
	}
end
local function fill(city: Instance, palette: Instance, stage: Folder): any
	for _, row in Plan.Lots do
		surveyPlot(city, row)
	end
	local lots = folder(stage, "Lots")
	for _, row in Plan.Lots do
		buildLot(palette, lots, row)
	end
	paths(stage)
	local trees = folder(stage, "StreetTrees")
	for i, row in Plan.Trees do
		local floorHit = floor(city, Vector3.new(row.x, 0, row.z))
		if
			not floorHit
			or floorHit.Instance ~= workspace.Terrain
			or floorHit.Material == Enum.Material.Water
		then
			continue
		end
		if not openSpace(city, floorHit.Position, 5, 2.8) then
			continue
		end
		local tree = prefab(
			palette,
			trees,
			row.source,
			string.format("%s_%02d", row.road, i),
			CFrame.new(floorHit.Position) * CFrame.Angles(0, math.rad(row.yaw), 0),
			row.scale
		)
		tree:SetAttribute("Street", row.road)
	end
	local n, missing = populate(city, stage)
	assert(n >= 40 - missing, "Too few scenic residents: " .. n)
	stage:SetAttribute("MissingWaterfrontAnchors", missing)
	return summary(stage)
end
-- Preview creates detached clones, so no models or undo history are written into the place.
function M.preview(city: Instance, palette: Instance): any
	local stage = Instance.new("Folder")
	local ok, result = pcall(fill, city, palette, stage)
	stage:Destroy()
	if not ok then
		error(result)
	end
	return result
end
function M.install(city: Instance, palette: Instance): any
	assert(not game:GetService("RunService"):IsRunning(), "Neighborhoods.install requires Edit")
	local previous = city:FindFirstChild("NeighborhoodDetails")
	if previous and previous:IsA("Folder") and previous:GetAttribute("Revision") == revision then
		local old = previous:FindFirstChild("Residents")
		local redo = old and old:FindFirstChildWhichIsA("Model")
		if redo and redo:GetAttribute("ScenePose") ~= 2 then
			local store = Storage:FindFirstChild("_archive") or folder(Storage, "_archive")
			old.Name = "NeighborhoodResidents_before_pose_" .. os.time()
			old.Parent = store
			local ok, problem = pcall(populate, city, previous)
			if not ok then
				local incomplete = previous:FindFirstChild("Residents")
				if incomplete then
					incomplete:Destroy()
				end
				old.Name, old.Parent = "Residents", previous
				error(problem)
			end
		end
		for _, m in previous.Residents:GetChildren() do
			if m:IsA("Model") then
				Residents.face(m)
			end
		end
		local n, missing = populate(city, previous)
		assert(n >= 40 - missing, "Missing street scenes after reapply")
		previous:SetAttribute("MissingWaterfrontAnchors", missing)
		return summary(previous)
	end
	local oldName = if previous then previous.Name else nil
	if previous then
		local store = Storage:FindFirstChild("_archive") or folder(Storage, "_archive")
		previous.Name = "NeighborhoodDetails_" .. os.time()
		previous.Parent = store
	end
	local stage = folder(city, "NeighborhoodDetails_Staging")
	local ok, result = pcall(fill, city, palette, stage)
	if not ok then
		stage:Destroy()
		if previous and oldName then
			previous.Name = oldName
			previous.Parent = city
		end
		error(result)
	end
	stage.Name = "NeighborhoodDetails"
	stage:SetAttribute("Revision", revision)
	return result
end
return table.freeze(M)
