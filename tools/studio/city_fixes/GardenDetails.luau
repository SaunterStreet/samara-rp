--!strict
-- Edit-only. Low glass growing frames on existing vegetable beds and firewood beside actual sheds.
local Garden = {}
local up = Vector3.yAxis
-- Bed centres measured from the nine planted seedlings, angles from the planted rows.
local beds = {
	{ -1601.374, 1350.696, -10.29 },
	{ -1926.343, -418.045, -96.34 },
	{ -983.142, 917.277, 14.19 },
	{ -1654.24, 543.453, -5.15 },
}
-- Clear 4.1 x 6.55 stud strips against the side walls of four existing sheds.
local stacks = {
	{ -1603.558, 1335.355, -15.843 },
	{ -1929.264, -369.581, -58.869 },
	{ -1024.564, 925.425, 14.189 },
	{ -1786.189, 408.057, -102.007 },
}

local function source(root: Instance, model: string, part: string, mesh: string): MeshPart
	local m = assert(root:FindFirstChild(model), model)
	local p = assert(m:FindFirstChild(part, true), part)
	assert(
		p:IsA("MeshPart") and p.MeshId == "rbxassetid://" .. mesh,
		"Изменился исходный меш " .. model .. "/" .. part
	)
	return p
end

local function copy(src: MeshPart, parent: Model, name: string, size: Vector3, at: CFrame): MeshPart
	local p = src:Clone()
	p.Name, p.Size, p.CFrame = name, size, at
	p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, false, true
	p:SetAttribute("GardenMeshSource", src.MeshId)
	p.Parent = parent
	return p
end

local function profile(city: Instance): RaycastParams
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Include
	q.FilterDescendantsInstances = { workspace.Terrain, assert(city:FindFirstChild("Roads")) }
	q.RespectCanCollide = true
	return q
end

local function support(q: RaycastParams, p: Vector3): RaycastResult
	local r = assert(
		workspace:Raycast(Vector3.new(p.X, 18, p.Z), -up * 50, q),
		"Не найдена земля в саду"
	)
	assert(r.Material ~= Enum.Material.Water, "Вода на дачном участке")
	return r
end

local function create(parent: Instance, name: string, id: number): Model
	local m = Instance.new("Model")
	m.Name = string.format("%s %02d", name, id)
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("GardenDetail", name)
	m.Parent = parent
	return m
end

local PIPE = "rbxassetid://74350576252157"
local PIPE_COLOR = "rbxassetid://110340060271663"
-- Area-weighted diffuse colour of garden_pipe's own UV islands in its reviewed 1k atlas.
local albedo = Color3.fromRGB(123, 156, 140)
local strutNames = {
	["Стойка"] = true,
	["Скат"] = true,
	["Форточка"] = true,
	["Упор форточки"] = true,
	["Продольный профиль"] = true,
}
local function pipeColor(src: MeshPart): Color3
	local skin = src:FindFirstChildOfClass("SurfaceAppearance")
	if not skin then
		return src.Color
	end
	assert(
		skin.ColorMap == PIPE_COLOR,
		"Изменён цветовой атлас садовой трубы"
	)
	local tint = skin.Color
	return Color3.new(albedo.R * tint.R, albedo.G * tint.G, albedo.B * tint.B)
end
local function cylinder(src: MeshPart, name: string, size: Vector3, pose: CFrame): Part
	local tube = Instance.new("Part")
	tube.Name, tube.Shape, tube.Size, tube.CFrame = name, Enum.PartType.Cylinder, size, pose
	tube.Color, tube.Material, tube.MaterialVariant =
		pipeColor(src), src.Material, src.MaterialVariant
	tube.Reflectance, tube.Transparency, tube.CastShadow =
		src.Reflectance, src.Transparency, src.CastShadow
	tube.Anchored, tube.CanCollide, tube.CanTouch, tube.CanQuery = true, false, false, true
	tube.TopSurface, tube.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	tube:SetAttribute("GardenMeshSource", PIPE)
	tube:SetAttribute("GardenStraightProfile", true)
	return tube
