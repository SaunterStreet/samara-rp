--!strict
-- Finishing pass over the generated room templates: real floor, wall and ceiling
-- materials per kind of place, skirting boards and cornices along every wall, casings
-- around inner doorways and lamp shades that suit the room. Runs on the clone at
-- startup, so the templates themselves stay untouched.
local Dressing = {}

type Style = {
	floor: Enum.Material,
	floorColor: Color3,
	wall: Enum.Material,
	walls: { Color3 }?,
	dado: Enum.Material,
	dadoColor: Color3?,
	trim: Color3,
	trimMaterial: Enum.Material,
	ceiling: Color3,
	shade: Enum.Material,
	shades: { Color3 },
}

local rgb = Color3.fromRGB
local STYLES: { [string]: Style } = {
	Home = {
		floor = Enum.Material.WoodPlanks,
		floorColor = rgb(132, 88, 56),
		wall = Enum.Material.Plaster, -- papered and painted walls
		walls = {
			rgb(222, 208, 178),
			rgb(198, 212, 192),
			rgb(218, 198, 186),
			rgb(200, 210, 222),
			rgb(226, 214, 196),
		},
		dado = Enum.Material.Plaster,
		trim = rgb(104, 68, 44),
		trimMaterial = Enum.Material.Wood,
		ceiling = rgb(244, 242, 236),
		shade = Enum.Material.SmoothPlastic,
		shades = { rgb(214, 186, 140), rgb(170, 112, 84), rgb(150, 160, 120), rgb(226, 214, 190) },
	},
	Cafe = {
		floor = Enum.Material.CeramicTiles,
		floorColor = rgb(176, 120, 92),
		wall = Enum.Material.Plaster,
		dado = Enum.Material.WoodPlanks,
		dadoColor = rgb(120, 78, 50),
		trim = rgb(92, 60, 40),
		trimMaterial = Enum.Material.Wood,
		ceiling = rgb(236, 230, 220),
		shade = Enum.Material.Metal,
		shades = { rgb(40, 44, 48), rgb(176, 64, 48) },
	},
	Shop = {
		floor = Enum.Material.Marble,
		floorColor = rgb(214, 212, 204),
		wall = Enum.Material.Plaster,
		dado = Enum.Material.SmoothPlastic,
		trim = rgb(150, 150, 146),
		trimMaterial = Enum.Material.SmoothPlastic,
		ceiling = rgb(246, 246, 244),
		shade = Enum.Material.SmoothPlastic,
		shades = { rgb(240, 240, 238) },
	},
	Grand = {
		floor = Enum.Material.Marble,
		floorColor = rgb(204, 196, 182),
		wall = Enum.Material.Plaster,
		dado = Enum.Material.Marble,
		dadoColor = rgb(196, 186, 170),
		trim = rgb(120, 96, 70),
		trimMaterial = Enum.Material.Wood,
		ceiling = rgb(244, 240, 230),
		shade = Enum.Material.Glass,
		shades = { rgb(236, 226, 196) },
	},
	Office = {
		floor = Enum.Material.CeramicTiles,
		floorColor = rgb(184, 182, 172),
		wall = Enum.Material.Plaster,
		dado = Enum.Material.SmoothPlastic, -- oil-painted lower wall
		dadoColor = rgb(116, 148, 140),
		trim = rgb(86, 90, 92),
		trimMaterial = Enum.Material.SmoothPlastic,
		ceiling = rgb(242, 242, 238),
		shade = Enum.Material.SmoothPlastic,
		shades = { rgb(236, 236, 230) },
	},
	Works = {
		floor = Enum.Material.Concrete,
		floorColor = rgb(140, 138, 132),
		wall = Enum.Material.Plaster,
		dado = Enum.Material.SmoothPlastic,
		dadoColor = rgb(92, 120, 140),
		trim = rgb(70, 72, 74),
		trimMaterial = Enum.Material.Metal,
		ceiling = rgb(214, 214, 208),
		shade = Enum.Material.Metal,
		shades = { rgb(70, 92, 80), rgb(60, 64, 68) },
	},
}

