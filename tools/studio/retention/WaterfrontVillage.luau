--!strict
-- Edit-only. Banks and parcel entrances are measured in the current hand-built city.
local Module = {}
local ServerStorage = game:GetService("ServerStorage")
local V, F, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local M = Enum.Material
local revision = "retention-waterfront-2"
local wood, rail, cream = rgb(146, 104, 68), rgb(66, 82, 77), rgb(236, 222, 188)
local paint = { rgb(46, 116, 119), rgb(187, 82, 60), rgb(211, 163, 74), rgb(92, 125, 145) }
local garden = { rgb(80, 106, 52), rgb(123, 146, 67), rgb(70, 106, 65) }
local function group(p: Instance?, name: string): Model
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode, m.Parent = name, Enum.ModelStreamingMode.Atomic, p
	return m
end
local function folder(p: Instance?, name: string): Folder
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, p
	return f
end
local function part(
	p: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
): Part
	local b = Instance.new("Part")
	b.Name, b.Anchored, b.Size, b.CFrame = name, true, size, cf
	b.TopSurface, b.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	b.CanCollide, b.CanTouch, b.CanQuery = solid == true, false, solid == true
	b.Material, b.Color, b.Parent = mat, color, p
	return b
end
local function cylinder(
	p: Instance,
	n: string,
	cf: CFrame,
	length: number,
	radius: number,
	col: Color3,
	mat: Enum.Material,
	solid: boolean?
): Part
	local a = part(p, n, cf, V(length, radius * 2, radius * 2), col, mat, solid)
	a.Shape = Enum.PartType.Cylinder
	return a
end
local function disc(
	p: Instance,
	n: string,
	cf: CFrame,
	h: number,
	radius: number,
	col: Color3,
	mat: Enum.Material,
	solid: boolean?
): Part
	return cylinder(p, n, cf * CFrame.Angles(0, 0, math.pi / 2), h, radius, col, mat, solid)
end
local function stick(
	p: Instance,
	n: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	col: Color3,
	mat: Enum.Material,
	solid: boolean?
)
	local d = b - a
	return part(p, n, CFrame.lookAt((a + b) / 2, b), V(w, h, d.Magnitude), col, mat, solid)
end
local function look(at: Vector3, target: Vector3): CFrame
	return CFrame.lookAt(at, V(target.X, at.Y, target.Z))
end
local function lettering(board: BasePart, ru: string)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local ui = Instance.new("SurfaceGui")
		ui.Face, ui.SizingMode, ui.PixelsPerStud, ui.MaxDistance, ui.Parent =
			face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 42, 105, board
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size, text.Position = UDim2.fromScale(0.93, 0.81), UDim2.fromScale(0.035, 0.095)
		text.Text, text.TextScaled, text.Font, text.TextColor3, text.Parent =
			ru, true, Enum.Font.GothamBold, cream, ui
	end
end
local function textBoard(p: Instance, cf: CFrame, ru: string, color: Color3, w: number)
	lettering(part(p, "Панель", cf, V(w, 2.15, 0.28), color, M.Metal), ru)
end
local terrainRay = RaycastParams.new()
terrainRay.FilterType = Enum.RaycastFilterType.Include
terrainRay.FilterDescendantsInstances = { workspace.Terrain }
local function ground(x: number, z: number): (Vector3, Enum.Material)
	local hit = workspace:Raycast(V(x, 100, z), V(0, -240, 0), terrainRay)
	assert(hit, ("Нет поверхности у %.1f, %.1f"):format(x, z))
	return hit.Position, hit.Material
end
local function pad(x: number, z: number, angle: number?): CFrame
	local spot = ground(x, z)
	return F(spot) * CFrame.Angles(0, math.rad(angle or 0), 0)
end
local function shore(x: number): (number, number)
	for z = -1250, -1460, -2 do
		local at, mat = ground(x, z)
		if mat == M.Water then
			return z, at.Y
		end
	end
	error("Нет Волги у X=" .. tostring(x))
end
local function anchor(p: Instance, name: string, at: Vector3, target: Vector3)
	local a = part(p, name, look(at, target), V(0.12, 0.12, 0.12), cream, M.SmoothPlastic)
	a.Transparency, a.CastShadow = 1, false
end
local function towardsFront(at: Vector3, towards: Vector3): CFrame
	return look(at, towards) * CFrame.Angles(0, math.pi, 0)
end

-- Approved neutral replacements from the project's native moderation audit.
local blockedPart: { [string]: { [string]: boolean } } = {
	["Center_Cafe_Terrace"] = { ["F_13_00"] = true },
	["Night_kiosk_90s"] = { ["F_05_00"] = true, ["Polish_AO_Body"] = true },
}
local blockedId: { [string]: boolean } = {}
for _, id in
	string.split(
		"10004726328,10074944662,101434127760705,10162552840,10194189761,104289988871015,105470713455528,10758993300,109213927881174,10960839643,10960840233,10965814243,10965815273,111165660344571,111553019977007,11237710462,11237710875,11237711165,11237712353,112418195647892,11245141539,11245141938,11245142062,112711833246129,11378933379,11378933765,11386255319,11386255494,11386255772,11386258077,11403922859,11403923027,11727527418,11727539096,11727542589,11727676624,11727981705,11728065120,11728169645,11728247727,11728268807,117594388242446,122100631345211,122505695806765,124236292247798,12717014985,12717646857,12726765489,12732719564,12734595822,127765386820995,1317192581,1317194176,1317194555,1317205318,131828377427373,1325135253,1325138385,1325142273,1325142979,1325155058,1325160056,132786612581533,1328351154,132957214903714,134670547043641,134737533304816,137163181595173,138026983897112,150335574,150335585,150335610,150335620,150335642,1681318160,1681493169,1681494051,1681725351,1681726062,1681727824,1681730518,1682233385,1686407449,1686409238,1686411172,1686411616,1692880895,1692902149,18484846264,18718124981,1951469780,2053975896,25629094,3670737337,382538058,382538502,398633582,398633811,398634294,398634485,398635080,398635336,459662932,46348581,498788336,5226181919,5350235863,5350236126,5350236341,5350236543,55134553,5889081914,5889083035,5889083720,5889084420,5889085069,5889085605,5889086046,5889086531,6036407445,608305444,6436800888,6436808057,6436811743,6436827153,6436828849,6436829509,6436831284,6436833433,71299851814498,7485158026,80760761751822,81040721398594,8378675659,8540703326,8540754425,8540800161,8540801649,86235244587164,86763118066393,873450980,873451154,873452038,88953747426042,91047411695637,9305266639,9315036917,9361747171,93811692729444,9439723492,9439723674,9439723788,9439728758,9483467199,9588490178,9597001567,96065600,9611883673,9611912762,9611921892,96465786817641,96630595986790,9992991029,9994913917",
		","
	)
do
	blockedId[id] = true
