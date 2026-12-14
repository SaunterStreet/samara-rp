--!strict
-- Edit installer. The five lay-bys were surveyed against the actual CityV3 roads.
local Storage = game:GetService("ServerStorage")
local World = {}
local V = Vector3.new
local C = CFrame.new
local navy = Color3.fromRGB(45, 72, 98)
local cream = Color3.fromRGB(235, 229, 211)
local timber = Color3.fromRGB(176, 138, 100)
local mint = Color3.fromRGB(151, 189, 176)
local metal = Color3.fromRGB(85, 107, 119)
local white = Color3.fromRGB(244, 242, 221)
local sites = {
	{
		"Theatre",
		"Театральная улица",
		297.43,
		387.71,
		296.04,
		374.78,
		0.994,
		-0.107,
		60,
	},
	{ "Garden", "Садовое кольцо", -1428.82, 586, -1428.28, 598.99, -0.999, 0.041, 60 },
	{ "School", "Школьная улица", -518.03, 933.88, -505.04, 933.42, 0.035, 0.999, 40 },
	{
		"Workshop",
		"Мастерская улица",
		2341.76,
		-249.88,
		2354.17,
		-246.04,
		-0.296,
		0.955,
		60,
	},
	{ "Housing", "Жилая улица", 581.60, 883.89, 583.14, 896.80, -0.993, 0.118, 60 },
}
local function folder(parent: Instance, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		return existing
	end
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
local function model(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end
local function box(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Anchored, p.CanCollide, p.CanTouch = true, solid == true, false
	p.CanQuery = true
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function marker(parent: Instance, name: string, size: Vector3, cf: CFrame): Part
	local p = box(parent, name, size, cf, white)
	p.Transparency, p.CanQuery, p.CastShadow = 1, false, false
	return p
end
local function board(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	caption: string,
	background: Color3
): Part
	local p = box(parent, name, size, cf, background, Enum.Material.Metal)
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.SizingMode =
		"Lettering", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = 64, 0.24, 135
	gui.Parent = p
	local label = Instance.new("TextLabel")
	label.AnchorPoint, label.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	label.Size, label.BackgroundTransparency = UDim2.fromScale(0.92, 0.83), 1
	label.TextColor3, label.Font, label.TextScaled, label.TextWrapped, label.Text =
		white, Enum.Font.GothamBold, true, true, caption
	label.Parent = gui
	return p
end
local function ground(roads: Instance, point: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local surfaces: { Instance } = { workspace.Terrain }
	local streets = roads:FindFirstChild("CityV3")
	if streets then
		table.insert(surfaces, streets)
	end
	params.FilterDescendantsInstances = surfaces
	params.RespectCanCollide = true
	local hit = workspace:Raycast(V(point.X, 6, point.Z), V(0, -16, 0), params)
	return V(point.X, if hit then hit.Position.Y else 0, point.Z)
end
local function guard(post: Model, base: CFrame)
	local npc = model("Officer")
	npc.Parent = post
	local skin = Color3.fromRGB(219, 185, 155)
	local coal = Color3.fromRGB(57, 65, 72)
	local function limb(name: string, size: Vector3, pos: Vector3, color: Color3): Part
		return box(npc, name, size, base * C(pos), color)
	end
	for _, x in { -0.36, 0.36 } do
		limb("Shoe", V(0.61, 0.33, 0.96), V(x, 0.17, -0.10), coal)
		limb("Trouser", V(0.59, 1.76, 0.65), V(x, 1.19, 0), navy)
	end
	local torso = limb("Jacket", V(1.51, 1.58, 0.83), V(0, 2.87, 0), navy)
	limb("Reflector", V(1.53, 0.13, 0.85), V(0, 2.85, 0), cream)
	limb("Collar", V(0.64, 0.26, 0.59), V(0, 3.73, 0), navy)
	local head = limb("Head", V(0.94, 1.06, 0.88), V(0, 4.27, 0), skin)
	head.Shape = Enum.PartType.Ball
	limb("Cap", V(1, 0.31, 0.94), V(0, 4.77, 0), navy)
	limb("Visor", V(0.9, 0.10, 0.54), V(0, 4.64, -0.50), coal)
	limb("LeftSleeve", V(0.47, 1.03, 0.61), V(-0.99, 2.96, 0), navy)
	limb("LeftGlove", V(0.40, 0.48, 0.49), V(-0.99, 2.25, 0), cream)
	local arm = limb("RightSleeve", V(0.47, 1.03, 0.61), V(0.99, 2.96, 0), navy)
	arm.Anchored, arm.Massless = false, true
	local shoulder = Instance.new("Motor6D")
	shoulder.Name, shoulder.Part0, shoulder.Part1 = "DirectTraffic", torso, arm
	shoulder.C0, shoulder.C1 = C(0.99, 0.59, 0), C(0, 0.5, 0)
	shoulder.Parent = torso
	local function attach(name: string, size: Vector3, localCf: CFrame, col: Color3)
		local p = box(npc, name, size, arm.CFrame * localCf, col)
		p.Anchored, p.Massless = false, true
		local joint = Instance.new("WeldConstraint")
		joint.Part0, joint.Part1, joint.Parent = arm, p, p
	end
	attach("RightGlove", V(0.41, 0.49, 0.49), C(0, -0.70, 0), cream)
	for i = 0, 4 do
		attach(
			"BatonBand",
			V(0.17, 0.245, 0.17),
			C(0, -0.7, -0.24 - i * 0.237) * CFrame.Angles(math.pi / 2, 0, 0),
			if i % 2 == 0 then white else coal
		)
	end
end
local function patrol(
	post: Model,
	roads: Instance,
	carSource: Model,
	bay: Vector3,
	dir: Vector3,
	out: Vector3
)
	local car = carSource:Clone()
	car.Name = "ParkedPatrol"
	for _, object in car:GetDescendants() do
		if object:IsA("BaseScript") or object:IsA("ProximityPrompt") then
			object:Destroy()
		elseif object:IsA("BasePart") then
			object.Anchored, object.CanCollide, object.CanTouch = true, false, false
		end
	end
	local foot = ground(roads, bay + dir * 21 + out * 0.5)
	local roadFrame = CFrame.lookAt(foot, foot + dir)
	local bound, size = car:GetBoundingBox()
	car:PivotTo(roadFrame * C(0, size.Y / 2, 0) * bound:ToObjectSpace(car:GetPivot()))
	car.Parent = post
	local electric = Color3.fromRGB(77, 139, 178)
	local lightAt = roadFrame * C(0, size.Y + 0.1, 0.4)
	box(post, "LightBarMount", V(3.5, 0.17, 0.68), lightAt, metal, Enum.Material.Metal)
	for _, x in { -1.10, 1.10 } do
		box(
			post,
			"Lens",
			V(1.21, 0.30, 0.67),
			lightAt * C(x, 0.23, 0),
			electric,
			Enum.Material.Glass
		)
	end
	for _, side in { -1, 1 } do
		local panel = roadFrame
			* C(side * (size.X / 2 + 0.045), size.Y * 0.47, 0.5)
			* CFrame.Angles(0, -side * math.pi / 2, 0)
		board(post, "DoorLivery", panel, V(5.2, 1.12, 0.08), "ДПС   /   63", navy)
	end
	local signBase = ground(roads, bay + out * 6.2 + dir * 7.2)
	local sign = CFrame.lookAt(signBase, signBase - out)
	box(post, "SignFoot", V(0.2, 2.6, 0.2), sign * C(0, 1.3, 0), metal, Enum.Material.Metal)
	board(post, "PostSign", sign * C(0, 3.18, 0), V(4.0, 1.22, 0.20), "Пост ДПС", navy)
end
local function postAt(roads: Instance, donor: Model, car: Model, row: any): Model
	local post = model(row[1])
	post:SetAttribute("Street", row[2])
	post:SetAttribute("EquipmentId", "Post" .. row[1])
	post:SetAttribute("SpeedLimit", row[9])
	local bay = V(row[3], 0, row[4])
	local lane = V(row[5], 0, row[6])
	local out = (bay - lane).Unit
	local dir = V(row[7], 0, row[8]).Unit
	local mid = ground(roads, bay) + V(0, 0.2, 0)
	local byCar = row[1] == "Theatre" or row[1] == "Workshop"
	if byCar then
		mid -= dir * 8
	end
	marker(post, "StopZone", V(14, 0.2, if byCar then 37 else 58), CFrame.lookAt(mid, mid + dir))
	if byCar then
		patrol(post, roads, car, bay, dir, out)
	else
		local hut = donor:Clone()
		hut.Name = "Booth"
		hut:ScaleTo(hut:GetScale() * 0.71)
		for _, d in hut:GetDescendants() do
			if d:IsA("BaseScript") or d:IsA("ProximityPrompt") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.Anchored, d.CanCollide, d.CanTouch = true, false, false
			end
		end
		local bounds, size = hut:GetBoundingBox()
		local along = if row[1] == "Garden" then 22 elseif row[1] == "School" then -54 else 13
		local foot = ground(roads, bay + out * (8 + size.Z / 2) + dir * along)
		local front = CFrame.lookAt(foot, foot - out)
		-- Palette buildings face +Z; CFrame.LookVector looks along -Z.
		local target = front * C(0, size.Y / 2, 0) * CFrame.Angles(0, math.pi, 0)
		hut:PivotTo(target * bounds:ToObjectSpace(hut:GetPivot()))
		hut.Parent = post
		board(
			post,
			"PostSign",
			front * C(0, size.Y - 1.0, -size.Z / 2 - 0.22),
			V(6.5, 1.6, 0.20),
			"ДПС  /  " .. row[2],
			navy
		)
	end
	local at =
		ground(roads, bay + out * (if byCar then 6.2 else 8.6) + dir * (if byCar then 3 else -6))
	guard(post, CFrame.lookAt(at, at - dir - out * 0.55))
	return post
end
local function detentionRoom(): Model
	local m = model("Detention")
	local origin = marker(m, "Origin", V(0.25, 0.25, 0.25), C())
	m.PrimaryPart = origin
	marker(m, "Bounds", V(59, 18, 39), C(0, 8, 0))
	marker(m, "SpawnIn", V(2, 0.2, 2), C(-20, 0.35, 9) * CFrame.Angles(0, -1.5, 0))
	local function furnish(
		name: string,
		size: Vector3,
		x: number,
		y: number,
		z: number,
		col: Color3,
		mat: Enum.Material?,
		solid: boolean?
	): Part
		return box(m, name, size, C(x, y, z), col, mat, solid)
	end
	local concrete, wood = Enum.Material.Concrete, Enum.Material.WoodPlanks
	furnish("CellFloor", V(17, 0.5, 38), -20.5, 0, -0.1, cream, concrete, true)
	furnish("DayRoomFloor", V(23, 0.5, 38), -0.5, 0, -0.1, timber, wood, true)
	furnish(
		"YardPaving",
		V(18, 0.5, 38),
		20,
		0,
		-0.1,
		Color3.fromRGB(161, 173, 162),
		Enum.Material.Pavement,
		true
	)
	for _, z in { -19.3, 19.3 } do
		furnish("EndWall", V(58.8, 11.5, 0.55), 0, 5.9, z, cream, concrete, true)
	end
	for _, x in { -29.2, 29.2 } do
		furnish("SideWall", V(0.55, 11.5, 39), x, 5.9, 0, mint, concrete, true)
	end
	for _, x in { -12, 11 } do
		furnish("Partition", V(0.4, 10.5, 16), x, 5.5, -11.1, cream, concrete, true)
		furnish("Partition", V(0.4, 10.5, 11.5), x, 5.5, 13.2, cream, concrete, true)
		furnish("Lintel", V(0.45, 2.4, 10.5), x, 9.73, 2.2, mint, concrete, true)
	end
	furnish("Roof", V(40.3, 0.44, 38.8), -9, 11.88, 0, cream, concrete, true)
	for _, z in { -5, 6 } do
		furnish("CotFrame", V(4.5, 0.6, 8), -25, 1.2, z, metal, Enum.Material.Metal, true)
		furnish("Mattress", V(4.3, 0.55, 7.8), -25, 1.76, z, mint, Enum.Material.Fabric, true)
		furnish("Pillow", V(3.4, 0.45, 1.7), -25, 2.22, z - 2.7, white, Enum.Material.Fabric)
		for _, dz in { -2.9, 2.9 } do
			furnish(
				"CotFoot",
				V(3.6, 0.82, 0.35),
				-25,
				0.66,
				z + dz,
				metal,
				Enum.Material.Metal,
				true
			)
		end
	end
	for _, z in { -12, 12 } do
		furnish("Table", V(6.5, 0.45, 3.5), 0, 3.0, z, timber, wood, true)
		for _, x in { -2.6, 2.6 } do
			furnish("Trestle", V(0.45, 2.65, 2.7), x, 1.55, z, metal, Enum.Material.Metal, true)
		end
		for _, dz in { -3.2, 3.2 } do
			furnish("Bench", V(6.3, 0.44, 1.5), 0, 1.55, z + dz, timber, wood, true)
			for _, x in { -2.4, 2.4 } do
				furnish(
					"BenchFoot",
					V(0.4, 1.16, 1.2),
					x,
					0.83,
					z + dz,
					metal,
					Enum.Material.Metal,
					true
				)
			end
		end
	end
	for i = 0, 7 do
		furnish(
			"LibraryBook",
			V(0.28, 1.30 + (i % 3) * 0.14, 0.86),
			-6.7 + i * 0.31,
			3.25,
			17.65,
			if i % 2 == 0 then navy else mint,
			Enum.Material.SmoothPlastic
		)
	end
	furnish("LibraryShelf", V(7, 0.30, 1.55), -5.8, 2.47, 17.75, timber, wood, true)
	for _, x in { -21, -1, 20 } do
		local lamp =
			furnish("WallLight", V(3.2, 0.5, 0.32), x, 8.6, 18.84, white, Enum.Material.Neon)
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows =
			Color3.fromRGB(255, 238, 201), 25, 1.1, false
		light.Parent = lamp
	end
	for _, z in { -13, 13 } do
		furnish("YardPlanter", V(2.7, 1.35, 4.2), 25, 0.95, z, timber, wood, true)
		local bush = furnish("Leaves", V(3.1, 2.3, 3.9), 25, 2.12, z, mint, Enum.Material.Grass)
		bush.Shape = Enum.PartType.Ball
	end
	furnish("BroomHandle", V(0.18, 4.2, 0.18), 24, 2.77, -2, timber, wood)
	furnish("BroomHead", V(1.35, 0.65, 0.51), 24, 0.63, -2, metal, Enum.Material.Fabric)
	local yard = marker(m, "YardWork", V(2, 2, 2), C(23.7, 2.6, -2))
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText, pp.ObjectText, pp.MaxActivationDistance, pp.RequiresLineOfSight =
		"Убрать двор", "Инвентарь", 7, false
	pp.Parent = yard
	board(m, "DayRoomSign", C(0, 6.2, 18.97), V(7, 1.45, 0.18), "Общий зал", navy)
	board(
		m,
		"WorkSign",
		C(27.9, 5.2, -1.8) * CFrame.Angles(0, math.pi / 2, 0),
		V(7.3, 1.62, 0.2),
		"Инвентарь  /  Уборка двора",
		navy
	)
	return m
end
function World.install(city: Instance, palette: Instance): any
	local roads = assert(city:FindFirstChild("Roads"), "City.Roads")
	local donor = assert(
		palette:FindFirstChild("Night_site_cabin", true),
		"Palette.Buildings.Night_site_cabin"
	) :: Model
	local car = assert(
		palette:FindFirstChild("Volzhanka_3110", true),
		"Palette.Vehicles.Volzhanka_3110"
	) :: Model
	local district = assert(city:FindFirstChild("Industrial"), "City.Industrial")
	local building = assert(
		district:FindFirstChild("Factory_Workshop_099", true),
		"Industrial.Factory_Workshop_099"
	)
	local eq = folder(roads, "OrderEquipment")
	local posts = folder(eq, "PolicePosts")
	for _, row in sites do
		local previous = posts:FindFirstChild(row[1] :: string)
		local revision = if row[1] == "School" then 3 else 2
		if previous and previous:GetAttribute("SurveyRevision") == revision then
			continue
		end
		local fresh = postAt(roads, donor, car, row)
		fresh:SetAttribute("SurveyRevision", revision)
		if previous then
			previous.Parent = folder(folder(Storage, "_archive"), "PoliceWorld_v1")
		end
		fresh.Parent = posts
	end
	local rooms = folder(Storage, "Interiors")
	if not rooms:FindFirstChild("Detention") then
		detentionRoom().Parent = rooms
	end
	local previousSite = eq:FindFirstChild("DetentionSite")
	if not previousSite or previousSite:GetAttribute("SurveyRevision") ~= 2 then
		local entrance = model("DetentionSite")
		entrance:SetAttribute("Exterior", building:GetFullName())
		-- Surveyed in the native exported triangle frame. Infill sits behind the masonry.
		local normal = V(-0.480113, 0, 0.877207).Unit
		local facade = CFrame.fromMatrix(
			V(2208.533, 0.035, -160.306),
			V(0.877207, 0, 0.480113).Unit,
			Vector3.yAxis
		)
		local function fit(
			name: string,
			size: Vector3,
			x: number,
			y: number,
			z: number,
			col: Color3,
			mat: Enum.Material
		): Part
			return box(entrance, name, size, facade * C(x, y, z), col, mat, true)
		end
		local glaze = Color3.fromRGB(141, 169, 176)
		local gate = Color3.fromRGB(103, 128, 133)
		fit("ServiceShutter", V(11.42, 18.15, 0.34), -7.05, 9.05, 14.16, gate, Enum.Material.Metal)
		for i = 1, 13 do
			fit(
				"ShutterFold",
				V(11.14, 0.12, 0.12),
				-7.05,
				i * 1.27,
				14.39,
				metal,
				Enum.Material.Metal
			)
		end
		fit("Window", V(4.18, 16.72, 0.26), -17.84, 8.4, 14.08, glaze, Enum.Material.Glass)
		for i = 1, 4 do
			fit(
				"WindowBar",
				V(4.18, 0.13, 0.18),
				-17.84,
				i * 3.27,
				14.31,
				cream,
				Enum.Material.Metal
			)
		end
		fit("VestibuleDoor", V(3.87, 8.4, 0.32), 5.37, 4.19, 14.08, navy, Enum.Material.Metal)
		fit("DoorLight", V(2.97, 3.2, 0.09), 5.37, 5.75, 14.30, glaze, Enum.Material.Glass)
		fit("Pull", V(0.14, 0.9, 0.2), 6.60, 3.63, 14.40, white, Enum.Material.Metal)
		fit("Landing", V(8, 0.22, 4.3), 3.9, 0.17, 17.08, cream, Enum.Material.Concrete)
		local pos = facade:PointToWorldSpace(V(5.37, 0.35, 17.7))
		marker(entrance, "ReleasePoint", V(2, 0.2, 2), CFrame.lookAt(pos, pos + normal))
		local facing = facade * C(0, 0, 26) * CFrame.Angles(0, math.pi, 0)
		-- A two-sided directory beside the original footpath leaves the entrance width clear.
		local base = facing * C(7.1, 0, 0)
		for _, x in { -3.8, 3.8 } do
			box(
				entrance,
				"SignPost",
				V(0.32, 3.13, 0.32),
				base * C(x, 1.565, 0.04),
				metal,
				Enum.Material.Metal
			)
		end
		board(
			entrance,
			"ExteriorSign",
			base * C(0, 4.35, 0),
			V(9, 2.55, 0.25),
			"Изолятор временного содержания",
			navy
		)
		board(
			entrance,
			"ReverseSign",
			base * C(0, 4.35, 0.21) * CFrame.Angles(0, math.pi, 0),
			V(9, 2.55, 0.12),
			"Дежурный корпус",
			navy
		)
		entrance:SetAttribute("SurveyRevision", 2)
		if previousSite then
			previousSite.Parent = folder(folder(Storage, "_archive"), "PoliceWorld_v1")
		end
		entrance.Parent = eq
	end
	return {
		posts = #posts:GetChildren(),
		template = rooms:FindFirstChild("Detention") ~= nil,
		exterior = building:GetFullName(),
	}
end
return World
