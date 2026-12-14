--!strict
-- Decorative retail frontage for the existing hand-built map. The palette stays in place.
local Shopfronts = {}
local UP = Vector3.yAxis
local groupName = "StreetRetail"
-- Road centre, tangent and preferred verge. Adjacent sites share no footprint.
local sites = {
	{
		id = "MarketAwnings",
		source = "Night_market_side_stalls",
		x = 166,
		z = 199,
		dx = 36,
		dz = 264,
		side = 1,
		offset = 23,
		scale = 0.95,
		turn = -4,
		front = "-Z",
	},
	{
		id = "QuayKiosk",
		source = "Night_kiosk_90s",
		x = 158,
		z = -1209,
		dx = -4,
		dz = -72,
		side = -1,
		offset = 18,
		scale = 0.89,
		turn = 8,
		front = "+Z",
	},
	{
		id = "EstateNewsstand",
		source = "In_Old_Soviet_Railway_Station_Kiosk",
		x = 506,
		z = 780,
		dx = -90,
		dz = 4,
		side = 1,
		offset = 18,
		scale = 0.81,
		turn = -8,
		front = "+Z",
	},
	{
		id = "MarketPizzaBoard",
		source = "Night_billboard",
		x = 170,
		z = 226,
		dx = 36,
		dz = 264,
		side = 1,
		offset = 24,
		scale = 0.79,
		turn = 26,
		front = "-X",
		brand = "Дудо Пицца",
	},
	{
		id = "EstatePhoneBoard",
		source = "Night_billboard",
		x = 566,
		z = 718,
		dx = -56,
		dz = 210,
		side = -1,
		offset = 24,
		scale = 0.80,
		turn = -30,
		front = "-X",
		brand = "Связист",
	},
}
local function rotation(face: Vector3, side: string): CFrame
	if side == "-X" then
		return CFrame.fromMatrix(Vector3.zero, -face, UP)
	end
	local z = if side == "-Z" then -face else face
	return CFrame.fromMatrix(Vector3.zero, Vector3.new(z.Z, 0, -z.X), UP, z)
end

local function terrainAt(point: Vector3, settings: RaycastParams): number?
	local h = workspace:Raycast(point + UP * 18, -UP * 40, settings)
	if h and h.Instance == workspace.Terrain and h.Material ~= Enum.Material.Water then
		return h.Position.Y
	end
	return nil
end

local function project(cf: CFrame, half: Vector3, axis: Vector3): number
	return math.abs(cf.XVector:Dot(axis)) * half.X
		+ math.abs(cf.YVector:Dot(axis)) * half.Y
		+ math.abs(cf.ZVector:Dot(axis)) * half.Z
end

local function overlaps(cf: CFrame, half: Vector3, other: CFrame, extent: Vector3): boolean
	local delta = cf.Position - other.Position
	if math.abs(delta.Y) > half.Y + project(other, extent, UP) then
		return false
	end
	for _, axis in { cf.XVector, cf.ZVector, other.XVector:Cross(UP), other.ZVector:Cross(UP) } do
		if math.abs(delta:Dot(axis)) > project(cf, half, axis) + project(other, extent, axis) then
			return false
		end
	end
	return true
end

local function volume(
	point: Vector3,
	rot: CFrame,
	size: Vector3,
	rays: RaycastParams,
	obstacles: { any },
	portals: { Vector3 },
	reserved: { any }
): CFrame?
	local height = terrainAt(point, rays)
	if not height then
		return nil
	end
	local cf = CFrame.new(point.X, height + size.Y / 2 + 0.02, point.Z) * rot
	-- Sample the entire base, including its margin. Road wedges have large bounding
	-- boxes on bends so we intersect their actual surfaces by ray instead.
	local half = size / 2 + Vector3.new(1.35, 0, 1.35)
	local stepsX = math.ceil(half.X * 2 / 2.8)
	local stepsZ = math.ceil(half.Z * 2 / 2.8)
	for ix = 0, stepsX do
		for iz = 0, stepsZ do
			local pos = cf
				* Vector3.new((2 * ix / stepsX - 1) * half.X, 0, (2 * iz / stepsZ - 1) * half.Z)
			-- Start at local ground altitude so this also catches a raised curb.
			local y = terrainAt(Vector3.new(pos.X, height, pos.Z), rays)
			if y == nil or math.abs(y - height) > 0.38 then
				return nil
			end
		end
	end
	for _, marker in portals do
		local p = cf:PointToObjectSpace(marker)
		if math.abs(p.X) < half.X + 9 and math.abs(p.Z) < half.Z + 9 then
			return nil
		end
	end
	for _, obstacle in obstacles do
		if overlaps(cf, half, obstacle.cf, obstacle.half) then
			return nil
		end
	end
	for _, other in reserved do
		if overlaps(cf, half + Vector3.new(2, 0, 2), other.cf, other.size / 2) then
			return nil
		end
	end
	return cf