end
local function makePalette(palette: Instance)
	local sources: { [string]: Model } = {}
	local cached: { [string]: Model } = {}
	for _, root in { palette, ServerStorage:FindFirstChild("Palette") } do
		if root then
			for _, v in root:GetDescendants() do
				if v:IsA("Model") and not sources[v.Name] then
					sources[v.Name] = v
				end
			end
		end
	end
	local function template(name: string): Model
		if cached[name] then
			return cached[name]
		end
		local src = sources[name]
		assert(src, "Не найден донор палитры " .. name)
		local m = src:Clone()
		for _, p in m:GetDescendants() do
			if
				p:IsA("BaseScript")
				or p:IsA("ModuleScript")
				or p:IsA("ProximityPrompt")
				or p:IsA("ClickDetector")
				or p:IsA("SurfaceGui")
				or p:IsA("BillboardGui")
			then
				p:Destroy()
			elseif name == "Tree_Apple" and p:IsA("MeshPart") and p.Name:match("^Apple_%d+_") then
				-- The source contains seventeen separate tiny fruit meshes. Only four pieces
				-- of fruit are discernible beside a one-storey house at avatar height.
				local slot = tonumber(p.Name:match("^Apple_(%d+)_")) or 0
				if slot % 5 == 0 then
					local apple =
						part(m, "Яблоко", p.CFrame, p.Size, rgb(171, 90, 63), M.SmoothPlastic)
					apple.Shape = Enum.PartType.Ball
				end
				p:Destroy()
			elseif p:IsA("BasePart") then
				p.Anchored, p.CanTouch = true, false
				if p:IsA("Seat") or p:IsA("VehicleSeat") then
					p.Disabled = true
				end
				if p:IsA("MeshPart") then
					local bad = (blockedPart[name] or {})[p.Name]
						or blockedId[string.match(p.TextureID, "%d+") or ""]
					if bad then
						p.TextureID = ""
					end
					for _, layer in p:GetChildren() do
						if layer:IsA("SurfaceAppearance") then
							if bad or blockedId[string.match(layer.ColorMap, "%d+") or ""] then
								layer:Destroy()
							elseif layer.ColorMap ~= "" then
								p.TextureID = ""
							end
						elseif
							layer:IsA("Decal")
							and (bad or blockedId[string.match(layer.Texture, "%d+") or ""])
						then
							layer:Destroy()
						end
					end
				end
			end
		end
		cached[name] = m
		return m
	end
	local function place(
		p: Instance,
		name: string,
		cf: CFrame,
		scale: number?,
		label: string?
	): (Model, Vector3)
		local m = template(name):Clone()
		if scale and scale ~= 1 then
			m:ScaleTo(m:GetScale() * scale)
		end
		local b, s = m:GetBoundingBox()
		m:PivotTo(cf * F(0, s.Y / 2, 0) * b:ToObjectSpace(m:GetPivot()))
		m.Name, m.ModelStreamingMode = label or name, Enum.ModelStreamingMode.Atomic
		m:SetAttribute("PaletteSource", name)
		m.Parent = p
		return m, s
	end
	return { place = place, template = template }
end

local function lounger(p: Instance, cf: CFrame, col: Color3)
	local m = group(p, "Шезлонг")
	for _, x in { -1.13, 1.13 } do
		stick(m, "Лыжа", cf * V(x, 0.12, -2.8), cf * V(x, 0.12, 2.55), 0.24, 0.24, wood, M.Wood)
		for _, z in { -1.9, 1.65 } do
			stick(
				m,
				"Складная опора",
				cf * V(x, 0.12, z - 0.5),
				cf * V(x, 1, z + 0.4),
				0.19,
				0.19,
				wood,
				M.Wood
			)
		end
		stick(m, "Каркас", cf * V(x, 1, -2.75), cf * V(x, 1, 1.0), 0.17, 0.2, wood, M.Wood)
		stick(m, "Спинка", cf * V(x, 1, 1), cf * V(x, 2.7, 2.7), 0.17, 0.22, wood, M.Wood)
	end
	for i = 1, 3 do
		local x = (i - 2) * 0.7
		local c = if i == 2 then cream else col
		part(m, "Полотно", cf * F(x, 1, -0.86), V(0.7, 0.13, 3.72), c, M.Fabric)
		stick(
			m,
			"Откидное полотно",
			cf * V(x, 1.02, 0.99),
			cf * V(x, 2.71, 2.68),
			0.7,
			0.13,
			c,
			M.Fabric
		)
	end
end
local function shade(p: Instance, cf: CFrame, col: Color3)
	local m = group(p, "Пляжный зонт")
	disc(m, "Втулка", cf * F(0, 0.26, 0), 0.52, 0.78, cream, M.Concrete)
	disc(m, "Стойка", cf * F(0, 3.7, 0), 7.4, 0.12, wood, M.Wood)
	-- Two steepnesses form an eight-sided canopy with separate sewn gores.
	for i = 1, 8 do
		local f = cf * CFrame.Angles(0, i * math.pi / 4, 0)
		local q = part(
			m,
			"Секция тента",
			f * F(0, 7.04, -1.48) * CFrame.Angles(-0.24, 0, 0),
			V(1.92, 0.16, 3.3),
			if i % 2 == 0 then col else cream,
			M.Fabric
		)
		local tip =
			part(m, "Фестон", f * F(0, 6.50, -3.03), V(2.48, 0.57, 0.19), q.Color, M.Fabric)
		tip.CastShadow = false
	end
	disc(m, "Макушка", cf * F(0, 7.52, 0), 0.38, 0.55, col, M.Fabric)
