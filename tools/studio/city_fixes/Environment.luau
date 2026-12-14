--!strict
-- Edit only. Call install(city, palette, bakedEnvironment, originalModerationFilters).
local Environment = {}
local storage = game:GetService("ServerStorage")
local run = game:GetService("RunService")
local up = Vector3.yAxis
local roadColor = Color3.fromRGB(62, 63, 66)
local pavementColor = Color3.fromRGB(176, 172, 164)

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	mat: Enum.Material,
	color: Color3,
	solid: boolean
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Material, p.Color = name, size, cf, mat, color
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, solid, false, solid
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function plates(
	parent: Instance,
	name: string,
	rows: { any },
	top: number,
	thick: number,
	mat: Enum.Material,
	color: Color3,
	terrain: RaycastParams?
)
	local function pos(p: any): Vector3
		local ground = 0
		if terrain then
			local hit = workspace:Raycast(Vector3.new(p[1], 14, p[2]), -up * 60, terrain)
			assert(
				hit and hit.Material ~= Enum.Material.Water,
				"Нет земли для участка"
			)
			ground = if name == "Sidewalk"
				then math.max(0, hit.Position.Y + 0.12 - top)
				else hit.Position.Y
		end
		return Vector3.new(p[1], top + ground - thick / 2, p[2])
	end
	for _, row in rows do
		local a, b, c = pos(row[1]), pos(row[2]), pos(row[3])
		if #row == 4 then
			local d = pos(row[4])
			if terrain and math.max(a.Y, b.Y, c.Y, d.Y) - math.min(a.Y, b.Y, c.Y, d.Y) > 0.025 then
				plates(
					parent,
					name,
					{ { row[1], row[2], row[3] }, { row[1], row[3], row[4] } },
					top,
					thick,
					mat,
					color,
					terrain
				)
				continue
			end
			part(
				parent,
				name,
				Vector3.new((d - a).Magnitude, thick, (b - a).Magnitude),
				CFrame.lookAt((a + c) / 2, (a + c) / 2 + b - a),
				mat,
				color,
				true
			)
		else
			if (c - a).Magnitude > (a - b).Magnitude then
				b, c = c, b
			end
			if (c - b).Magnitude > (a - b).Magnitude then
				a, c = c, a
			end
			local axis = (b - a).Unit
			local foot = a + axis * (c - a):Dot(axis)
			local height = c - foot
			if height.Magnitude < 0.012 then
				continue
			end
			for _, v in { a, b } do
				local edge = v - foot
				if edge.Magnitude < 0.012 then
					continue
				end
				local yy, zz = height.Unit, -edge.Unit
				local w = Instance.new("WedgePart")
				w.Anchored, w.CanCollide, w.CanTouch = true, true, false
				w.Name, w.Material, w.Color = name, mat, color
				w.Size = Vector3.new(thick, height.Magnitude, edge.Magnitude)
				w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
				w.CFrame = CFrame.fromMatrix(foot + (height + edge) / 2, yy:Cross(zz), yy, zz)
				w.Parent = parent
			end
		end
	end
end

local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3
): Part
	return part(
		parent,
		name,
		Vector3.new(w, h, (b - a).Magnitude),
		CFrame.lookAt((a + b) * 0.5, b),
		Enum.Material.SmoothPlastic,
		color,
		false
	)
end

local function label(p: BasePart, text: string)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.SizingMode, gui.PixelsPerStud =
			face, Enum.SurfaceGuiSizingMode.PixelsPerStud, 70
		gui.LightInfluence, gui.Parent = 0.2, p
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.TextScaled = UDim2.fromScale(0.97, 0.92), 1, true
		t.Position, t.Text, t.Font = UDim2.fromScale(0.015, 0.04), text, Enum.Font.GothamMedium
		t.TextColor3, t.Parent = Color3.fromRGB(246, 241, 223), gui
	end
end