local KIND: { [string]: string } = {
	ApartmentKhrushchev = "Home",
	ApartmentPanel = "Home",
	ApartmentModern = "Home",
	Dormitory = "Home",
	Pizzeria = "Cafe",
	Cafe = "Cafe",
	Grocery = "Shop",
	PhoneShop = "Shop",
	FuelShop = "Shop",
	Dealer = "Shop",
	Bank = "Grand",
	CityHall = "Grand",
	Station = "Grand",
	Police = "Office",
	Clinic = "Office",
	DrivingSchool = "Office",
	DispatchOffice = "Office",
	PostOffice = "Office",
	Workshop = "Works",
	Mechanic = "Works",
	YardOffice = "Works",
	FreightOffice = "Works",
}

-- Parts that belong to windows, street doors or the painted view outside.
local SKIP = {
	"Door",
	"Window",
	"Daylight",
	"Distant",
	"Curtain",
	"Casement",
	"Transom",
	"Glass",
	"FarTree",
	"Hedge",
	"River",
	"Sill",
	"Soffit",
	"Reveal",
}

local function skipped(name: string): boolean
	for _, word in SKIP do
		if string.find(name, word, 1, true) then
			return true
		end
	end
	return false
end

local function hash(text: string): number
	local h = 0
	for i = 1, #text do
		h = (h * 31 + string.byte(text, i)) % 2147483647
	end
	return h
end

-- A wall slab: thin horizontally, standing upright, longer than it is thick.
local function slab(part: BasePart): (Vector3?, number, number)
	local s = part.Size
	local cf = part.CFrame
	if math.abs(cf.UpVector.Y) < 0.99 then
		return nil, 0, 0
	end
	if s.X <= s.Z and s.X < 0.7 and s.Z > 1 then
		return cf.RightVector, s.X, s.Z
	elseif s.Z < s.X and s.Z < 0.7 and s.X > 1 then
		return cf.LookVector, s.Z, s.X
	end
	return nil, 0, 0
end

