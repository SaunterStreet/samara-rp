--!strict
-- Edit only. All material faces meet at shared borders. Original wedges stay in ServerStorage.
local Curbs = {}
local V = Vector3.new
local layerName = "TransitTurnCorners"

local function folder(name: string): Folder
	local group = Instance.new("Folder")
	group.Name = name
	return group
end

local function face(parent: Instance, points: any, source: BasePart, top: number, thickness: number)
	local function point(q: any): Vector3
		return V(q[1], top - thickness / 2, q[2])
	end
	local a, b, c = point(points[1]), point(points[2]), point(points[3])
	if (c - a).Magnitude > (b - a).Magnitude then
		b, c = c, b
	end
	if (c - b).Magnitude > (b - a).Magnitude then
		a, c = c, a
	end
	local axis = (b - a).Unit
	local foot = a + axis * (c - a):Dot(axis)
	local rise = c - foot
	for _, endPoint in { a, b } do
		local leg = endPoint - foot
		if leg.Magnitude < 0.002 or rise.Magnitude < 0.002 then
			continue
		end
		local w = Instance.new("WedgePart")
		local ly, lz = rise.Unit, -leg.Unit
		w.Name, w.Size = source.Name, V(thickness, rise.Magnitude, leg.Magnitude)
		w.CFrame = CFrame.fromMatrix(foot + (rise + leg) / 2, ly:Cross(lz), ly, lz)
		w.Anchored, w.CanCollide, w.CanTouch, w.CanQuery = true, true, source.CanTouch, true
		w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		w.Color, w.Material, w.MaterialVariant =
			source.Color, source.Material, source.MaterialVariant
		w.CastShadow, w.CollisionGroup = source.CastShadow, source.CollisionGroup
		w.Parent = parent
	end
end

local function sample(group: Instance, name: string): BasePart
	for _, p in group:GetChildren() do
		if p:IsA("BasePart") and p.Name == name then
			return p
		end
	end
	error("Отсутствует исходное покрытие " .. name)
end

local function key(x: number, z: number): string
	return math.floor(x) .. "/" .. math.floor(z)
end

local fixtureTargets = {
	{ group = "Signs", name = "Main_054", x = -482.230, z = 1298.310 },
	{ group = "Signs", name = "Cross_101", x = 173.793, z = 93.220 },
	{ group = "Signs", name = "Cross_109", x = 182.564, z = 99.976 },
	{ group = "Signs", name = "Stop_331", x = 2120.692, z = 108.874 },
	{ group = "Signs", name = "Cross_395", x = 2132.317, z = 118.023 },
	{ group = "Signs", name = "Cross_422", x = -476.653, z = 1299.202 },
	{ group = "Heads", name = "J_155_116_Pedestrian_67", x = 171.026, z = 89.202 },
	{ group = "Heads", name = "J_155_116_Pedestrian_77", x = 177.067, z = 96.539 },
}

function Curbs.clearFixtures(city: Instance): number
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local rd = city.Roads
	assert(
		rd.CityV3.Asphalt:FindFirstChild(layerName),
		"Сначала установите скругления"
	)
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, { rd.CityV3.Sidewalk }
	local plans = {}
	for _, v in fixtureTargets do
		local m = rd.OrderEquipment[v.group]:FindFirstChild(v.name)
		assert(m and m:IsA("Model"), "Не найдена опора " .. v.name)
		local floor = workspace:Raycast(V(v.x, 8, v.z), V(0, -12, 0), ray)
		assert(floor, "Нет тротуара у опоры " .. v.name)
		local cf, size = m:GetBoundingBox()
		local extent = (
			math.abs(cf.RightVector.Y) * size.X
			+ math.abs(cf.UpVector.Y) * size.Y
			+ math.abs(cf.LookVector.Y) * size.Z
		) * 0.5
		local pos = m:GetPivot().Position
		local move = V(v.x - pos.X, floor.Position.Y - (cf.Y - extent), v.z - pos.Z)
		if move.Magnitude > 0.005 then
			table.insert(plans, { model = m, move = move })
		end
	end
	for _, v in plans do
		local m = v.model
		if m:GetAttribute("BeforeTurnCurbFrame") == nil then
			m:SetAttribute("BeforeTurnCurbFrame", m:GetPivot())
		end
		m:PivotTo(m:GetPivot() + v.move)
	end
	return #plans
end