end
local function chairGroup(p: Instance, x: number, z: number, index: number)
	local c = paint[1 + (index - 1) % #paint]
	local cf = pad(x, z, if index % 2 == 0 then -12 else 16)
	shade(p, cf, c)
	for i, offset in { V(-2.8, 0, -1.1), V(3.1, 0, -2.2) } do
		local pos = cf * offset
		local h = ground(pos.X, pos.Z)
		lounger(
			p,
			F(h)
				* CFrame.Angles(0, math.rad(if i == 1 then 14 else -11) + (index % 3) * 0.1, 0)
				* CFrame.Angles(-0.129, 0, 0),
			c
		)
	end
end
local function beachCabin(p: Instance, cf: CFrame, col: Color3)
	local m = group(p, "Раздевалка")
	part(m, "Поддон", cf * F(0, 0.17, 0), V(4.8, 0.34, 4.6), wood, M.WoodPlanks, true)
	for _, x in { -2.2, 2.2 } do
		part(m, "Боковина", cf * F(x, 3.6, 0), V(0.17, 6.8, 4.35), col, M.WoodPlanks, true)
		for _, z in { -2, 2 } do
			part(m, "Стойка", cf * F(x, 3.8, z), V(0.24, 7.4, 0.24), cream, M.Wood)
		end
	end
	part(
		m,
		"Задняя стенка",
		cf * F(0, 3.6, 2.1),
		V(4.5, 6.8, 0.18),
		col,
		M.WoodPlanks,
		true
	)
	part(m, "Занавес", cf * F(-1.34, 3.65, -2.05), V(1.6, 5.9, 0.13), cream, M.Fabric)
	part(m, "Карниз", cf * F(0, 7.15, -2.05), V(4.55, 0.16, 0.16), cream, M.Metal)
	part(
		m,
		"Козырёк",
		cf * F(0, 7.5, 0) * CFrame.Angles(-0.09, 0, 0),
		V(5.2, 0.25, 5.3),
		cream,
		M.WoodPlanks
	)
end
local function rescue(p: Instance, cf: CFrame)
	local m = group(p, "Спасательный пост")
	for _, x in { -2.8, 2.8 } do
		for _, z in { -2.65, 2.65 } do
			stick(
				m,
				"Несущая стойка",
				cf * V(x * 1.13, -0.7, z * 1.13),
				cf * V(x, 8.3, z),
				0.38,
				0.38,
				cream,
				M.Wood,
				true
			)
			stick(m, "Укос", cf * V(x, 1.4, z), cf * V(-x, 6.2, z), 0.23, 0.23, wood, M.Wood)
		end
	end
	part(m, "Площадка", cf * F(0, 7.25, 0), V(6.6, 0.4, 6.5), wood, M.WoodPlanks, true)
	for _, x in { -3.05, 3.05 } do
		part(m, "Ограждение", cf * F(x, 8.35, 0), V(0.19, 1.9, 6.2), cream, M.WoodPlanks)
		for _, z in { -2.85, 2.85 } do
			part(
				m,
				"Опора навеса",
				cf * F(x, 10.3, z),
				V(0.22, 5.9, 0.22),
				cream,
				M.Wood
			)
		end
	end
	part(m, "Спинка", cf * F(0, 8.35, 3), V(6.2, 2, 0.17), cream, M.WoodPlanks)
	part(
		m,
		"Навес",
		cf * F(0, 13.25, 0) * CFrame.Angles(0.08, 0, 0),
		V(7.95, 0.25, 8.1),
		paint[2],
		M.Metal
	)
	for _, x in { -1, 1 } do
		stick(
			m,
			"Тетива",
			cf * V(x, 0.1, -6.4),
			cf * V(x, 7.56, -2.95),
			0.19,
			0.2,
			wood,
			M.Wood
		)
	end
	for i = 1, 8 do
		part(
			m,
			"Ступень",
			cf * F(0, 0.9 * i, -6.4 + 0.412 * i),
			V(2.35, 0.22, 0.58),
			cream,
			M.Wood,
			true
		)
	end
	part(
		m,
		"Аптечный шкаф",
		cf * F(3.22, 8.4, -0.4),
		V(0.33, 1.85, 1.65),
		paint[2],
		M.Metal
	)
	-- A painted ring reads from the promenade and identifies the rescue post from the shore.
	local ring = cf * F(0, 8.4, 3.24)
	for i = 0, 11 do
		local a, b = math.pi * i / 6, math.pi * (i + 1) / 6
		stick(
			m,
			"Спасательный круг",
			ring * V(1.04 * math.cos(a), 1.04 * math.sin(a), 0),
			ring * V(1.04 * math.cos(b), 1.04 * math.sin(b), 0),
			0.4,
			0.4,
			if math.floor(i / 2) % 2 == 0 then paint[2] else cream,
			M.SmoothPlastic
		)
	end
end
local function boat(p: Instance, cf: CFrame, col: Color3)
	local m = group(p, "Вёсельная лодка")
	part(m, "Днище", cf * F(0, 0.14, 0.25), V(3.1, 0.45, 9.1), wood, M.WoodPlanks, true)
	for _, x in { -1, 1 } do
		stick(
			m,
			"Планширь",
			cf * V(x * 0.32, 0.95, -5.85),
			cf * V(x * 1.98, 0.83, -2.9),
			0.26,
			0.54,
			cream,
			M.Wood
		)
		stick(
			m,
			"Обшивка носа",
			cf * V(x * 0.21, 0.45, -5.8),
			cf * V(x * 1.79, 0.43, -2.8),
			0.35,
			0.82,
			col,
			M.Wood
		)
		stick(
			m,
			"Борт",
			cf * V(x * 1.83, 0.52, -2.85),
			cf * V(x * 1.65, 0.52, 4.83),
			0.37,
			1.04,
			col,
			M.Wood,
			true
		)
		stick(
			m,
			"Окантовка",
			cf * V(x * 1.92, 1.03, -2.85),
			cf * V(x * 1.72, 1.03, 4.83),
			0.26,
			0.16,
			cream,
			M.Wood
		)
	end
	part(m, "Транец", cf * F(0, 0.58, 4.7), V(3.4, 1.02, 0.28), col, M.Wood)
	for _, z in { -1.8, 1.62 } do
		part(m, "Банка", cf * F(0, 0.90, z), V(3.45, 0.24, 0.8), wood, M.Wood)
	end
	stick(
		m,
		"Весло",
		cf * V(-1.1, 1.12, -2.8),
		cf * V(0.85, 1.18, 3.7),
		0.13,
		0.16,
		cream,
		M.Wood
	)
	stick(
		m,
		"Лопасть",
		cf * V(0.61, 1.18, 2.95),
		cf * V(1.05, 1.18, 4.28),
		0.45,
		0.14,
		wood,
		M.Wood
	)
end
local function pier(p: Instance, anchors: Instance, x: number)
	local z, water = shore(x)
	local start = ground(x, z + 25)
	local endz = z - 42
	local deck = water + 2.48
	local m = group(p, "Деревянная пристань")
	stick(
		m,
		"Сходни",
		start + V(0, 0.16, 0),
		V(x, deck, z + 8),
		7.6,
		0.35,
		wood,
		M.WoodPlanks,
		true
	)
	part(m, "Настил", F(x, deck, endz + 25), V(7.6, 0.46, 50), wood, M.WoodPlanks, true)
	part(
		m,
		"Причальная площадка",
		F(x, deck, endz - 3.75),
		V(14.5, 0.46, 7.5),
		wood,
		M.WoodPlanks,
		true
	)
	for i = 0, 5 do
		local pz = endz + i * 9
		for _, side in { -1, 1 } do
			disc(m, "Свая", F(x + side * 3.3, water - 2.2, pz), 9.4, 0.44, rail, M.Wood)
			if side == -1 and i % 2 == 0 then
				disc(m, "Кнехт", F(x - 3.3, deck + 0.7, pz), 1.6, 0.36, rail, M.Metal)
			end
		end
	end
	boat(m, F(x + 6.6, water + 0.08, endz + 3) * CFrame.Angles(0, 0.1, 0), paint[1])
	boat(m, F(x - 7.4, water + 0.08, endz + 20) * CFrame.Angles(0, -0.16, 0), paint[2])
	anchor(anchors, "RiverFishing", V(x + 3.2, deck + 0.23, endz - 4.1), V(x + 6, deck, endz - 25))
end
local walk = {
	{ 1090, -1280 },
	{ 1330, -1290 },
	{ 1520, -1260 },
	{ 1750, -1222 },
	{ 1930, -1200 },
	{
		2190,
		-1195,
	},
	{
		2375,
		-1180,
	},
}
local function pathZ(x: number): number
	for i = 2, #walk do
		local a, b = walk[i - 1], walk[i]
		if x <= b[1] then
			return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
		end
	end
	return walk[#walk][2]
end
local function bikeIcon(p: Instance, cf: CFrame)
	for _, offset in { -1.05, 1.05 } do
		for i = 0, 7 do
			local a, b = math.pi * i / 4, math.pi * (i + 1) / 4
			stick(
				p,
				"Пиктограмма велосипеда",
				cf * V(0.68 * math.sin(a), 0, offset + 0.68 * math.cos(a)),
				cf * V(0.68 * math.sin(b), 0, offset + 0.68 * math.cos(b)),
				0.11,
				0.045,
				cream,
				M.SmoothPlastic
			)
		end
	end
	for _, line in
		{
			{ 0, -1.05, 0.54, -0.46 },
			{ 0.54, -0.46, 0, 0.48 },
			{ 0, 0.48, 0, -1.05 },
			{
				0,
				0.48,
				0.60,
				0.88,
			},
			{
				0.60,
				0.88,
				0,
				1.05,
			},
		}
	do
		stick(
			p,
			"Рама",
			cf * V(line[1], 0, line[2]),
			cf * V(line[3], 0, line[4]),
			0.11,
			0.045,
			cream,
			M.SmoothPlastic
		)
	end
end
local function waterfront(stage: Folder, anchors: Folder, assets: any)
	local district = folder(stage, "Набережная")
	local nextX = 1180
	-- Match the existing path's vertices. The new strip is outside its 10-stud surface.
	for _, endX in { 1330, 1520, 1750, 1930, 2080 } do
		for x = nextX, endX - 1, 36 do
			local xx = math.min(x + 36, endX)
			local a, b = ground(x, pathZ(x) - 12.6), ground(xx, pathZ(xx) - 12.6)
			local strip = stick(
				district,
				"Велодорожка",
				a + V(0, 0.1, 0),
				b + V(0, 0.1, 0),
				5.9,
				0.2,
				rgb(146, 93, 74),
				M.Asphalt,
				true
			)
			if math.abs((x - 1180) % 175) < 19 then
				bikeIcon(district, strip.CFrame * F(0, 0.134, 0))
			end
		end
		nextX = endX
	end
	for i, x in { 1207, 1288, 1382, 1471, 1567, 1664, 1839, 1920, 2038 } do
		assets.place(
			district,
			"street_lamp_01",
			pad(x, pathZ(x) + 7.2, 87 + i % 3 * 3),
			1.15,
			"Фонарь променада"
		)
	end
	local cafe = group(district, "Летняя веранда")
	local cf = towardsFront(ground(1490, -1211), V(1496, 0, -1280))
	local terrace =
		assets.place(cafe, "Center_Cafe_Terrace", cf, 0.71, "Кафе с верандой")
	local board = terrace:FindFirstChild("F_13_00", true)
	assert(board and board:IsA("MeshPart"), "Не найдена панель кафе")
	board.Color, board.Material = rgb(38, 93, 93), M.Metal
	lettering(board, "Волга")
	-- Shade the existing donor's seating row. Alternating fabric is joined edge to edge.
	for i = 0, 8 do
		local col = if i % 2 == 0 then cream else rgb(77, 125, 119)
		local offset = -18.5 + i * 3
		part(
			cafe,
			"Маркиза",
			cf * F(offset, 9.1, 13.2) * CFrame.Angles(0.12, 0, 0),
			V(3, 0.14, 11.1),
			col,
			M.Fabric
		)
		part(
			cafe,
			"Ламбрекен",
			cf * F(offset, 8.19, 18.71),
			V(3, 0.53, 0.12),
			col,
			M.Fabric
		)
	end
	for _, xx in { -19.8, 6.6 } do
		part(
			cafe,
			"Опора маркизы",
			cf * F(xx, 4.32, 18.35),
			V(0.22, 8.65, 0.22),
			rail,
			M.Metal
		)
	end
	-- A second row of bistro tables sits on the lawn facing the water.
	for i, dx in { -8, 3, 13 } do
		local center = ground(1491 + dx, -1241 + (i % 2) * 2)
		local tableCf = F(center) * CFrame.Angles(0, 0.2 * i, 0)
		disc(cafe, "Столешница", tableCf * F(0, 2.55, 0), 0.23, 1.65, cream, M.Wood, true)
		disc(cafe, "Ножка", tableCf * F(0, 1.22, 0), 2.44, 0.2, rail, M.Metal)
		for j, v in { -1, 1 } do
			local c = tableCf * F(2.38 * v, 0, 0.4 * j) * CFrame.Angles(0, math.pi / 2 * v, 0)
			part(
				cafe,
				"Сиденье",
				c * F(0, 1.35, 0),
				V(1.65, 0.19, 1.6),
				paint[i],
				M.Wood,
				true
			)
			part(cafe, "Спинка", c * F(0, 2.05, 0.73), V(1.65, 1.14, 0.16), paint[i], M.Wood)
			for _, leg in { -1, 1 } do
				part(
					cafe,
					"Ножки",
					c * F(0.63 * leg, 0.68, 0.05),
					V(0.16, 1.36, 1.3),
					rail,
					M.Metal
				)
			end
		end
	end
	anchor(anchors, "CafeGuest", ground(1494, -1244.8), V(1492, 0, -1240))
	local stand = group(district, "Мороженое")
	local kcf = towardsFront(ground(1722, -1195), V(1720, 0, -1230))
	assets.place(stand, "Night_kiosk_90s", kcf, 0.85, "Киоск")
	-- Free-standing confectioner's sign with an original waffle cone silhouette.
	local sign = kcf * F(-6.4, 0, 9.5)
	disc(stand, "Ножка вывески", sign * F(0, 2.66, 0), 5.4, 0.16, rail, M.Metal)
	local cone = part(
		stand,
		"Вафельный рожок",
		sign * F(0, 5.66, 0),
		V(2.5, 2.8, 0.5),
		rgb(181, 132, 71),
		M.Wood
	)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Wedge
	mesh.Parent = cone
	for i, c in { cream, paint[2], rgb(170, 183, 131) } do
		local scoop = part(
			stand,
			"Мороженое",
			sign * F((i - 2) * 0.65, 6.86 + (if i == 2 then 0.65 else 0), 0),
			V(1.65, 1.55, 1),
			c,
			M.SmoothPlastic
		)
		scoop.Shape = Enum.PartType.Ball
	end
	anchor(anchors, "IceCreamVendor", kcf * V(2.4, 0, 10.6), kcf * V(2.4, 0, 16))
	for i, x in { 1616, 1644, 1672, 1701, 1746, 1772, 1810, 1837 } do
		local waterZ = shore(x)
		chairGroup(district, x, waterZ + (if i % 3 == 0 then 32 else 43), i)
	end
	local a = ground(1664, -1325)
	local b = ground(1667, -1324.5)
	anchor(anchors, "BeachPairA", a, b)
	anchor(anchors, "BeachPairB", b, a)
	local rescueZ = shore(1690)
	rescue(district, pad(1690, rescueZ + 46, 9))
	for i, x in { 1607, 1614, 1622 } do
		beachCabin(district, pad(x, pathZ(x) - 32.5, 6 + i * 2), paint[1 + i % 3])
	end
	pier(district, anchors, 1573)
	local play = group(district, "Детская площадка")
	assets.place(play, "Night_swings", pad(1843, -1151, 24), 1.06, "Качели")
	assets.place(play, "Night_slide_playground", pad(1856, -1159, -37), 1.17, "Горка")
	assets.place(play, "Night_carousel", pad(1831, -1164, -8), 1.22, "Карусель")
	assets.place(play, "Night_bench_wood", pad(1843, -1175, -11), 1, "Скамья")
	for i, t in
		{
			{ 1459, -1244 },
			{ 1521, -1232 },
			{ 1703, -1208 },
			{ 1829, -1178 },
			{ 1860, -1173 },
			{
				1942,
				-1190,
			},
		}
	do
		assets.place(
			district,
			"Flowerbed_Game",
			pad(t[1], t[2], i * 39),
			0.7 + (i % 3) * 0.08,
			"Клумба"
		)
	end
end

local ferry = { { 1026, -2580 }, { 920, -2645 }, { 680, -2680 }, { 518, -2652 }, { 380, -2560 } }
local function verge(x: number, z: number): Vector3
	local q = V(x, 0, z)
	local best = math.huge
	local nearest = Vector3.zero
	for i = 2, #ferry do
		local p = V(ferry[i - 1][1], 0, ferry[i - 1][2])
		local e = V(ferry[i][1], 0, ferry[i][2]) - p
		local at = p + e * math.clamp((q - p):Dot(e) / e:Dot(e), 0, 1)
		local len = (at - q).Magnitude
		if len < best then
			best, nearest = len, at
		end
	end
	return nearest
end
local function tractor(p: Instance, cf: CFrame)
	local m = group(p, "Трактор")
	local green, iron = rgb(85, 121, 98), rgb(53, 60, 57)
	part(m, "Рама", cf * F(0, 2.51, 0), V(3.3, 0.78, 7.65), iron, M.Metal)
	part(m, "Капот", cf * F(0, 3.74, -1.6), V(3.34, 2.35, 4.65), green, M.Metal)
	part(
		m,
		"Решётка радиатора",
		cf * F(0, 3.64, -4.03),
		V(2.76, 1.58, 0.12),
		iron,
		M.Metal
	)
	for k = -3, 3 do
		part(m, "Жалюзи", cf * F(k * 0.34, 3.65, -4.13), V(0.105, 1.42, 0.1), cream, M.Metal)
	end
	for _, x in { -1, 1 } do
		for i, z in { -2.75, 2.27 } do
			local r = if i == 1 then 1.41 else 2.24
			local ax = if i == 1 then 1.94 else 2.05
			local hub = cf * F(x * ax, r, z)
			local rubber = rgb(53, 52, 49)
			cylinder(m, "Покрышка", hub, 0.86, r, rubber, M.Rubber, true)
			cylinder(m, "Обод", hub * F(0.46 * x, 0, 0), 0.12, r * 0.61, cream, M.Metal)
			cylinder(m, "Ступица", hub * F(0.56 * x, 0, 0), 0.14, r * 0.25, rail, M.Metal)
			if i == 2 then
				part(
					m,
					"Крыло",
					cf * F(x * 1.98, 4.79, z),
					V(1.24, 0.24, 3.75),
					green,
					M.Metal
				)
			end
		end
		part(m, "Фара", cf * F(x * 1.3, 4.41, -4.17), V(0.55, 0.49, 0.27), cream, M.Glass)
		for _, z in { 0.85, 3.49 } do
			part(
				m,
				"Стойка кабины",
				cf * F(x * 1.53, 5.92, z),
				V(0.14, 3.74, 0.14),
				iron,
				M.Metal
			)
		end
	end
	part(m, "Крыша", cf * F(0, 7.85, 2.17), V(3.78, 0.32, 3.46), cream, M.Metal)
	local glass = part(
		m,
		"Лобовое стекло",
		cf * F(0, 6.13, 0.87),
		V(2.92, 2.47, 0.1),
		rgb(131, 162, 163),
		M.Glass
	)
	glass.Transparency = 0.64
	part(m, "Сиденье", cf * F(0, 4.14, 2.57), V(1.9, 0.47, 1.79), rgb(87, 68, 53), M.Leather)
	part(m, "Спинка", cf * F(0, 4.73, 3.29), V(1.9, 1.48, 0.29), rgb(87, 68, 53), M.Leather)
	disc(m, "Выхлоп", cf * F(-1.05, 5.72, -1.18), 3.46, 0.16, iron, M.Metal)
end

local function vegetable(p: Instance, cf: CFrame, colour: Color3)
	part(
		p,
		"Земля грядки",
		cf * F(0, 0.13, 0),
		V(3.25, 0.29, 6.8),
		rgb(91, 70, 51),
		M.Ground
	)
	for _, x in { -1.66, 1.66 } do
		part(p, "Борт грядки", cf * F(x, 0.25, 0), V(0.13, 0.47, 7), wood, M.Wood)
	end
	for i = -1, 1 do
		local plant = part(
			p,
			"Ряд зелени",
			cf * F(i * 0.94, 0.4, 0),
			V(0.58, 0.63, 5.9),
			colour,
			M.Grass
		)
		plant.Shape = Enum.PartType.Ball
	end
end
local function greenhouse(p: Instance, cf: CFrame)
	local m = group(p, "Парник")
	part(m, "Грунт", cf * F(0, 0.14, 0), V(4.2, 0.3, 6.4), rgb(90, 74, 54), M.Ground)
	for _, x in { -1, 1 } do
		local f = cf * F(1.22 * x, 1.19, 0) * CFrame.Angles(0, 0, 0.69 * x)
		local glass = part(m, "Скат", f, V(0.11, 2.94, 6.6), rgb(183, 200, 176), M.Glass)
		glass.Transparency = 0.41
		for _, z in { -3.28, 0, 3.28 } do
			part(m, "Дуга", f * F(0, 0, z), V(0.17, 3, 0.13), rail, M.Metal)
		end
		part(
			m,
			"Нижняя обвязка",
			cf * F(x * 2.13, 0.26, 0),
			V(0.24, 0.5, 6.76),
			wood,
			M.Wood
		)
	end
	part(m, "Конёк", cf * F(0, 2.49, 0), V(0.16, 0.18, 6.76), rail, M.Metal)
end
local function woodpile(p: Instance, cf: CFrame)
	for row = 0, 2 do
		for col = 1, 3 - row do
			local at = cf * F(0, 0.37 + row * 0.60, (col - (4 - row) / 2) * 0.69)
			cylinder(p, "Полено", at, 3.4 + (0.15 * col), 0.37, wood, M.Wood)
		end
	end
end
local function village(stage: Folder, anchors: Folder, assets: any, city: Instance): { any }
	local district = folder(stage, "Деревня")
	local newHouses = {}
	local records = {
		{ 993, -2660, "Night_house_wood_gable_Sand", 0.93 },
		{ 907, -2601, "Night_house_wood_porch", 1.02 },
		{ 803, -2610, "Night_house_dacha_Sage", 1.03 },
		{ 644, -2732, "Night_house_wood_forest", 0.95 },
		{ 589, -2619, "Night_house_brick", 0.92 },
		{ 535, -2710, "Night_house_wood_old", 1.05 },
		{ 497, -2583, "Night_house_wood_ornate", 0.98 },
		{ 411, -2637, "Night_house_wood_gable_Sand", 1.01 },
		{ 456, -2554, "Night_house_dacha_Sage", 0.94 },
	}
	for i, v in records do
		local at = ground(v[1], v[2])
		local edge = verge(at.X, at.Z)
		local cf = towardsFront(at, edge)
			* CFrame.Angles(0, math.rad(if i % 2 == 0 then 3 else -4), 0)
		local h, s = assets.place(district, v[3], cf, v[4], ("Дом %02d"):format(i + 3))
		h:SetAttribute("CityBuilding", true)
		local outer = edge + (at - edge).Unit * 19.1
		local door = cf * V(0, 0.1, s.Z / 2 + 0.25)
		local walkPart = stick(
			h,
			"Подход",
			V(door.X, at.Y + 0.12, door.Z),
			V(outer.X, at.Y + 0.12, outer.Z),
			4.6,
			0.23,
			rgb(161, 146, 121),
			M.Pavement,
			true
		)
		table.insert(newHouses, { model = h, cf = cf, size = s, path = walkPart })
	end
	local store = group(district, "Сельский магазин")
	local storeAt = ground(850, -2614)
	local storeCF = towardsFront(storeAt, verge(storeAt.X, storeAt.Z))
	assets.place(store, "Night_kiosk_90s", storeCF, 1.05, "Магазин Продукты")
	for _, x in { -3.5, 3.5 } do
		part(
			store,
			"Стойка входа",
			storeCF * F(x, 3.6, 11.7),
			V(0.28, 7.2, 0.28),
			rail,
			M.Metal
		)
	end
	textBoard(store, storeCF * F(0, 6.8, 11.7), "Продукты", paint[1], 10.8)
	anchor(anchors, "VillageShopper", storeCF * V(-2.3, 0, 14.7), storeCF * V(1, 0, 9))
	local busAt = ground(870, -2634)
	local busCF = towardsFront(busAt, verge(busAt.X, busAt.Z))
	assets.place(
		district,
		"Night_bus_shelter",
		busCF * CFrame.Angles(0, math.pi, 0),
		1,
		"Остановка у магазина"
	)
	local pole = busCF * F(7.3, 0, 1.9)
	disc(district, "Стойка указателя", pole * F(0, 4.1, 0), 8.2, 0.14, rail, M.Metal)
	part(
		district,
		"Знак остановки",
		pole * F(0, 7.2, 0),
		V(1.9, 2.35, 0.12),
		rgb(44, 91, 144),
		M.Metal
	)
	part(
		district,
		"Силуэт автобуса",
		pole * F(0, 7.18, 0.089),
		V(1.25, 1.5, 0.045),
		cream,
		M.SmoothPlastic
	)
	part(
		district,
		"Окно силуэта",
		pole * F(0, 7.40, 0.127),
		V(0.97, 0.53, 0.025),
		rgb(44, 91, 144),
		M.SmoothPlastic
	)
	local oldWell = city:FindFirstChild("Village")
		and (city:FindFirstChild("Village") :: Instance):FindFirstChild("Night_well_006", true)
	assert(
		oldWell and oldWell:IsA("Model"),
		"Отсутствует исходный сельский колодец"
	)
	local wellAt = oldWell:GetPivot().Position
	local guest = ground(wellAt.X - 6, wellAt.Z + 3.5)
	anchor(anchors, "VillageWell", guest, wellAt)
	local orchard = folder(district, "Роща")
	for i, site in
		{
			{ 602, -2777 },
			{ 614, -2782 },
			{ 626, -2775 },
			{ 636, -2789 },
			{ 621, -2797 },
			{ 657, -2791 },
			{ 666, -2782 },
			{ 649, -2809 },
			{ 676, -2806 },
			{ 665, -2821 },
			{ 686, -2798 },
		}
	do
		local breeds = { "Tree_Apple", "Tree_Maple", "Tree_Birch", "Tree_Spruce" }
		assets.place(
			orchard,
			breeds[(i - 1) % #breeds + 1],
			pad(site[1], site[2], i * 71),
			0.73 + (i % 5) * 0.10,
			"Дерево"
		)
	end
	local field = group(district, "Поле у деревни")
	local fieldCF = pad(558, -2808, 9)
	part(
		field,
		"Пашня",
		fieldCF * F(0, 0.1, 0),
		V(71, 0.23, 41),
		rgb(99, 75, 52),
		M.Ground,
		true
	)
	for i = -6, 6 do
		local t = fieldCF * F(i * 5.2, 0.38, if i % 2 == 0 then -0.4 else 0.8)
		part(
			field,
			"Борозда",
			t,
			V(1.5, 0.56, 36 - i % 3),
			if i % 5 == 0 then rgb(159, 148, 84) else garden[1 + i % 3],
			M.Grass
		)
	end
	tractor(field, fieldCF * F(40, 0, 8) * CFrame.Angles(0, 0.28, 0))
	return newHouses
end

-- Check the physical crossings authored in the place, including approach parts. A small
-- spatial index also protects additions while the replacement is still detached.
type Rect = { cf: CFrame, w: number, d: number }
local function overlaps(a: Rect, b: Rect): boolean
	local delta = b.cf.Position - a.cf.Position
	for _, axis in { a.cf.RightVector, a.cf.ZVector, b.cf.RightVector, b.cf.ZVector } do
		local aa = math.abs(axis:Dot(a.cf.RightVector)) * a.w
			+ math.abs(axis:Dot(a.cf.ZVector)) * a.d
		local bb = math.abs(axis:Dot(b.cf.RightVector)) * b.w
			+ math.abs(axis:Dot(b.cf.ZVector)) * b.d
		if math.abs(axis:Dot(delta)) >= aa + bb then
			return false
		end
	end
	return true
end
local function placement(city: Instance, added: { any })
	local sectors: { [string]: { Rect } } = {}
	local function cells(rect: Rect, visit: (string) -> boolean): boolean
		local c = rect.cf.Position
		local r = math.sqrt(rect.w * rect.w + rect.d * rect.d)
		for x = math.floor((c.X - r) / 40), math.floor((c.X + r) / 40) do
			for z = math.floor((c.Z - r) / 40), math.floor((c.Z + r) / 40) do
				if visit(x .. "_" .. z) then
					return true
				end
			end
		end
		return false
	end
	local function reserve(cf: CFrame, w: number, d: number)
		local rect: Rect = { cf = cf, w = w / 2, d = d / 2 }
		cells(rect, function(k)
			sectors[k] = sectors[k] or {}
			table.insert(sectors[k], rect)
			return false
		end)
	end
	local filters = OverlapParams.new()
	filters.FilterType = Enum.RaycastFilterType.Include
	filters.FilterDescendantsInstances = {
		city:FindFirstChild("Roads") :: Instance,
		city:FindFirstChild("Private") :: Instance,
		city:FindFirstChild("Village") :: Instance,
		city:FindFirstChild("Doors") :: Instance,
	}
	for _, r in added do
		reserve(r.cf, r.size.X + 0.6, r.size.Z + 0.6)
		reserve(r.path.CFrame, 6.2, r.path.Size.Z + 0.6)
	end
	-- The postcard approaches remain walkable even when their prompts are off.
	reserve(pad(798, -2736), 6.6, 7.2)
	reserve(pad(-1785, 536), 6.6, 7.2)
	local function available(cf: CFrame, w: number, d: number): boolean
		local rect: Rect = { cf = cf, w = w / 2, d = d / 2 }
		local hit = cells(rect, function(k)
			for _, other in sectors[k] or {} do
				if overlaps(rect, other) then
					return true
				end
			end
			return false
		end)
		if hit then
			return false
		end
		for _, b in workspace:GetPartBoundsInBox(cf * F(0, 1.4, 0), V(w, 2.72, d), filters) do
			if b.CanCollide or b.Name == "Подход" or b:GetAttribute("InteriorId") then
				return false
			end
		end
		return true
	end
	return { free = available, reserve = reserve }
end

local fencePaint = {
	rgb(100, 125, 111),
	rgb(138, 143, 130),
	rgb(115, 126, 142),
	rgb(169, 143, 103),
	rgb(131, 90, 76),
}
local function fencePanel(
	p: Instance,
	assets: any,
	cf: CFrame,
	w: number,
	h: number,
	style: number,
	col: Color3
)
	if style == 2 then
		part(
			p,
			"Панель профлиста",
			cf * F(0, h / 2, 0),
			V(w, h, 0.16),
			col,
			M.Metal,
			true
		)
		part(
			p,
			"Верхняя планка",
			cf * F(0, h - 0.01, 0),
			V(w, 0.105, 0.29),
			rail,
			M.Metal
		)
		for dx = -w / 3, w / 3, math.max(1.5, w / 3) do
			part(
				p,
				"Ребро профлиста",
				cf * F(dx, h / 2, 0.125),
				V(0.11, h - 0.13, 0.078),
				col,
				M.Metal
			)
		end
	else
		-- The wire donor is a kit; use only its straight wire panel, without the
		-- spare hinges and perpendicular corner samples laid on the palette.
		local src = if style == 1
			then assets.template("Night_picket_fence"):FindFirstChild("Prop", true)
			else assets
				.template("modular_chainlink_fence")
				:FindFirstChild("modular_chainlink_fence_double", true)
		assert(
			src and src:IsA("MeshPart"),
			"Не найден прямой пролёт ограды"
		)
		local q = src:Clone()
		q.Name, q.CanCollide, q.CanTouch, q.CanQuery =
			if style == 1 then "Штакетник" else "Сетка", true, false, true
		q.Size = if style == 1 then V(0.17, h, w) else V(w, h, 0.15)
		q.CFrame = cf
			* F(0, h / 2, 0)
			* (if style == 1 then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
		q.Parent = p
	end
	part(
		p,
		"Столб",
		cf * F(-w / 2 + 0.1, h * 0.51, 0),
		V(0.27, h * 1.06, 0.3),
		if style == 1 then wood else rail,
		if style == 1 then M.Wood else M.Metal,
		true
	)
end
local function fenceRun(
	p: Instance,
	assets: any,
	space: any,
	cf: CFrame,
	a: Vector3,
	b: Vector3,
	h: number,
	style: number,
	col: Color3
): number
	local v = b - a
	local n = math.max(1, math.ceil(v.Magnitude / 16))
	local count = 0
	for i = 1, n do
		local start, stop = cf * (a + v * (i - 1) / n), cf * (a + v * i / n)
		local center = (start + stop) / 2
		local actual = ground(center.X, center.Z)
		local f = look(actual, actual + (stop - start):Cross(Vector3.yAxis))
		local width = (stop - start).Magnitude
		local function placeOpen(at: CFrame, span: number): boolean
			if not space.free(at, span - 0.13, 0.55) then
				return false
			end
			fencePanel(p, assets, at, span, h, style, col)
			space.reserve(at, span - 0.13, 0.55)
			count += 1
			return true
		end
		if not placeOpen(f, width) and width > 7 then
			-- A tree, neighbouring approach or an existing post may occupy only
			-- half the frontage. Leave access clear and retain the free segment.
			for _, off in { -1, 1 } do
				placeOpen(f * F(off * width * 0.25, 0, 0), width * 0.5)
			end
		end
	end
	return count
end
local function parcel(p: Instance, r: any, index: number, space: any, assets: any): (number, number)
	local cf, sz, path = r.cf, r.size, r.path
	local lot = group(p, r.model.Name)
	lot:SetAttribute("SourceHouse", r.model:GetFullName())
	local px, pz = 0, sz.Z / 2 + 7
	if path then
		local loc = cf:PointToObjectSpace(path.Position)
		pz = math.clamp(loc.Z, sz.Z / 2 + 3.6, sz.Z / 2 + 12)
		px = loc.X
	end
	local w = sz.X / 2 + 7 + (index % 4) * 1.55
	local back = -sz.Z / 2 - 10 - (index % 5) * 1.1
	local style = (index * 7 + math.floor(index / 4)) % 3 + 1
	local col = fencePaint[(index - 1) % #fencePaint + 1]
	local h = 2.75 + (index % 5) * 0.26
	local panels = 0
	for _, edge in
		{
			{ V(-w, 0, back), V(w, 0, back) },
			{ V(-w, 0, pz), V(-w, 0, back) },
			{
				V(w, 0, back),
				V(w, 0, pz),
			},
		}
	do
		panels += fenceRun(lot, assets, space, cf, edge[1], edge[2], h, style, col)
	end
	local gap = 3.75
	local garageSide = if index % 2 == 0 then 1 else -1
	for _, side in { -1, 1 } do
		local freeEdge = px + side * gap
		local last = side * w
		local div = if side == garageSide then math.min(9, math.abs(last - freeEdge) * 0.68) else 0
		local stop = last - side * div
		panels += fenceRun(
			lot,
			assets,
			space,
			cf,
			V(freeEdge, 0, pz),
			V(stop, 0, pz),
			h,
			style,
			col
		)
		if div > 2 then
			-- Two closed drive leaves are beside the permanently open walk-through.
			local center = (last + stop) / 2
			panels += fenceRun(
				lot,
				assets,
				space,
				cf,
				V(stop, 0, pz),
				V(center - 0.09 * side, 0, pz),
				h * 0.95,
				2,
				col
			)
			panels += fenceRun(
				lot,
				assets,
				space,
				cf,
				V(center + 0.09 * side, 0, pz),
				V(last, 0, pz),
				h * 0.95,
				2,
				col
			)
		end
	end
	-- A hinged wicket stands along the entry instead of occupying the walk.
	for _, side in { -garageSide, garageSide } do
		local a = cf * V(px + side * (gap + 0.24), 0, pz - 0.24)
		local b = cf * V(px + side * (gap + 0.83), 0, pz - 3.5)
		local mid = (a + b) / 2
		local pos = ground(mid.X, mid.Z)
		local f = look(pos, pos + (b - a):Cross(Vector3.yAxis))
		if space.free(f, (b - a).Magnitude, 0.42) then
			fencePanel(lot, assets, f, (b - a).Magnitude, h * 0.84, 1, col)
			space.reserve(f, (b - a).Magnitude, 0.42)
			break
		end
	end
	local props = 0
	local function plant(wide: number, deep: number, where: { Vector3 }, build: (CFrame) -> ())
		for _, spot in where do
			local pos = cf * spot
			local at = F((ground(pos.X, pos.Z))) * cf.Rotation
			if space.free(at, wide, deep) then
				space.reserve(at, wide, deep)
				build(at)
				props += 1
				return
			end
		end
	end
	local gardens, backyards, entrances = {}, {}, {}
	for _, side in { garageSide, -garageSide } do
		for _, z in { -sz.Z * 0.27, sz.Z * 0.2 } do
			table.insert(gardens, V(side * (sz.X / 2 + 3.8), 0, z))
		end
		table.insert(entrances, V(side * (sz.X / 2 + 0.8), 0, pz - 7.6))
		for _, x in { 0.6, 0.18 } do
			table.insert(backyards, V(side * sz.X * x, 0, back + 5.1))
		end
	end
	if index % 13 == 3 then
		plant(6.4, 14.9, entrances, function(f)
			assets.place(lot, "Voz_2101", f, 0.92, "Машина у ворот")
		end)
	end
	if index % 5 == 1 then
		plant(12.1, 8.5, backyards, function(f)
			assets.place(lot, "Night_shed", f, 0.60, "Сарай")
		end)
	end
	if index % 4 == 0 then
		plant(4.6, 7, gardens, function(f)
			greenhouse(lot, f)
		end)
	else
		plant(3.6, 7.3, gardens, function(f)
			vegetable(lot, f, garden[1 + index % 3])
		end)
	end
	plant(3.9, 2.8, backyards, function(f)
		woodpile(lot, f)
	end)
	if index % 3 ~= 0 then
		plant(6.6, 5.3, backyards, function(f)
			assets.place(lot, "Tree_Apple", f, 0.67 + (index % 3) * 0.05, "Яблоня")
		end)
	end
	lot:SetAttribute("FencePanels", panels)
	lot:SetAttribute("GardenFeatures", props)
	return panels, props
end

local function authoredHouses(city: Instance, district: string, assets: any): { any }
	local zone = assert(city:FindFirstChild(district), "Нет района " .. district)
	local baked = assert(zone:FindFirstChild("CityV3"), "Нет застройки " .. district)
	local houses = {}
	for _, h in baked:GetChildren() do
		if h:IsA("Model") and h:GetAttribute("CityBuilding") == true then
			local name = h:GetAttribute("PaletteSource")
			assert(
				type(name) == "string",
				"У дома не указан источник палитры: " .. h:GetFullName()
			)
			local template = assets.template(name)
			local b, s = template:GetBoundingBox()
			local cf = h:GetPivot() * template:GetPivot():ToObjectSpace(b)
			local scale = h:GetScale() / template:GetScale()
			local pos = h:GetPivot().Position
			local terrain = ground(pos.X, pos.Z)
			local root = F(terrain) * cf.Rotation
			local approach = h:FindFirstChild("Подход", true)
			assert(
				approach and approach:IsA("BasePart"),
				"Нет подхода к " .. h:GetFullName()
			)
			table.insert(houses, { model = h, cf = root, size = s * scale, path = approach })
		end
	end
	table.sort(houses, function(a, b)
		return a.model.Name < b.model.Name
	end)
	return houses
end
local function validate(stage: Instance): any
	local anchors =
		assert(stage:FindFirstChild("SceneAnchors"), "Нет поз для жителей")
	local private = assert(stage:FindFirstChild("Частные участки"))
	local rural = assert(stage:FindFirstChild("Сельские участки"))
	local result: any = {
		revision = stage:GetAttribute("Revision"),
		privateHouses = #private:GetChildren(),
		villageHouses = #rural:GetChildren(),
		plotsWithFences = 0,
		plotsWithPlants = 0,
		fencePanels = 0,
		gardenFeatures = 0,
		anchors = {},
		sparsePlots = {},
		meshes = 0,
		parts = 0,
	}
	for _, name in
		{
			"RiverFishing",
			"IceCreamVendor",
			"CafeGuest",
			"BeachPairA",
			"BeachPairB",
			"VillageShopper",
			"VillageWell",
		}
	do
		local a = anchors:FindFirstChild(name)
		assert(a and a:IsA("BasePart"), "Нет точки " .. name)
		result.anchors[name] = { a.Position.X, a.Position.Y, a.Position.Z }
	end
	for _, plots in { private, rural } do
		for _, plot in plots:GetChildren() do
			local panels = plot:GetAttribute("FencePanels") or 0
			local flora = plot:GetAttribute("GardenFeatures") or 0
			if panels > 0 then
				result.plotsWithFences += 1
			end
			if flora > 0 then
				result.plotsWithPlants += 1
			end
			if panels < 3 or flora == 0 then
				table.insert(result.sparsePlots, plot.Name)
			end
			result.fencePanels += panels
			result.gardenFeatures += flora
		end
	end
	for _, b in stage:GetDescendants() do
		if b:IsA("BasePart") then
			result.parts += 1
		end
		if b:IsA("MeshPart") then
			result.meshes += 1
		end
	end
	return result
end
function Module.audit(city: Instance): any
	local groupRoot = assert(
		city:FindFirstChild("WaterfrontVillage"),
		"Установщик ещё не запускали"
	)
	local result = validate(groupRoot)
	local filter = OverlapParams.new()
	filter.FilterType = Enum.RaycastFilterType.Include
	filter.FilterDescendantsInstances = {
		assert(groupRoot:FindFirstChild("Частные участки")),
		assert(groupRoot:FindFirstChild("Сельские участки")),
	}
	result.approaches = 0
	result.obstructions = {}
	for _, zone in
		{
			city:FindFirstChild("Private"),
			city:FindFirstChild("Village"),
			groupRoot:FindFirstChild("Деревня"),
		}
	do
		if not zone then
			continue
		end
		local homes = zone:FindFirstChild("CityV3") or zone
		for _, house in homes:GetChildren() do
			local path = house:FindFirstChild("Подход")
			if not path or not path:IsA("BasePart") then
				continue
			end
			result.approaches += 1
			-- Sweep an avatar-width corridor above the walkway. Test only the newly
			-- installed parcel detail, so paving underfoot never counts as a wall.
			local cf = path.CFrame * F(0, 2.5, 0)
			for _, hit in
				workspace:GetPartBoundsInBox(cf, V(3.5, 4.3, math.max(1, path.Size.Z - 2)), filter)
			do
				if hit.CanCollide then
					table.insert(
						result.obstructions,
						{ house = house.Name, obstacle = hit:GetFullName() }
					)
					break
				end
			end
		end
	end
	return result
end
local function build(city: Instance, palette: Instance): (Folder, any)
	assert(
		not game:GetService("RunService"):IsRunning(),
		"Установка доступна только в Edit"
	)
	assert(city.Parent == workspace and city.Name == "City", "Нужен Workspace.City")
	local staged = folder(nil, "WaterfrontVillage")
	staged:SetAttribute("Revision", revision)
	local assets = makePalette(palette)
	local anchors = folder(staged, "SceneAnchors")
	waterfront(staged, anchors, assets)
	local extra = village(staged, anchors, assets, city)
	local space = placement(city, extra)
	local result: any
	for i, key in { "Private", "Village" } do
		local houses = authoredHouses(city, key, assets)
		local privateLots = folder(
			staged,
			if i == 1 then "Частные участки" else "Сельские участки"
		)
		if i == 2 then
			for _, r in extra do
				table.insert(houses, r)
			end
		end
		for n, r in houses do
			parcel(privateLots, r, n, space, assets)
		end
	end
	result = validate(staged)
	assert(
		result.privateHouses > 0 and result.villageHouses >= 10 and result.villageHouses <= 15,
		"Не собран жилой район"
	)
	assert(
		result.plotsWithFences == result.privateHouses + result.villageHouses,
		"Не для всех домов поместились ограды"
	)
	return staged, result
end

function Module.preview(city: Instance, palette: Instance): any
	local _, result = build(city, palette)
	return result
end

function Module.install(city: Instance, palette: Instance): any
	assert(
		not game:GetService("RunService"):IsRunning(),
		"Установка доступна только в Edit"
	)
	local previous = city:FindFirstChild("WaterfrontVillage")
	if previous and previous:GetAttribute("Revision") == revision then
		return validate(previous)
	end
	local staged, result = build(city, palette)
	if previous then
		local archive = ServerStorage:FindFirstChild("_archive")
			or folder(ServerStorage, "_archive")
		local backup = folder(archive, "WaterfrontVillage_" .. game.HttpService:GenerateGUID(false))
		previous.Parent = backup
	end
	staged.Parent = city
	return result
end
return Module