end

-- A read-only survey, also usable in Play. Nothing is cloned or inserted here.
function Shopfronts.plan(
	city: Instance,
	palette: Instance,
	siteList: { any }?,
	group: string?
): { any }
	local roads = assert(city:FindFirstChild("Roads"))
	local markers = assert(city:FindFirstChild("Markers"))
	local doors = assert(city:FindFirstChild("Doors"))
	local obstacles = {}
	local portals = {}
	for _, p in city:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		if
			p:IsDescendantOf(doors)
			or (
				p.Parent
				and ({
					Parking = true,
					Desk = true,
					Station = true,
					Stop = true,
					Spawn = true,
					Address = true,
				})[p.Parent.Name]
				and p:IsDescendantOf(markers)
			)
		then
			table.insert(portals, p.Position)
		elseif
			p:IsDescendantOf(roads)
			or p:IsDescendantOf(markers)
			or (p.Transparency >= 1 and not p.CanCollide)
			or p:FindFirstAncestor(group or groupName)
			or p:FindFirstAncestor("HandBuiltGameplay")
		then
			continue
		else
			table.insert(
				obstacles,
				{ cf = p.CFrame, half = p.Size / 2, radius = p.Size.Magnitude / 2 }
			)
		end
	end
	local rays = RaycastParams.new()
	rays.FilterType = Enum.RaycastFilterType.Include
	rays.FilterDescendantsInstances = { workspace.Terrain, roads }
	local plan = {}
	for _, cfg: any in siteList or sites do
		local source = palette:FindFirstChild(cfg.source, true)
		assert(source and source:IsA("Model"), cfg.source)
		local _, originalSize = source:GetBoundingBox()
		local size = originalSize * cfg.scale
		local center = Vector3.new(cfg.x, 0, cfg.z)
		local nearby = {}
		for _, v in obstacles do
			if (v.cf.Position - center).Magnitude < 160 + v.radius then
				table.insert(nearby, v)
			end
		end
		local along = Vector3.new(cfg.dx, 0, cfg.dz).Unit
		local edge = Vector3.new(along.Z, 0, -along.X)
		local selected: CFrame? = nil
		for _, sign in { cfg.side, -cfg.side } do
			local face = CFrame.Angles(0, math.rad(cfg.turn), 0):VectorToWorldSpace(-edge * sign)
			local rot = rotation(face, cfg.front)
			for _, shift in { 0, -12, 12, -25, 25, -40, 40, -56, 56, -74, 74 } do
				for _, extra in { 0, 5, 10, 16 } do
					local at = center + along * shift + edge * (cfg.offset + extra) * sign
					selected = volume(at, rot, size, rays, nearby, portals, plan)
					if selected then
						break
					end
				end
				if selected then
					break
				end
			end
			if selected then
				break
			end
		end
		if not selected and cfg.optional then
			continue
		end
		assert(selected, "Нет свободного места у " .. cfg.id)
		table.insert(plan, { cfg = cfg, cf = selected, size = size, source = source })
	end
	return plan
end