local function clean(copy: Model, name: string, filters: any, paint: string?)
	local blocked = filters.parts[name] or {}
	for _, p in copy:GetDescendants() do
		if p:IsA("BaseScript") or p:IsA("ProximityPrompt") or p:IsA("ClickDetector") then
			p:Destroy()
		elseif p:IsA("BasePart") then
			p.Anchored = true
			if not p:IsA("MeshPart") then
				continue
			end
			local denied = blocked[p.Name] or filters.ids[p.TextureID:match("%d+") or ""]
			if denied then
				p.TextureID = ""
			end
			local hasColor = false
			for _, ap in p:GetChildren() do
				if ap:IsA("SurfaceAppearance") then
					if denied or filters.ids[ap.ColorMap:match("%d+") or ""] then
						ap:Destroy()
					elseif ap.ColorMap ~= "" then
						p.TextureID = ""
						hasColor = true
					end
				elseif ap:IsA("Decal") or ap:IsA("Texture") then
					if denied or filters.ids[ap.Texture:match("%d+") or ""] then
						ap:Destroy()
					end
				end
			end
			if paint and p.Name == "Body" and not hasColor and p.TextureID == "" then
				p.Color = Color3.fromHex(paint)
			end
		end
	end
	copy:SetAttribute("PaletteSource", name)
end