function Curbs.install(city: Instance, data: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local road, walk = city.Roads.CityV3.Asphalt, city.Roads.CityV3.Sidewalk
	local layer = if data.layer == "ExchangeTurnCorner" then "ExchangeTurnCorner" else layerName
	local previous = road:FindFirstChild(layer)
	if previous and previous:GetAttribute("Revision") == data.version then
		return { unchanged = true, revision = data.version, adjusted = Curbs.clearFixtures(city) }
	end
	assert(
		not previous,
		"Для замены предыдущей версии сначала вызовите TurnCurbs.restore(city)"
	)
	local store = game:GetService("ServerStorage")._archive
	local saved = folder("BeforeTransitTurnCorners_" .. data.version)
	local asphalt, sidewalk = folder(layer), folder(layer)
	local lookup: { [string]: { BasePart } } = {}
	for _, p in walk:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Sidewalk" then
			local k = key(p.Position.X, p.Position.Z)
			lookup[k] = lookup[k] or {}
			table.insert(lookup[k], p)
		end
	end
	local sources = {}
	for _, r in data.cuts do
		local cf = CFrame.new(table.unpack(r.cf))
		local size = V(r.size[1], r.size[2], r.size[3])
		local hits = {}
		for _, p in lookup[key(cf.X, cf.Z)] or {} do
			if
				p.ClassName == r.class
				and (p.Position - cf.Position).Magnitude < 0.008
				and (p.Size - size).Magnitude < 0.008
				and p.CFrame.RightVector:Dot(cf.RightVector) > 0.99999
				and p.CFrame.UpVector:Dot(cf.UpVector) > 0.99999
			then
				table.insert(hits, p)
			end
		end
		assert(
			#hits == 1,
			("Изменилось исходное мощение (%.3f, %.3f)"):format(cf.X, cf.Z)
		)
		local p = hits[1]
		table.insert(sources, p)
		local thickness = if p:IsA("WedgePart") then p.Size.X else p.Size.Y
		for _, tri in r.faces do
			face(sidewalk, tri, p, p.Position.Y + thickness / 2, thickness)
		end
	end
	local roadStyle, walkStyle = sample(road, "Asphalt"), sample(walk, "Sidewalk")
	local function terrainFaces(layer: Instance, style: BasePart, tris: any)
		local h = if style:IsA("WedgePart") then style.Size.X else style.Size.Y
		for _, tri in tris do
			face(layer, tri, style, style.Position.Y + h / 2, h)
		end
	end
	terrainFaces(asphalt, roadStyle, data.asphalt)
	terrainFaces(sidewalk, walkStyle, data.sidewalk)
	saved.Parent = store
	for _, p in sources do
		p.Parent = saved
	end
	asphalt:SetAttribute("Revision", data.version)
	asphalt:SetAttribute("Archive", saved.Name)
	asphalt.Parent, sidewalk.Parent = road, walk
	return {
		adjusted = Curbs.clearFixtures(city),
		corners = #data.centres,
		original = #sources,
		asphaltParts = #asphalt:GetChildren(),
		sidewalkParts = #sidewalk:GetChildren(),
	}
end

function Curbs.restore(city: Instance, target: string?): number
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local roads = city.Roads.CityV3
	local name = if target == "ExchangeTurnCorner" then "ExchangeTurnCorner" else layerName
	local a, s = roads.Asphalt:FindFirstChild(name), roads.Sidewalk:FindFirstChild(name)
	if not a then
		return 0
	end
	assert(s)
	local archive = game:GetService("ServerStorage")._archive
	local original = assert(archive:FindFirstChild(a:GetAttribute("Archive") :: string))
	local replaced = folder("RemovedTransitTurnCorners_" .. DateTime.now().UnixTimestampMillis)
	replaced.Parent = archive
	a.Parent, s.Parent = replaced, replaced
	for _, v in if name == layerName then fixtureTargets else {} do
		local m = city.Roads.OrderEquipment[v.group]:FindFirstChild(v.name)
		if m and m:IsA("Model") then
			local frame = m:GetAttribute("BeforeTurnCurbFrame")
			if typeof(frame) == "CFrame" then
				m:PivotTo(frame)
				m:SetAttribute("BeforeTurnCurbFrame", nil)
			end
		end
	end
	local count = 0
	for _, p in original:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Sidewalk" then
			p.Parent = roads.Sidewalk
			count += 1
		end
	end
	return count
end
return Curbs