function Dressing.apply(room: Model)
	local style = STYLES[KIND[room.Name] or ""]
	if not style then
		return
	end
	local seed = hash(room.Name)
	local floor: Instance?, ceiling: Instance? = nil, nil
	for _, part in room:GetChildren() do
		if string.match(part.Name, "^Fixture_Floor_%d+$") then
			floor = part
		elseif string.match(part.Name, "^Fixture_Ceiling_%d+$") then
			ceiling = part
		end
	end
	if not floor or not floor:IsA("BasePart") then
		return
	end
	local floorTop = floor.Position.Y + floor.Size.Y / 2
	local ceilingBottom = if ceiling and ceiling:IsA("BasePart")
		then ceiling.Position.Y - ceiling.Size.Y / 2
		else floorTop + 10.5
	floor.Material, floor.Color = style.floor, style.floorColor
	if ceiling and ceiling:IsA("BasePart") then
		ceiling.Material, ceiling.Color = Enum.Material.Plaster, style.ceiling
	end
	local wallColor = if style.walls then style.walls[seed % #style.walls + 1] else nil

	local trim = Instance.new("Model")
	trim.Name = "Dressing"
	local function strip(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material
	)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, material
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow =
			true, false, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = trim
	end
	-- Runs a strip along one face of a wall slab at the given height.
	local function along(
		part: BasePart,
		normal: Vector3,
		thick: number,
		length: number,
		y: number,
		h: number,
		depth: number,
		name: string,
		color: Color3,
		material: Enum.Material
	)
		local tangent = Vector3.new(0, 1, 0):Cross(normal).Unit
		for _, side in { -1, 1 } do
			local centre = Vector3.new(part.Position.X, y, part.Position.Z)
				+ normal * side * (thick / 2 + depth / 2)
			local cf = CFrame.fromMatrix(centre, tangent, Vector3.yAxis)
			strip(name, Vector3.new(length, h, depth), cf, color, material)
		end
	end

	local index = 0
	for _, part in room:GetChildren() do
		if
			not part:IsA("BasePart")
			or not string.match(part.Name, "^Fixture_")
			or skipped(part.Name)
		then
			continue
		end
		local normal, thick, length = slab(part)
		if not normal then
			continue
		end
		local bottom = part.Position.Y - part.Size.Y / 2
		local top = part.Position.Y + part.Size.Y / 2
		local isDado = string.find(part.Name, "Dado", 1, true) ~= nil
		local isHeader = string.find(part.Name, "Header", 1, true) ~= nil
		local isWall = isDado
			or isHeader
			or part.Size.Y >= 6
			or string.find(part.Name, "Wall", 1, true) ~= nil
		if not isWall then
			continue
		end
		index += 1
		if isDado then
			part.Material = style.dado
			if style.dadoColor then
				part.Color = style.dadoColor
			elseif wallColor then
				part.Color = wallColor
			end
		else
			part.Material = style.wall
			if wallColor then
				part.Color = wallColor
			end
		end
		if math.abs(bottom - floorTop) < 0.35 and top - bottom > 1.5 then
			along(
				part,
				normal,
				thick,
				length,
				floorTop + 0.22,
				0.44,
				0.12,
				"Skirting",
				style.trim,
				style.trimMaterial
			)
		end
		if math.abs(top - ceilingBottom) < 0.45 then
			along(
				part,
				normal,
				thick,
				length,
				ceilingBottom - 0.16,
				0.32,
				0.22,
				"Cornice",
				style.ceiling,
				Enum.Material.Plaster
			)
		end
		-- Casing around inner doorways: the header spans the opening.
		if isHeader and bottom - floorTop > 5 then
			local tangent = Vector3.new(0, 1, 0):Cross(normal).Unit
			local height = bottom - floorTop
			for _, side in { -1, 1 } do
				local face = normal * side * (thick / 2 + 0.04)
				local base = Vector3.new(part.Position.X, floorTop, part.Position.Z) + face
				strip(
					"DoorCasing",
					Vector3.new(length + 0.7, 0.32, 0.08),
					CFrame.fromMatrix(
						base + Vector3.yAxis * (height + 0.16),
						tangent,
						Vector3.yAxis
					),
					style.trim,
					style.trimMaterial
				)
				for _, edge in { -1, 1 } do
					strip(
						"DoorCasing",
						Vector3.new(0.32, height, 0.08),
						CFrame.fromMatrix(
							base
								+ tangent * edge * (length / 2 + 0.16)
								+ Vector3.yAxis * (height / 2),
							tangent,
							Vector3.yAxis
						),
						style.trim,
						style.trimMaterial
					)
				end
			end
			strip(
				"Threshold",
				Vector3.new(length, 0.06, thick + 0.1),
				CFrame.fromMatrix(
					Vector3.new(part.Position.X, floorTop + 0.03, part.Position.Z),
					tangent,
					Vector3.yAxis
				),
				style.trim,
				style.trimMaterial
			)
		end
	end
	-- Picture rails become a slim wooden or painted moulding.
	for _, part in room:GetChildren() do
		if part:IsA("BasePart") and string.find(part.Name, "PictureRail", 1, true) then
			part.Color, part.Material = style.trim, style.trimMaterial
		end
	end
	-- Ceiling lamps: one shade per room kind instead of the same wooden disc everywhere.
	local lamp = 0
	for _, part in room:GetChildren() do
		if part:IsA("BasePart") and string.find(part.Name, "Lampshade", 1, true) then
			lamp += 1
			part.Material = style.shade
			part.Color = style.shades[(seed + lamp) % #style.shades + 1]
		elseif part:IsA("BasePart") and string.find(part.Name, "RoomLamp", 1, true) then
			part.Color = rgb(255, 238, 206)
			for _, light in part:GetDescendants() do
				if light:IsA("PointLight") or light:IsA("SpotLight") then
					light.Color = rgb(255, 228, 188)
				end
			end
		end
	end
	if index > 0 then
		trim.Parent = room
	else
		trim:Destroy()
	end
end

return table.freeze(Dressing)
