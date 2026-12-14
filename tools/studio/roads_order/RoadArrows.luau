--!strict
-- Joined direction arrows with a solid triangular point. All interfaces share only their edge.
local Arrows = {}
local V = Vector3.new
local width = 0.022
local paint = Color3.fromRGB(227, 227, 214)
local function finish(p: BasePart, size: Vector3, cf: CFrame, parent: Instance)
	p.Name, p.Anchored, p.Size, p.CFrame = "Paint", true, size, cf
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Material, p.Color, p.Parent = Enum.Material.SmoothPlastic, paint, parent
end
local function face(parent: Instance, pts: { Vector3 })
	local a, b, c = pts[1], pts[2], pts[3]
	if #pts == 4 then
		local x, other = b - a, pts[4] - a
		local normal = x:Cross(other).Unit
		if normal.Y < 0 then
			normal = -normal
		end
		finish(
			Instance.new("Part"),
			V(x.Magnitude, width, other.Magnitude),
			CFrame.fromMatrix((a + c) / 2, x.Unit, normal),
			parent
		)
		return
	end
	-- The longest edge is the base. The two right triangles abut at the foot of its altitude.
	if (c - a).Magnitude > (a - b).Magnitude then
		b, c = c, b
	end
	if (c - b).Magnitude > (a - b).Magnitude then
		a, c = c, a
	end
	local axis = (b - a).Unit
	local foot = a + axis * (c - a):Dot(axis)
	local altitude = c - foot
	for _, endpoint in { a, b } do
		local leg = endpoint - foot
		if leg.Magnitude > 0.006 then
			local ly, lz = altitude.Unit, -leg.Unit
			finish(
				Instance.new("WedgePart"),
				V(width, altitude.Magnitude, leg.Magnitude),
				CFrame.fromMatrix(foot + (altitude + leg) / 2, ly:Cross(lz), ly, lz),
				parent
			)
		end
	end
end
function Arrows.install(city: Instance, data: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local roads = city.Roads
	local equipment = roads.OrderEquipment
	local protected = game:GetService("ServerStorage"):FindFirstChild("_archive")
	assert(protected, "Сначала установите RoadOrder")
	local hash = 5381
	for _, g in data do
		local geometry = g.id .. game:GetService("HttpService"):JSONEncode(g.faces)
		for i = 1, #geometry do
			hash = (hash * 33 + geometry:byte(i)) % 4294967296
		end
	end
	local previous = equipment:FindFirstChild("LaneArrows")
	if
		previous
		and previous:GetAttribute("Geometry") == hash
		and not equipment.Paint:FindFirstChild("Arrow")
	then
		return { glyphs = #previous:GetChildren(), unchanged = true }
	end
	local old = Instance.new("Folder")
	old.Name = "BeforeJoinedArrows_" .. DateTime.now().UnixTimestampMillis
	local ray = RaycastParams.new()
	local surfaces: { Instance } = { roads.CityV3.Asphalt }
	for _, p in roads.CityV3.VolgaBridge:GetChildren() do
		if p.Name == "BridgeDeck" then
			table.insert(surfaces, p)
		end
	end
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, surfaces, true
	local function y(x: number, z: number): number
		for _, offset in { { 0, 0 }, { 0.06, 0 }, { -0.06, 0 }, { 0, 0.06 }, { 0, -0.06 } } do
			local r = workspace:Raycast(V(x + offset[1], 80, z + offset[2]), V(0, -160, 0), ray)
			if r then
				return r.Position.Y + 0.034
			end
		end
		error(
			("Нет физического покрытия под стрелкой (%.2f, %.2f)"):format(
				x,
				z
			)
		)
	end
	local layer = Instance.new("Folder")
	layer.Name = "LaneArrows"
	local faces = 0
	for _, g in data do
		local glyph = Instance.new("Model")
		glyph.Name, glyph.ModelStreamingMode = g.id, Enum.ModelStreamingMode.Atomic
		local origin = g.faces[1][1]
		local x, z = origin[1], origin[2]
		local base = y(x, z)
		local dx, dz = (y(x + 0.5, z) - base) * 2, (y(x, z + 0.5) - base) * 2
		for _, cell in g.faces do
			local pts = {}
			for _, q in cell do
				table.insert(pts, V(q[1], base + dx * (q[1] - x) + dz * (q[2] - z), q[2]))
			end
			face(glyph, pts)
		end
		faces += #glyph:GetChildren()
		glyph.Parent = layer
	end
	old.Parent = protected
	for _, p in equipment.Paint:GetChildren() do
		if p.Name == "Arrow" then
			p.Parent = old
		end
	end
	if previous then
		previous.Parent = old
	end
	layer:SetAttribute("Geometry", hash)
	layer.Parent = equipment
	return { glyphs = #data, parts = faces, archived = #old:GetChildren() }
end
return Arrows
