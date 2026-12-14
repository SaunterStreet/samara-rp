--!strict
-- Edit-time placement. Coordinates describe the centre of the bounding box and local +Z.
local District = {}
local Label = {
	Hall = "Городская управа",
	Construction = "Строительный участок",
	Taxi = "Таксопарк",
	Sanitation = "Коммунальная служба",
	CarCourier = "Экспедиция · приём заказов",
	Tram = "Трамвайное депо",
	Bus = "Автобусный парк",
	Minibus = "Диспетчерская",
	Trolley = "Троллейбусный парк",
	Garage = "Гаражи",
	Impound = "Штрафстоянка",
}
local function surface(
	parent: Instance,
	name: string,
	frame: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, frame
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Color, p.Material, p.Parent = color, material, parent
	return p
end
local reverseBoard = { Taxi = true, Impound = true, Construction = true, CarCourier = true }
local function directory(parent: Instance, at: CFrame, message: string)
	local post = surface(
		parent,
		"Стойка",
		at * CFrame.new(0, 1.65, 0),
		Vector3.new(0.38, 3.3, 0.38),
		Color3.fromRGB(65, 67, 62),
		Enum.Material.Metal
	)
	local panel = surface(
		parent,
		"Указатель",
		post.CFrame * CFrame.new(0, 2.1, 0),
		Vector3.new(7.4, 2.4, 0.32),
		Color3.fromRGB(48, 79, 82),
		Enum.Material.Metal
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.Parent =
		Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 38, panel
	local t = Instance.new("TextLabel")
	t.Size, t.BackgroundTransparency, t.TextScaled, t.TextWrapped =
		UDim2.fromScale(0.93, 0.83), 1, true, true
	t.Position, t.Text, t.TextColor3, t.Font, t.Parent =
		UDim2.fromScale(0.035, 0.085),
		message,
		Color3.fromRGB(247, 240, 217),
		Enum.Font.GothamMedium,
		gui
end
local function prepare(m: Model, name: string, filters: any)
	local blocked = filters.parts[name] or {}
	for _, p in m:GetDescendants() do
		if p:IsA("BaseScript") or p:IsA("ProximityPrompt") then
			p:Destroy()
		elseif p:IsA("BasePart") then
			p.Anchored = true
			if p:IsA("MeshPart") then
				-- The original showroom has two orange promotional flags on its roof.
				if name == "car-showroom" and p.Name == "F_07_00" then
					p.Transparency, p.CanCollide, p.CanQuery, p.CanTouch = 1, false, false, false
				end
				local stripped = blocked[p.Name] or filters.ids[p.TextureID:match("%d+") or ""]
				if stripped then
					p.TextureID = ""
				end
				for _, child in p:GetChildren() do
					if child:IsA("SurfaceAppearance") then
						if stripped or filters.ids[child.ColorMap:match("%d+") or ""] then
							child:Destroy()
						elseif child.ColorMap ~= "" and p.TextureID ~= "" then
							p.TextureID = ""
						end
					elseif
						child:IsA("Decal")
						and (stripped or filters.ids[child.Texture:match("%d+") or ""])
					then
						child:Destroy()
					end
				end
			end
		end
	end
end
-- Repaint only the plain plaster and glazing of the three municipal palette models.
-- Shop textures, masonry and trim on the other buildings retain their original materials.
local plaster = {
	Color3.fromRGB(197, 177, 150),
	Color3.fromRGB(192, 169, 155),
	Color3.fromRGB(184, 189, 166),
	Color3.fromRGB(200, 186, 149),
	Color3.fromRGB(180, 177, 165),
	Color3.fromRGB(179, 187, 183),
}
local painted =
	{ Center_Stalinka_Corner = true, Center_Stalinka_Avenue = true, Center_Merchant_Corner = true }
function District.finishFacade(m: Model): boolean
	if not painted[m:GetAttribute("PaletteSource")] then
		return false
	end
	local index = tonumber(m.Name:match("_(%d+)$")) or 1
	local hall = m.Name:match("^Hall_") ~= nil
	for _, p in m:GetDescendants() do
		if not p:IsA("MeshPart") then
			continue
		end
		if p.Name == "F_01_00" then
			p.Color = if hall
				then Color3.fromRGB(193, 184, 165)
				else plaster[(index - 1) % #plaster + 1]
		elseif p.Name == "F_05_00" then
			p.Color = Color3.fromRGB(112, 136, 140)
		elseif hall and p.Name == "F_09_00" then
			-- Reuse the shop fascia itself so the new lettering occupies a single surface.
			p.TextureID = ""
			p.Color = Color3.fromRGB(65, 78, 78)
			local appearance = p:FindFirstChildOfClass("SurfaceAppearance")
			if appearance then
				appearance.ColorMap = ""
			end
			if not p:FindFirstChild("CivicFascia") then
				local gui = Instance.new("SurfaceGui")
				gui.Name, gui.Face, gui.SizingMode, gui.PixelsPerStud =
					"CivicFascia", Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud, 32
				local label = Instance.new("TextLabel")
				label.Size, label.BackgroundTransparency, label.TextScaled =
					UDim2.fromScale(1, 0.86), 1, true
				label.Position, label.Font, label.TextColor3 =
					UDim2.fromScale(0, 0.07), Enum.Font.GothamMedium, Color3.fromRGB(236, 232, 215)
				label.Text, label.Parent, gui.Parent = "ГОРОДСКАЯ УПРАВА", gui, p
			end
		end
	end
	return true
end
-- Move signed boards out of the swept player-width approach on previously baked lots.
function District.clearApproaches(city: Instance)
	for _, district in city:GetChildren() do
		local layer = district:FindFirstChild("CityV3")
		if not layer then
			continue
		end
		for _, model in layer:GetChildren() do
			local id = model.Name:match("^(.+)_%d+$")
			if not id or not reverseBoard[id] or model:GetAttribute("BoardReversed") then
				continue
			end
			local panel = model:FindFirstChild("Указатель")
			local post = model:FindFirstChild("Стойка")
			if panel and panel:IsA("BasePart") and post and post:IsA("BasePart") then
				local move = -14 * panel.CFrame.RightVector
				post.CFrame += move
				panel.CFrame += move
				model:SetAttribute("BoardReversed", true)
			end
		end
	end
	local doors = city:FindFirstChild("Doors")
	local workshop = doors and doors:FindFirstChild("TODO_Workshop_Entrance")
	-- Move the surveyed marker to the street side of the wall. Leave any later owner edit alone.
	if
		workshop
		and workshop:IsA("BasePart")
		and (workshop.Position - Vector3.new(-634.675, 2.45, 172.25)).Magnitude < 0.1
	then
		workshop.CFrame += workshop.CFrame.LookVector * 4.7
	end
end
function District.install(city: Instance, palette: Instance, data: any, filters: any)
	assert(not game:GetService("RunService"):IsRunning(), "Требуется Edit")
	local district = city:FindFirstChild(data.id)
	if not district then
		district = Instance.new("Folder")
		district.Name = data.id
		district.Parent = city
	end
	assert(
		not district:FindFirstChild("CityV3"),
		"Район уже установлен: " .. data.id
	)
	local stage = Instance.new("Folder")
	stage.Name = "CityV3"
	local sources = {}
	for _, group in { "Buildings", "Street", "Nature", "Vehicles" } do
		for _, m in (palette:FindFirstChild(group) :: Instance):GetChildren() do
			sources[m.Name] = m
		end
	end
	local prototypes: { [string]: Model } = {}
	local counters = { buildings = 0, props = 0, paths = 0 }
	local ok, why = pcall(function()
		for i, item in data.objects do
			local nx, nz = item.face[1], item.face[2]
			local f = Vector3.new(nx, 0, nz).Unit
			local basis = CFrame.fromMatrix(
				Vector3.new(item.at[1], 0.035, item.at[2]),
				Vector3.new(f.Z, 0, -f.X),
				Vector3.yAxis,
				f
			)
			if item.name == "@Apron" then
				-- Its polygon and curb cut belong to the shared street surface.
				continue
			end
			local proto = prototypes[item.name]
			if not proto then
				local raw = sources[item.name]
				assert(raw and raw:IsA("Model"), "Не найдена модель " .. item.name)
				proto = raw:Clone()
				prepare(proto, item.name, filters)
				prototypes[item.name] = proto
			end
			local m = (proto :: Model):Clone()
			if item.scale and math.abs(item.scale - 1) > 0.001 then
				m:ScaleTo(m:GetScale() * item.scale)
			end
			local b, s = m:GetBoundingBox()
			m:PivotTo(basis * CFrame.new(0, s.Y / 2, 0) * b:ToObjectSpace(m:GetPivot()))
			m.Name = string.format("%s_%03d", item.id or item.name, i)
			m:SetAttribute("PaletteSource", item.name)
			District.finishFacade(m)
			if item.corners then
				counters.buildings += 1
				m:SetAttribute("CityBuilding", true)
				local door = Vector3.new(item.door[1], 0.03, item.door[2])
				local path = Vector3.new(item.path[1], 0.03, item.path[2])
				local v = door - path
				if v.Magnitude > 1 then
					local extend = (v.Unit * 1.67)
					local site = door + extend
					local dist = (site - path).Magnitude
					-- Only one paving solid in the interval. It begins at the back of the sidewalk.
					surface(
						m,
						if item.id == "Hall" then "Площадь управы" else "Подход",
						CFrame.lookAt(
							(site + path) / 2 + Vector3.yAxis * 0.11,
							site + Vector3.yAxis * 0.11
						),
						Vector3.new(item.wide, 0.22, dist),
						Color3.fromRGB(174, 168, 152),
						if item.wide > 8 then Enum.Material.Pavement else Enum.Material.Concrete
					)
					counters.paths += 1
					if Label[item.id] then
						local toStreet = -v.Unit
						if reverseBoard[item.id] then
							m:SetAttribute("BoardReversed", true)
						end
						local at = door
							+ toStreet * 4
							+ Vector3.new(toStreet.Z, 0, -toStreet.X)
								* (if item.id == "Hall"
									then 17
									elseif reverseBoard[item.id] then -7
									else 7)
						directory(
							m,
							CFrame.fromMatrix(
								at,
								Vector3.new(toStreet.Z, 0, -toStreet.X),
								Vector3.yAxis,
								toStreet
							),
							Label[item.id]
						)
					end
				end
			else
				counters.props += 1
			end
			m.Parent = stage
		end
	end)
	for _, p in prototypes do
		p:Destroy()
	end
	if not ok then
		stage:Destroy()
		error(why)
	end
	stage.Parent = district
	return counters
end
function District.spec(raw: any, routes: any)
	local spec = table.clone(raw)
	local function frame(v: any, height: number): CFrame
		return CFrame.new(v[1], height, v[2]) * CFrame.Angles(0, -math.rad(v[3] or 0), 0)
	end
	spec.sites = {}
	for id, v in raw.sites do
		-- Recess between the parcel edge and the actual portal, measured in Studio
		-- at R15 shoulder height against the facade and the two adjacent jambs.
		local recess: { [string]: number } =
			{ Dealer = 46, School = 9, Clinic = 7, Police = 5, Cafe = 5, Mechanic = 2 }
		spec.sites[id] = frame(v, if id == "Dealer" then 0.82 else 0.24)
			* CFrame.new(0, 0, recess[id] or 0)
	end
	-- The depots and the petrol station include a forecourt in their bounding box.
	-- These offsets are surveyed to the passenger door or shop glazing in Studio.
	local entries = {
		Fuel = { -32, 107 },
		Bus = { 19, 16 },
		Tram = { -16, 5 },
		Trolley = { -10, 37 },
		Hall = { 7, 7 },
		Taxi = { -11, 2 },
		Construction = { -11, 2 },
		Minibus = { -13, 4 },
		Garage = { -14, 0 },
		Impound = { -9, 1 },
		Sanitation = { -14, 0 },
		CarCourier = { -11, 0 },
	}
	spec.doorFrames = {}
	for id, offset in entries do
		if spec.sites[id] then
			spec.doorFrames[id] = spec.sites[id] * CFrame.new(offset[1], 0, offset[2])
		end
	end
	spec.spaces = {}
	for kind, list in raw.spaces do
		local frames = {}
		for _, v in list do
			table.insert(frames, frame(v, 3.4))
		end
		spec.spaces[kind] = frames
	end
	spec.addresses = {}
	for _, row in raw.addresses do
		local a = table.clone(row)
		for _, k in { "door", "curb", "mail", "bin" } do
			if row[k] then
				a[k] = frame(row[k], if k == "curb" then 2.6 elseif k == "door" then 0.24 else 1.7)
			end
		end
		table.insert(spec.addresses, a)
	end
	for _, key in { "zones", "mapLabels", "lights" } do
		local rows = {}
		for _, r in raw[key] do
			local value = table.clone(r)
			value.frame = frame(r.frame, if key == "lights" then 10 else 2.1)
			if r.size then
				value.size = Vector3.new(table.unpack(r.size))
			end
			table.insert(rows, value)
		end
		spec[key] = rows
	end
	spec.routes = routes
	return spec
end
return District