end
local function pvc(proto: MeshPart, parent: Model, name: string, a: Vector3, b: Vector3)
	local x = (b - a).Unit
	local z = if math.abs(x.Y) > 0.99 then Vector3.zAxis else x:Cross(up).Unit
	local y = z:Cross(x).Unit
	local rod = cylinder(
		proto,
		name,
		Vector3.new((b - a).Magnitude, 0.125, 0.125),
		CFrame.fromMatrix((a + b) / 2, x, y, z)
	)
	rod.Parent = parent
end

-- Only the four authored beds and their thirteen straight tubes take part.
-- The original assemblies and all surface maps remain recoverable in ServerStorage.
function Garden.upgradeFrameProfiles(city: Instance): any
	assert(game:GetService("RunService"):IsStudio(), "Требуется локальная Studio")
	local group = assert(
		assert(city:FindFirstChild("EnvironmentFixes")):FindFirstChild(
			"Дачное хозяйство"
		)
	)
	local pending = {}
	for i = 1, #beds do
		local frame = assert(
			group:FindFirstChild(("Парник %02d"):format(i)),
			"Не найден парник"
		)
		assert(
			frame:IsA("Model") and frame:GetAttribute("GardenDetail") == "Парник",
			"Неизвестный парник"
		)
		local count = 0
		for _, part in frame:GetChildren() do
			if not strutNames[part.Name] or part:GetAttribute("GardenMeshSource") ~= PIPE then
				continue
			end
			if
				part:IsA("Part")
				and part.Shape == Enum.PartType.Cylinder
				and part:GetAttribute("GardenStraightProfile")
			then
				count += 1
			elseif part:IsA("MeshPart") and part.MeshId == PIPE then
				assert(
					math.abs(part.Size.Y - 0.125) < 0.0002
						and math.abs(part.Size.Z - 0.125) < 0.0002,
					"Изменено сечение садовой трубы"
				)
				local tube = cylinder(part, part.Name, part.Size, part.CFrame)
				tube.Anchored, tube.CanCollide, tube.CanTouch, tube.CanQuery =
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery
				tube.CollisionGroup = part.CollisionGroup
				table.insert(pending, { old = part, new = tube, frame = frame })
				count += 1
			end
		end
		assert(
			count == 13,
			("Требуется 13 прямых труб: %s (%d)"):format(frame.Name, count)
		)
	end
	if #pending == 0 then
		return { frames = #beds, replaced = 0, profiles = #beds * 13 }
	end
	local storage = game:GetService("ServerStorage")
	local archive = storage:FindFirstChild("_archive")
	if not archive then
		archive = Instance.new("Folder")
		archive.Name, archive.Parent = "_archive", storage
	end
	local bucket = Instance.new("Folder")
	bucket.Name, bucket.Parent =
		"GardenFrameProfiles_" .. game:GetService("HttpService"):GenerateGUID(false), archive
	for _, row in pending do
		local oldFrame = bucket:FindFirstChild(row.frame.Name)
		if not oldFrame then
			oldFrame = Instance.new("Folder")
			oldFrame.Name, oldFrame.Parent = row.frame.Name, bucket
		end
		row.old.Parent = oldFrame
		row.new.Parent = row.frame
	end
	return { frames = #beds, replaced = #pending, profiles = #beds * 13, archive = bucket.Name }
end

local function glass(
	proto: MeshPart,
	model: Model,
	roof: CFrame,
	outer: Vector3,
	ridge: Vector3,
	halfLength: number
)
	local x = Vector3.zAxis
	local z = (ridge - outer).Unit
	local y = z:Cross(x)
	if y.Y < 0 then
		x = -x
		y = -y
	end
	local center = (outer + ridge) / 2
	local f = roof * CFrame.fromMatrix(center, x, y, z)
	local p = copy(
		proto,
		model,
		"Стекло",
		Vector3.new(halfLength * 2 - 0.095, 0.062, (ridge - outer).Magnitude - 0.1),
		f
	)
	p.Transparency, p.Reflectance = 0.54, 0.06
	p.Material, p.Color = Enum.Material.Glass, Color3.fromRGB(167, 197, 181)
	p.CastShadow = false
end

local function cloche(
	id: number,
	site: { number },
	group: Instance,
	pane: MeshPart,
	pipe: MeshPart,
	query: RaycastParams
): number
	local ground = support(query, Vector3.new(site[1], 0, site[2]))
	assert(
		ground.Instance.Name == "Vegetables",
		"Парник должен стоять над огородной грядкой"
	)
	local b = CFrame.new(site[1], ground.Position.Y, site[2])
		* CFrame.Angles(0, math.rad(site[3]), 0)
	local model = create(group, "Парник", id)
	model:SetAttribute("GroundDatum", ground.Position.Y)
	local wide, long = 3.37, 3.68
	local low, ridge = 1.48, 2.82
	local l = Vector3.new(-wide, low, 0)
	local m = Vector3.new(0, ridge, 0)
	local r = Vector3.new(wide, low + 0.42, 0) -- Ventilation sash propped open on the garden side.
	glass(pane, model, b, l, m, long)
	glass(pane, model, b, r, m, long)
	local posts = 0
	for _, z in { -long, long } do
		local offset = Vector3.new(0, 0, z)
		local function world(p: Vector3): Vector3
			return b:PointToWorldSpace(p + offset)
		end
		pvc(pipe, model, "Скат", world(l), world(m))
		pvc(pipe, model, "Форточка", world(m), world(r))
		for _, x in { -wide, wide } do
			local anchor = world(Vector3.new(x, 0, 0))
			local ray = support(query, anchor)
			assert(
				ray.Instance.Name == "Vegetables",
				"Опора парника за краем грядки"
			)
			anchor = Vector3.new(anchor.X, ray.Position.Y, anchor.Z)
			pvc(pipe, model, "Стойка", anchor, world(Vector3.new(x, low, 0)))
			posts += 1
		end
		pvc(pipe, model, "Упор форточки", world(Vector3.new(wide, low, 0)), world(r))
	end
	for _, v in { l, m, r } do
		pvc(
			pipe,
			model,
			"Продольный профиль",
			b:PointToWorldSpace(v + Vector3.zAxis * long),
			b:PointToWorldSpace(v - Vector3.zAxis * long)
		)
	end
	return posts
end

-- Convex cross sections read from the 16 imported vertices of each pine mesh.
-- The logs lie horizontally; a rotated bounding-box corner is not a contact point.
local profiles: { [string]: { Vector2 } } = {
	["rbxassetid://76701334163459"] = {
		Vector2.new(-0.26796, -0.5),
		Vector2.new(-0.46789, -0.32424),
		Vector2.new(-0.5, -0.03979),
		Vector2.new(-0.34548, 0.18672),
		Vector2.new(-0.11482, 0.4543),
		Vector2.new(0.20443, 0.5),
		Vector2.new(0.4591, 0.27611),
		Vector2.new(0.5, -0.08622),
		Vector2.new(0.30317, -0.37475),
		Vector2.new(-0.01733, -0.46412),
	},
	["rbxassetid://99286600170043"] = {
		Vector2.new(-0.12581, -0.5),
		Vector2.new(-0.38939, -0.21227),
		Vector2.new(-0.49641, -0.09187),
		Vector2.new(-0.5, 0.2473),
		Vector2.new(-0.28813, 0.49013),
		Vector2.new(-0.13635, 0.49483),
		Vector2.new(0.23205, 0.5),
		Vector2.new(0.49564, 0.21227),
		Vector2.new(0.5, -0.1998),
		Vector2.new(0.24259, -0.49483),
	},
}
local function logBottom(p: MeshPart): number
	local bottom = math.huge
	for _, v in profiles[p.MeshId] do
		local world = p.CFrame:PointToWorldSpace(Vector3.new(p.Size.X * v.X, 0, p.Size.Z * v.Y))
		bottom = math.min(bottom, world.Y)
	end
	return bottom
end

local function woodpile(
	id: number,
	site: { number },
	group: Instance,
	first: MeshPart,
	second: MeshPart,
	stump: MeshPart,
	query: RaycastParams
): number
	local height = support(query, Vector3.new(site[1], 0, site[2])).Position.Y
	local b = CFrame.new(site[1], height, site[2]) * CFrame.Angles(0, math.rad(site[3]), 0)
	local m = create(group, "Поленница", id)
	m:SetAttribute("GroundDatum", height)
	local logs = 0
	for tier = 0, 2 do
		for j = 1, 4 - tier do
			local side = (j - (5 - tier) / 2) * 0.765 - 0.8
			local dia = 0.77 + 0.024 * math.sin(j * 4.1 + id)
			local y = dia * 0.5 + tier * 0.63
			local p = if (j + tier + id) % 2 == 0 then first else second
			local length = 3.35 + 0.34 * math.sin(j * 2 + tier + id)
			local frame = b
				* CFrame.new(0.16 * math.sin(2.1 * (j + tier)), y, side)
				* CFrame.Angles(
					0,
					math.rad(2.2 * math.sin(j + id)),
					math.rad(if j % 2 == 0 then 90 else -90)
				)
				* CFrame.Angles(0, math.rad(j * 57 + id * 23), 0)
			local piece = copy(p, m, "Полено", Vector3.new(dia, length, dia), frame)
			if tier == 0 then
				local ground = support(query, piece.Position).Position.Y
				piece.CFrame += up * (ground + 0.005 - logBottom(piece))
			end
			piece.CanCollide = true
			logs += 1
		end
	end
	-- This separate photographic scan supplies real bark and the textured cut
	-- of the chopping block. Its local ground is sampled independently.
	local s = b:PointToWorldSpace(Vector3.new(0, 0, 2.22))
	local base = support(query, s).Position.Y
	local block = copy(
		stump,
		m,
		"Колодка",
		Vector3.new(1.82, 1.32, 1.99),
		CFrame.new(s.X, base + 0.66, s.Z) * b.Rotation * CFrame.Angles(0, math.rad(id * 43), 0)
	)
	block.CanCollide = true
	return logs
end

-- Four glazing lights enclosing the sides of each low frame, with a vent below
-- the raised roof sash. The vegetable rosettes retain the original leaf meshes.
function Garden.refine(city: Instance, palette: Instance): any
	local rs = game:GetService("RunService")
	assert(rs:IsStudio() and not rs:IsRunning(), "Требуется Edit")
	local group = assert(
		assert(city:FindFirstChild("EnvironmentFixes")):FindFirstChild(
			"Дачное хозяйство"
		)
	)
	if group:GetAttribute("GlazingRevision") == 2 then
		return { installed = true }
	end
	local pane = source(
		assert(palette:FindFirstChild("Buildings")),
		"Night_site_cabin",
		"F_20_00",
		"80960805573496"
	)
	local leaves = source(
		assert(palette:FindFirstChild("Interior")),
		"potted_plant_02",
		"potted_plant_02_leaves",
		"118575025176589"
	)
	local sorrel = source(
		assert(palette:FindFirstChild("Street")),
		"shrub_sorrel_01",
		"shrub_sorrel_01_a",
		"121090629096995"
	)
	local q = profile(city)
	local planned = {}
	for i, s in beds do
		local target = assert(group:FindFirstChild(string.format("Парник %02d", i)))
		local holder = Instance.new("Model")
		local floor = support(q, Vector3.new(s[1], 0, s[2])).Position.Y
		local b = CFrame.new(s[1], floor, s[2]) * CFrame.Angles(0, math.rad(s[3]), 0)
		for _, side in { -1, 1 } do
			for _, long in { true, false } do
				local width = if long then 7.23 else 6.6
				local pos = if long
					then Vector3.new(3.37 * side, 0.76, 0)
					else Vector3.new(0, 0.76, 3.68 * side)
				local axis = if long then Vector3.zAxis else Vector3.xAxis
				-- Source F_20_00 is a horizontal thin pane: local Y is its normal.
				local cross = (-up):Cross(axis)
				local cf = b * CFrame.fromMatrix(pos, axis, cross, -up)
				local wall = copy(
					pane,
					holder,
					"Боковое стекло",
					Vector3.new(width, 0.045, 1.35),
					cf
				)
				wall.Material, wall.Color = Enum.Material.Glass, Color3.fromRGB(110, 180, 139)
				wall.Transparency, wall.Reflectance, wall.CastShadow = 0.7, 0, false
			end
		end
		for j, v in { { -1.6, -2.05 }, { 1.5, -1.8 }, { 0, 0.05 }, { -1.55, 2.06 }, { 1.6, 1.95 } } do
			local plant = if j == 2 or j == 4 then sorrel else leaves
			local h = if plant == sorrel then 1.14 else 1.35
			local p = b:PointToWorldSpace(Vector3.new(v[1], 0, v[2]))
			local ground = support(q, p)
			assert(
				ground.Instance.Name == "Vegetables",
				"Рассада вышла за пределы грядки"
			)
			local leaf = copy(
				plant,
				holder,
				"Рассада",
				Vector3.new(2.0, h, 1.8),
				CFrame.new(p.X, ground.Position.Y + h * 0.5, p.Z)
					* b.Rotation
					* CFrame.Angles(0, math.rad(j * 52 + i * 23), 0)
			)
			leaf:SetAttribute("SoilHeight", ground.Position.Y)
			leaf.Color = Color3.fromRGB(255, 255, 255)
			leaf.CastShadow = false
		end
		table.insert(planned, { target, holder })
	end
	for _, v in planned do
		local model, holder = v[1], v[2]
		for _, roof in model:GetChildren() do
			if roof:IsA("MeshPart") and roof.Name == "Стекло" then
				roof.Color, roof.Transparency, roof.Reflectance =
					Color3.fromRGB(143, 195, 158), 0.69, 0
			end
		end
		for _, o in holder:GetChildren() do
			o.Parent = model
		end
		holder:Destroy()
	end
	group:SetAttribute("GlazingRevision", 2)
	return { sidePanes = #beds * 4, visiblePlants = #beds * 5 }
end

function Garden.install(city: Instance, palette: Instance): any
	local rs = game:GetService("RunService")
	assert(
		rs:IsStudio() and not rs:IsRunning() and city == workspace:FindFirstChild("City"),
		"Нужен город в Edit"
	)
	assert(
		palette == workspace:FindFirstChild("Palette"),
		"Нужна палитра открытого плейса"
	)
	local fix = assert(city:FindFirstChild("EnvironmentFixes"))
	if fix:FindFirstChild("Дачное хозяйство") then
		local result = Garden.refine(city, palette)
		result.frameProfiles = Garden.upgradeFrameProfiles(city)
		return result
	end
	local street = assert(palette:FindFirstChild("Street"))
	local pane = source(
		assert(palette:FindFirstChild("Buildings")),
		"Night_site_cabin",
		"F_20_00",
		"80960805573496"
	)
	local pipe = source(street, "modular_pipes_plastic_01", "garden_pipe", "74350576252157")
	local pine1 = source(street, "Tree_Pine", "Trunk_7", "99286600170043")
	local pine2 = source(street, "Tree_Pine", "Trunk_8", "76701334163459")
	local stump = source(street, "tree_stump_01", "tree_stump_01", "94155119957629")
	local q = profile(city)
	local stage = Instance.new("Folder")
	stage.Name = "Дачное хозяйство"
	local out = { frames = #beds, woodpiles = #stacks, posts = 0, logs = 0 }
	local ok, why = pcall(function()
		for i, s in beds do
			out.posts += cloche(i, s, stage, pane, pipe, q)
		end
		for i, s in stacks do
			out.logs += woodpile(i, s, stage, pine1, pine2, stump, q)
		end
	end)
	if not ok then
		stage.Parent = assert(game:GetService("ServerStorage"):FindFirstChild("_archive"))
		error(why)
	end
	stage.Parent = fix
	Garden.refine(city, palette)
	return out
end

function Garden.audit(city: Instance): any
	local group = assert(
		assert(city:FindFirstChild("EnvironmentFixes")):FindFirstChild(
			"Дачное хозяйство"
		)
	)
	local q = profile(city)
	local report = {
		sidePanes = 0,
		visiblePlants = 0,
		frames = 0,
		woodpiles = 0,
		panes = 0,
		supports = 0,
		groundedLogs = 0,
		meshes = 0,
		issues = {},
	}
	for _, m in group:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local frame = m:GetAttribute("GardenDetail") == "Парник"
		local panes, posts, logs, groundLogs, blocks = 0, 0, 0, 0, 0
		for _, p in m:GetChildren() do
			local straight = p:IsA("Part")
				and p.Shape == Enum.PartType.Cylinder
				and p:GetAttribute("GardenStraightProfile") == true
			if not p:IsA("BasePart") or (not straight and not p:IsA("MeshPart")) then
				continue
			end
			if p:IsA("MeshPart") then
				report.meshes += 1
			end
			local cf, sz = p.CFrame, p.Size
			local halfY = (
				math.abs(cf.RightVector.Y) * sz.X
				+ math.abs(cf.UpVector.Y) * sz.Y
				+ math.abs(cf.LookVector.Y) * sz.Z
			) / 2
			local bottom = if p:IsA("MeshPart") and p.Name == "Полено"
				then logBottom(p)
				else p.Position.Y - halfY
			local gap = bottom - support(q, p.Position).Position.Y
			if
				not p.Anchored
				or p:GetAttribute("GardenMeshSource")
					~= (if p:IsA("MeshPart") then p.MeshId else PIPE)
			then
				table.insert(report.issues, m.Name .. "/" .. p.Name .. " источник")
			end
			if
				p.Name == "Стекло"
				and p.Material == Enum.Material.Glass
				and p.Transparency >= 0.4
				and p.Transparency < 0.8
			then
				panes += 1
			elseif
				p.Name == "Боковое стекло"
				and p.Transparency >= 0.6
				and p.Transparency < 0.8
			then
				report.sidePanes += 1
			elseif p.Name == "Рассада" then
				report.visiblePlants += 1
				if math.abs(gap) > 0.06 then
					table.insert(report.issues, m.Name .. " рассада над землёй")
				end
			elseif p.Name == "Стойка" then
				posts += 1
				if math.abs(gap) > 0.05 then
					table.insert(report.issues, m.Name .. " опора парника")
				end
			elseif p.Name == "Полено" then
				logs += 1
				if math.abs(gap) <= 0.06 then
					groundLogs += 1
				end
				if gap < -0.075 then
					table.insert(report.issues, m.Name .. " заглублённое полено")
				end
			elseif p.Name == "Колодка" then
				blocks += 1
				if math.abs(gap) > 0.05 then
					table.insert(report.issues, m.Name .. " колодка")
				end
			end
		end
		if frame then
			report.frames += 1
			if panes ~= 2 or posts ~= 4 then
				table.insert(report.issues, m.Name .. " остекление/стойки")
			end
		else
			report.woodpiles += 1
			if logs ~= 9 or blocks ~= 1 or groundLogs ~= 4 then
				table.insert(report.issues, m.Name .. " штабель")
			end
		end
		report.panes += panes
		report.supports += posts
		report.groundedLogs += groundLogs
	end
	if report.sidePanes ~= #beds * 4 or report.visiblePlants ~= #beds * 5 then
		table.insert(report.issues, "Остекление или рассада неполны")
	end
	return report
end

function Garden.archive(city: Instance): boolean
	assert(
		game:GetService("RunService"):IsStudio() and not game:GetService("RunService"):IsRunning(),
		"Требуется Edit"
	)
	local g = assert(city:FindFirstChild("EnvironmentFixes")):FindFirstChild(
		"Дачное хозяйство"
	)
	if not g then
		return false
	end
	g.Name = "GardensBeforeReview_" .. os.time()
	g.Parent = assert(game:GetService("ServerStorage"):FindFirstChild("_archive"))
	return true
end
return Garden
