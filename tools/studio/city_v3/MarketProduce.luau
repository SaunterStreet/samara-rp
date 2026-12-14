--!strict
-- Fit goods to the three existing palette counters. Intended for Edit after Shopfronts.install.
local MarketProduce = {}
local UP = Vector3.yAxis
local displayName = "ProduceDisplay"

local offerings = {
	{
		name = "Яблоки",
		x = -3.04,
		turn = 2.5,
		width = 1.03,
		columns = 4,
		size = Vector3.new(0.175, 0.163, 0.173),
		colors = {
			Color3.fromRGB(170, 55, 44),
			Color3.fromRGB(205, 82, 57),
			Color3.fromRGB(190, 70, 43),
		},
	},
	{
		name = "Огурцы",
		x = -0.06,
		turn = -3,
		width = 0.96,
		columns = 3,
		size = Vector3.new(0.255, 0.091, 0.106),
		colors = {
			Color3.fromRGB(69, 105, 49),
			Color3.fromRGB(84, 116, 62),
			Color3.fromRGB(93, 119, 68),
		},
	},
	{
		name = "Груши",
		x = 3.03,
		turn = -1.5,
		width = 1.01,
		columns = 4,
		size = Vector3.new(0.160, 0.191, 0.159),
		colors = {
			Color3.fromRGB(174, 153, 64),
			Color3.fromRGB(184, 162, 69),
			Color3.fromRGB(162, 146, 64),
		},
	},
}