local function prepare(model: Model, cfg: any, filters: any)
	local blocked = filters.parts[cfg.source] or {}
	for _, p in model:GetDescendants() do
		if
			p:IsA("BaseScript")
			or p:IsA("ProximityPrompt")
			or p:IsA("SurfaceGui")
			or p:IsA("BillboardGui")
			or p:IsA("Decal")
		then
			p:Destroy()
		elseif p:IsA("BasePart") then
			p.Anchored = true
			if p:IsA("MeshPart") then
				local news = cfg.id == "EstateNewsstand"
				local neutral = cfg.brand
					or news
					or blocked[p.Name]
					or filters.ids[p.TextureID:match("%d+") or ""]
				local appearance = p:FindFirstChildOfClass("SurfaceAppearance")
				if
					appearance and (neutral or filters.ids[appearance.ColorMap:match("%d+") or ""])
				then
					appearance:Destroy()
					appearance = nil
				end
				if neutral or (appearance and appearance.ColorMap ~= "") then
					p.TextureID = ""
				end
				if cfg.brand then
					p.Color = if p.Name == "Details"
						then Color3.fromRGB(76, 84, 83)
						else Color3.fromRGB(158, 161, 151)
					p.Material = Enum.Material.Metal
				elseif news then
					-- Its old one-sheet wrap includes newspaper artwork on several faces.
					p.Material, p.Color = Enum.Material.Metal, Color3.fromRGB(179, 169, 141)
				end
			end
		end
	end
end

local function advertise(model: Model, brand: string, scale: number)
	local prop = model:FindFirstChild("Prop", true)
	assert(
		prop and prop:IsA("MeshPart"),
		"У щита отсутствует штатная лицевая конструкция"
	)
	-- Source geometry inspection: the inset printable sheet sits at Blender X=0.337m,
	-- spans Y=-2.641…2.641m and Z=4.232…5.926m. Studio maps X to -X.
	local anchor = Instance.new("Part")
	anchor.Name = "Лицевая сторона"
	anchor.Transparency = 1
	anchor.Size = Vector3.new(18.50, 5.88, 0.02) * scale
	-- Use the scaled native box as the reference, not the object's pivot or a second sign plate.
	local center = prop.CFrame * Vector3.new(-1.23 * scale, 7.425 * scale, 0)
	anchor.CFrame = CFrame.lookAt(center, center - prop.CFrame.RightVector)
	anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = true, false, false, false
	anchor.Parent = model
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.SizingMode, gui.PixelsPerStud =
		"Реклама", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 42
	gui.AlwaysOnTop, gui.LightInfluence, gui.MaxDistance = false, 0.85, 330
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = brand
	label.TextScaled = true
	local pizza = brand == "Дудо Пицца"
	label.BackgroundColor3 = if pizza
		then Color3.fromRGB(255, 105, 0)
		else Color3.fromRGB(255, 213, 50)
	label.TextColor3 = if pizza then Color3.fromRGB(255, 248, 237) else Color3.fromRGB(36, 36, 38)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0.065, 0), UDim.new(0.065, 0)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0.14, 0), UDim.new(0.14, 0)
	pad.Parent, label.Parent, gui.Parent = label, gui, anchor
end

function Shopfronts.install(city: Instance, palette: Instance, filters: any): string
	assert(not game:GetService("RunService"):IsRunning(), "Требуется Edit")
	local existing = city:FindFirstChild(groupName)
	if existing then
		assert(
			existing:GetAttribute("StreetRetailVersion") == 1 and #existing:GetChildren() == #sites,
			"Имя StreetRetail уже занято"
		)
		return "StreetRetail уже установлен"
	end
	local plan = Shopfronts.plan(city, palette)
	local folder = Instance.new("Folder")
	folder.Name = groupName
	folder:SetAttribute("StreetRetailVersion", 1)
	local lines = {}
	for _, row in plan do
		local cfg = row.cfg
		local m = row.source:Clone()
		m.Name = cfg.id
		prepare(m, cfg, filters)
		m:ScaleTo(m:GetScale() * cfg.scale)
		local from = m:GetBoundingBox()
		m:PivotTo(row.cf * from:ToObjectSpace(m:GetPivot()))
		if cfg.brand then
			advertise(m, cfg.brand, cfg.scale)
		end
		m:SetAttribute("PaletteSource", cfg.source)
		m.Parent = folder
		table.insert(lines, string.format("%s %.1f, %.1f", cfg.id, row.cf.X, row.cf.Z))
	end
	folder.Parent = city
	return table.concat(lines, "; ")
end
return Shopfronts