-- Migrate an existing installation in Edit without replacing the shelters or
-- furniture. The old asphalt is archived before the replacement enters Workspace.
function Environment.refineAccess(city: Instance, data: any): any
	assert(
		run:IsStudio() and not run:IsRunning() and city == workspace:FindFirstChild("City"),
		"Требуется город в Edit"
	)
	local fixes = assert(city:FindFirstChild("EnvironmentFixes"))
	assert(
		data.accessRevision == 2 and fixes:GetAttribute("Version") == data.version,
		"Неверная версия участков"
	)
	if fixes:GetAttribute("AccessRevision") == 2 then
		return { installed = true, revision = 2 }
	end
	local roads = assert(assert(city:FindFirstChild("Roads")):FindFirstChild("CityV3"))
	local surface = assert(roads:FindFirstChild("EnvironmentSurfaces"))
	local items = assert(assert(fixes:FindFirstChild("Places")):FindFirstChild("PorchFurniture"))
	local moved = {}
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Include
	q.FilterDescendantsInstances = { roads, workspace.Terrain }
	q.RespectCanCollide = true
	for _, i in { 96, 106 } do
		local row = data.objects[i]
		assert(
			row.source == "Night_soviet_bin" and row.group == "PorchFurniture",
			"Изменилась нумерация урн"
		)
		local m = assert(items:FindFirstChild(string.format("%s_%03d", row.source, i))) :: Model
		local at = row.at
		local floor = assert(workspace:Raycast(Vector3.new(at[1], 20, at[2]), -68 * up, q))
		local box, size = m:GetBoundingBox()
		local target = Vector3.new(at[1], floor.Position.Y + size.Y / 2, at[2])
		table.insert(moved, { m, m:GetPivot() + (target - box.Position), floor.Position.Y })
	end
	local history = storage:FindFirstChild("_archive") or folder(storage, "_archive")
	local archive = folder(history, "DrivewayBeforeFix_" .. os.time())
	local staged = folder(archive, "ApronJoints")
	plates(staged, "Asphalt", data.asphalt, 0.8, 1, Enum.Material.Asphalt, roadColor)
	local archived = 0
	for _, p in surface:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Asphalt" then
			p.Parent = archive
			archived += 1
		end
	end
	staged.Parent = surface
	for _, r in moved do
		r[1]:PivotTo(r[2])
		r[1]:SetAttribute("GroundDatum", r[3])
	end
	fixes:SetAttribute("AccessRevision", 2)
	return { bins = #moved, archivedAsphalt = archived, revision = 2 }
end

function Environment.install(city: Instance, palette: Instance, data: any, filters: any): any
	assert(run:IsStudio() and not run:IsRunning(), "Требуется Studio Edit")
	assert(
		city == workspace:FindFirstChild("City") and palette == workspace:FindFirstChild("Palette"),
		"Требуется плейс города"
	)
	assert(
		data.qa.loadingSites >= 6 and filters.parts and filters.ids,
		"Нужен полный план окружения и фильтры модерации"
	)
	local present = city:FindFirstChild("EnvironmentFixes")
	if present then
		assert(
			present:GetAttribute("Version") == data.version,
			"Версия установленного блока отличается"
		)
		return Environment.refineAccess(city, data)
	end
	local roads = assert(city:FindFirstChild("Roads")):FindFirstChild("CityV3") :: Instance
	local oldWalk = assert(roads:FindFirstChild("Sidewalk"))
	local district = function(name: string): Instance
		return assert(assert(city:FindFirstChild(name)):FindFirstChild("CityV3"))
	end
	local templates: { [string]: Model } = {}
	for _, category in { "Buildings", "Street", "Vehicles", "Nature" } do
		for _, m in assert(palette:FindFirstChild(category)):GetChildren() do
			if m:IsA("Model") then
				templates[m.Name] = m
			end
		end
	end
	for _, row in data.objects do
		assert(templates[row.source], "Нет модели палитры " .. row.source)
	end
	local ssArchive = storage:FindFirstChild("_archive") or folder(storage, "_archive")
	local archive = folder(ssArchive, "EnvironmentBeforeFix_" .. tostring(os.time()))
	local stage = folder(storage, "EnvironmentStage")
	local stagedWalk = folder(stage, "Sidewalk")
	local moved = {}
	local function stash(obj: Instance)
		table.insert(moved, { obj, obj.Parent })
		local target = archive:FindFirstChild((obj.Parent :: Instance):GetFullName())
			or folder(archive, (obj.Parent :: Instance):GetFullName())
		obj.Parent = target
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.RespectCanCollide = true
	local stagedTerrain = folder(stage, "Surfaces")
	local groups = folder(stage, "Places")
	local function group(id: string): Instance
		return groups:FindFirstChild(id) or folder(groups, id)
	end
	local counters = { models = 0, stops = 0, archived = 0, version = data.version }
	local fuel = district("Business"):FindFirstChild("Fuel_006") :: Model
	local fuelOrigin = fuel:GetPivot()
	local function put(
		id: string,
		src: string,
		at: any,
		angle: number,
		scale: number,
		where: Instance,
		top: number?,
		paint: string?
	): Model
		local proto = assert(templates[src], src .. " отсутствует")
		local m = proto:Clone()
		clean(m, src, filters, paint)
		if scale ~= 1 then
			m:ScaleTo(m:GetScale() * scale)
		end
		local box, size = m:GetBoundingBox()
		local hit = if top == nil
			then workspace:Raycast(Vector3.new(at[1], 20, at[2]), Vector3.new(0, -68, 0), rp)
			else nil
		local y = if top ~= nil
			then top
			else if hit
				then hit.Position.Y
				else error("Не найдена поверхность под " .. id)
		local frame = CFrame.new(at[1], y + size.Y / 2, at[2])
			* CFrame.Angles(0, math.rad(angle), 0)
		m:PivotTo(frame * box:ToObjectSpace(m:GetPivot()))
		m.Name = id
		m:SetAttribute("GroundDatum", y)
		m.Parent = where
		counters.models += 1
		return m
	end
	local ok, failure = xpcall(function()
		plates(
			stagedWalk,
			"Sidewalk",
			data.sidewalk,
			1.4,
			1.6,
			Enum.Material.Pavement,
			pavementColor
		)
		plates(stagedTerrain, "Asphalt", data.asphalt, 0.8, 1, Enum.Material.Asphalt, roadColor)
		local earth = RaycastParams.new()
		earth.FilterType = Enum.RaycastFilterType.Include
		earth.FilterDescendantsInstances = { workspace.Terrain }
		plates(
			stagedWalk,
			"Sidewalk",
			data.walkNew,
			1.4,
			1.6,
			Enum.Material.Pavement,
			pavementColor,
			earth
		)
		for name, rows in data.soil do
			local mat = if name == "Gravel"
				then Enum.Material.Pebble
				elseif name == "PlaySand" then Enum.Material.Sand
				else Enum.Material.Ground
			local color = if name == "Gravel"
				then Color3.fromRGB(125, 119, 107)
				elseif name == "PlaySand" then Color3.fromRGB(172, 145, 105)
				else Color3.fromRGB(96, 73, 55)
			plates(stagedTerrain, name, rows, 0.14, 0.28, mat, color, earth)
		end
		for _, v in data.lines do
			beam(
				stagedTerrain,
				"Разметка АЗС",
				Vector3.new(v[1], 0.835, v[2]),
				Vector3.new(v[3], 0.835, v[4]),
				v[5],
				0.035,
				Color3.fromRGB(214, 210, 185)
			).CastShadow =
				false
		end
		for _, v in data.guides do
			local p = beam(
				stagedTerrain,
				"MapCenterline",
				Vector3.new(v[1], -0.55, v[2]),
				Vector3.new(v[3], -0.55, v[4]),
				v[5],
				0.05,
				roadColor
			)
			p.Transparency, p.CastShadow = 1, false
			p:SetAttribute("MapRoad", true)
			p:SetAttribute("RoadAxis", "Z")
		end
		for _, key in data.archive do
			local m = assert(
				district(key[1]):FindFirstChild(key[2]),
				"Пропал исходный объект " .. table.concat(key, "/")
			)
			stash(m)
		end
		local oldCars = assert(city:FindFirstChild("Nature")):FindFirstChild("CourtyardLife")
		if oldCars then
			for _, m in oldCars:GetChildren() do
				if m:GetAttribute("PaletteSource") == "Ladya_Niva" then
					stash(m)
				end
			end
		end
		stash(oldWalk)
		stagedWalk.Parent = roads
		stagedTerrain.Name = "EnvironmentSurfaces"
		stagedTerrain.Parent = roads
		stage.Name = "EnvironmentFixes"
		stage:SetAttribute("Version", data.version)
		stage.Parent = city
		rp.FilterDescendantsInstances = { workspace.Terrain, roads, stagedTerrain }
		local fuelPath = fuel:FindFirstChild("Подход")
		if fuelPath then
			stash(fuelPath)
		end
		local fuelBox, fuelSize = fuel:GetBoundingBox()
		fuel:PivotTo(fuelOrigin + up * (0.81 - (fuelBox.Position.Y - fuelSize.Y / 2)))
		for i, v in data.objects do
			put(
				string.format("%s_%03d", v.source, i),
				v.source,
				v.at,
				v.yaw,
				v.scale,
				group(v.group),
				nil,
				v.paint
			)
		end
		local track = assert(roads:FindFirstChild("TramAvenue"))
		for i, stop in data.stops do
			local source = assert(track:FindFirstChild("T6_Stop_" .. i))
			for _, p in source:GetChildren() do
				if p:IsA("BasePart") and p.Name:match("^Shelter") then
					stash(p)
				end
			end
			local here = group(string.format("TramStop%02d", i))
			for _, sign in { -1, 1 } do
				local x, z = stop[1], -684 + sign * 15
				local which = if i % 3 == 1
					then "In_Old_Soviet_Bus_Stop"
					elseif i % 3 == 2 then "Night_bus_shelter"
					else "In_Soviet_Bus_Stop"
				local scale = if which == "In_Soviet_Bus_Stop"
					then 0.56
					elseif which == "Night_bus_shelter" then 0.78
					else 0.85
				local angle = if sign == -1 then 0 else 180
				put("Павильон_" .. sign, which, { x - 5, z }, angle, scale, here, 1.4, nil)
				put(
					"Скамья_" .. sign,
					"Night_bench_wood",
					{ x + 8, z + sign * 0.9 },
					angle,
					0.79,
					here,
					1.4,
					nil
				)
				put(
					"Урна_" .. sign,
					"Night_soviet_bin",
					{ x + 15.4, z + sign * 1.1 },
					angle,
					0.82,
					here,
					1.4,
					nil
				)
				local mast = part(
					here,
					"Опора таблички",
					Vector3.new(0.22, 7, 0.22),
					CFrame.new(x + 20.7, 4.9, z + sign * 1.8),
					Enum.Material.Metal,
					Color3.fromRGB(72, 75, 74),
					true
				)
				local board = part(
					here,
					"Название остановки",
					Vector3.new(7.8, 1.6, 0.18),
					mast.CFrame * CFrame.new(0, 2.5, 0),
					Enum.Material.Metal,
					Color3.fromRGB(42, 75, 80),
					false
				)
				label(board, stop[2])
			end
			counters.stops += 1
		end
		local old = assert(district("Historic"):FindFirstChild("stalinka_083"))
		local v = data.theatre
		local path = old:FindFirstChild("Подход")
		local copy = put(
			"Театральный дом",
			v.source,
			v.at,
			v.yaw,
			v.scale,
			group("Theatre"),
			nil,
			nil
		)
		copy:SetAttribute("CityBuilding", true)
		if path then
			path:Clone().Parent = copy
		end
		stash(old)
		stage:SetAttribute("AccessRevision", data.accessRevision)
		counters.archived = #moved
	end, debug.traceback)
	if not ok then
		fuel:PivotTo(fuelOrigin)
		stagedWalk.Parent = stage
		stagedTerrain.Parent = stage
		stage.Parent = archive
		for i = #moved, 1, -1 do
			local v = moved[i]
			v[1].Parent = v[2]
		end
		error(failure)
	end
	return counters
end
return Environment