local function solid(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	material: Enum.Material,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Blender FBX measured in metres. Prop spans Z=0..2.6 vertically; Studio maps
-- Blender (-X,Z,Y) to its local axes. All three horizontal counters are at
-- original height .79125756 with depth -.779499..-.108430. Details is the
-- central top. Use its native face to verify the imported transform.
function MarketProduce.survey(city: Instance): any
	local group = assert(
		city:FindFirstChild("StreetRetail"),
		"Требуются городские торговые точки"
	)
	local model = group:FindFirstChild("MarketAwnings")
	assert(
		model
			and model:IsA("Model")
			and model:GetAttribute("PaletteSource") == "Night_market_side_stalls",
		"Искомые три рыночных тента отсутствуют"
	)
	local body = model:FindFirstChild("Prop", true)
	local middle = model:FindFirstChild("Details", true)
	assert(
		body and body:IsA("MeshPart") and middle and middle:IsA("MeshPart"),
		"Модель прилавков изменилась"
	)
	local cf = body.CFrame
	local units = body.Size.Y / 2.6
	local surface = (0.79125756 - 1.30) * units
	local measured = cf:PointToObjectSpace(middle.CFrame * Vector3.new(0, middle.Size.Y / 2, 0))
	assert(
		math.abs(measured.Y - surface) < 0.035
			and math.abs(measured.Z + 0.443965 * units) < 0.035
			and cf.UpVector.Y > 0.995,
		"Верх прилавка расходится с замером FBX"
	)
	local old = model:FindFirstChild(displayName)
	if old then
		assert(
			old:GetAttribute("MarketDisplayVersion") == 1,
			"Конфликт имени ProduceDisplay"
		)
		return { model = model, done = true }
	end
	local base = cf.Y - body.Size.Y / 2
	-- This footprint is inside the 1.35-stud clear strip surveyed when placing the awnings.
	local center = cf * Vector3.new(0, 0, -0.16)
	local size = Vector3.new(body.Size.X + 1.55, 0.26, body.Size.Z + 1.72)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local roads = assert(city:FindFirstChild("Roads"), "Нет геометрии дорог")
	params.FilterDescendantsInstances = { workspace.Terrain, roads }
	local maxGround = -math.huge
	local nx, nz = math.ceil(size.X / 1.25), math.ceil(size.Z / 1.25)
	for ix = 0, nx do
		for iz = 0, nz do
			local offset = cf:VectorToWorldSpace(
				Vector3.new((ix / nx - 0.5) * size.X, 0, (iz / nz - 0.5) * size.Z)
			)
			local h = workspace:Raycast(center + offset + UP * 10, -UP * 24, params)
			assert(
				h and h.Instance == workspace.Terrain and h.Material ~= Enum.Material.Water,
				"Площадка вышла на дорогу, тротуар или воду"
			)
			maxGround = math.max(maxGround, h.Position.Y)
		end
	end
	local lift = math.max(base + 0.15, maxGround + 0.18) - base
	assert(lift <= 0.60, "У прилавков изменился уровень земли")
	-- Extend down to the original ground while keeping just one exposed top.
	local thickness = lift + 0.10
	return {
		model = model,
		done = false,
		frame = cf + UP * lift,
		units = units,
		counter = surface,
		lift = lift,
		samples = (nx + 1) * (nz + 1),
		pad = CFrame.new(center.X, base + lift - thickness / 2, center.Z) * cf.Rotation,
		padSize = Vector3.new(size.X, thickness, size.Z),
	}
end

local function fillTray(parent: Instance, cfg: any, cf: CFrame, unit: number, rng: Random)
	local tray = Instance.new("Folder")
	tray.Name = cfg.name
	local function board(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		color: Color3
	)
		solid(
			tray,
			name,
			cf * CFrame.new(Vector3.new(x, y, z) * unit),
			Vector3.new(w, h, d) * unit,
			Enum.Material.Wood,
			color
		)
	end
	local width, depth, wall, base, height = cfg.width, 0.48, 0.032, 0.028, 0.10
	local light, dark = Color3.fromRGB(159, 127, 81), Color3.fromRGB(126, 97, 62)
	board("Дно", 0, base / 2, 0, width, base, depth, dark)
	for _, sign in { -1, 1 } do
		board(
			"Продольный борт",
			0,
			base + height / 2,
			sign * (depth - wall) / 2,
			width,
			height,
			wall,
			light
		)
		board(
			"Поперечный борт",
			sign * (width - wall) / 2,
			base + height / 2,
			0,
			wall,
			height,
			depth - 2 * wall,
			light
		)
	end
	for row = 1, 2 do
		for col = 1, cfg.columns do
			local size = cfg.size * rng:NextNumber(0.93, 1.05)
			local x = (col - (cfg.columns + 1) / 2) * (width - 0.12) / cfg.columns
				+ rng:NextNumber(-0.010, 0.010)
			local z = (row - 1.5) * 0.195 + rng:NextNumber(-0.006, 0.006)
			local pose = cf
				* CFrame.new(Vector3.new(x, base + size.Y * 0.5 - 0.003, z) * unit)
				* CFrame.Angles(0, rng:NextNumber(-0.13, 0.13), 0)
			local fruit = solid(
				tray,
				"Плод",
				pose,
				size * unit,
				Enum.Material.SmoothPlastic,
				cfg.colors[rng:NextInteger(1, #cfg.colors)]
			)
			fruit.Shape = Enum.PartType.Ball
		end
	end
	tray.Parent = parent
end

function MarketProduce.install(city: Instance): string
	assert(not game:GetService("RunService"):IsRunning(), "Требуется Edit")
	local plan = MarketProduce.survey(city)
	if plan.done then
		return "Витрины и площадка уже установлены"
	end
	local model = plan.model :: Model
	local folder = Instance.new("Folder")
	folder.Name = displayName
	folder:SetAttribute("MarketDisplayVersion", 1)
	local pad = solid(
		folder,
		"Бетонная площадка",
		plan.pad,
		plan.padSize,
		Enum.Material.Concrete,
		Color3.fromRGB(151, 144, 127)
	)
	pad.CanCollide, pad.CanQuery = true, true
	local rng = Random.new(263)
	for _, cfg in offerings do
		local cf = plan.frame
			* CFrame.new(cfg.x * plan.units, plan.counter, -0.443965 * plan.units)
			* CFrame.Angles(0, math.rad(cfg.turn), 0)
		fillTray(folder, cfg, cf, plan.units, rng)
	end
	-- Seat the original awnings on their finished surface. Build and validate the
	-- complete detached display before moving the existing model once.
	model:PivotTo(model:GetPivot() + UP * plan.lift)
	folder.Parent = model
	return string.format(
		"Три лотка, 22 плода, 1 площадка; подъём тентов %.3f stud, проверено точек покрытия %d",
		plan.lift,
		plan.samples
	)
end
return MarketProduce
