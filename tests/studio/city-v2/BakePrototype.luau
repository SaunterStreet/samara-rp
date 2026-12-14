--!strict

-- EDIT-ONLY authoring, not a runtime generator. Export the returned scene and
-- TerrainRegion with SerializationService; project.json consumes those assets.
local RunService = game:GetService("RunService")
local Bake = {}
local MIN = Vector3int16.new(-112, -8, -88)
local MAX = Vector3int16.new(112, 12, 88)

function Bake.build(ids: { [string]: string }): (Model, TerrainRegion)
	assert(RunService:IsStudio() and not RunService:IsRunning(), "Edit only")
	local old = workspace:FindFirstChild("CityV2Prototype")
	if old then
		old:Destroy()
	end
	local scene = Instance.new("Model")
	scene.Name = "CityV2Prototype"
	scene:SetAttribute("Revision", "city-v2-node-1")
	local serial = 0
	local function part(
		name: string,
		size: Vector3,
		frame: CFrame,
		material: Enum.Material,
		color: Color3,
		class: string?
	): BasePart
		local p = Instance.new(class or "Part") :: BasePart
		p.Name, p.Size, p.CFrame = name, size, frame
		p.Anchored, p.CanTouch = true, false
		p.Material, p.Color = material, color
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		serial += 1
		p:SetAttribute("SurfaceId", string.format("Prototype/%s/%03d", name, serial))
		p.Parent = scene
		return p
	end
	local asphalt, concrete = Color3.fromRGB(64, 68, 70), Color3.fromRGB(176, 176, 164)
	local function rect(
		name: string,
		x1: number,
		z1: number,
		x2: number,
		z2: number,
		top: number,
		thickness: number,
		material: Enum.Material,
		color: Color3
	): BasePart
		return part(
			name,
			Vector3.new(x2 - x1, thickness, z2 - z1),
			CFrame.new((x1 + x2) / 2, top - thickness / 2, (z1 + z2) / 2),
			material,
			color
		)
	end
	local function paint(p: BasePart, id: string?, rotation: number?)
		if not id then
			return
		end
		local d = Instance.new("Decal")
		d.Name, d.Face, d.Texture = "RoadPaint", Enum.NormalId.Top, id
		-- Rotate the road in authoring if a different UV direction is needed.
		d:SetAttribute("OrientationHint", rotation or 0)
		d.Parent = p
	end
	local function triangle(
		name: string,
		aa: Vector2,
		bb: Vector2,
		cc: Vector2,
		top: number,
		thickness: number,
		material: Enum.Material,
		color: Color3
	)
		local a, b, c =
			Vector3.new(aa.X, top - thickness / 2, aa.Y),
			Vector3.new(bb.X, top - thickness / 2, bb.Y),
			Vector3.new(cc.X, top - thickness / 2, cc.Y)
		local ab, ac, bc = b - a, c - a, c - b
		if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then
			c, a = a, c
		elseif ac:Dot(ac) > bc:Dot(bc) then
			a, b = b, a
		end
		ab, ac, bc = b - a, c - a, c - b
		local right = ac:Cross(ab).Unit
		local back = bc.Unit
		local up = back:Cross(right).Unit
		local height = math.abs(ab:Dot(up))
		for _, spec in
			{
				{ a + b, right, back, math.abs(ab:Dot(back)) },
				{ a + c, -right, -back, math.abs(ac:Dot(back)) },
			}
		do
			if spec[4] > 0.01 and height > 0.01 then
				part(
					name,
					Vector3.new(thickness, height, spec[4]),
					CFrame.fromMatrix(spec[1] / 2, spec[2], up, spec[3]),
					material,
					color,
					"WedgePart"
				)
			end
		end
	end
	local function polygon(
		name: string,
		points: { Vector2 },
		top: number,
		thickness: number,
		material: Enum.Material,
		color: Color3
	)
		for i = 2, #points - 1 do
			triangle(name, points[1], points[i], points[i + 1], top, thickness, material, color)
		end
	end
	-- Each road ends at the junction. Nothing coplanar under another road.
	rect("Junction_A0_S1", -25, -32, 25, 32, 0, 3, Enum.Material.Asphalt, asphalt)
	for _, range in { { -360, -60 }, { 60, 360 } } do
		for _, z in { { -32, -2 }, { 2, 32 } } do
			local p =
				rect("A0", range[1], z[1], range[2], z[2], 0, 3, Enum.Material.Asphalt, asphalt)
			-- Decal top UV is along local X/Z; orient to longitudinal X.
			p.Size = Vector3.new(z[2] - z[1], 3, range[2] - range[1])
			p.CFrame = CFrame.new((range[1] + range[2]) / 2, -1.5, (z[1] + z[2]) / 2)
				* CFrame.Angles(0, math.pi / 2, 0)
			paint(p, ids.a0)
		end
		rect(
			"Median",
			range[1],
			-2,
			range[2],
			2,
			0.8,
			3.8,
			Enum.Material.Concrete,
			Color3.fromRGB(139, 151, 119)
		)
	end
	for _, range in { { -60, -25 }, { 25, 60 } } do
		rect("JunctionApproach", range[1], -32, range[2], 32, 0, 3, Enum.Material.Asphalt, asphalt)
	end
	for _, z in { { -240, -32 }, { 32, 240 } } do
		local p = rect("S1", -15, z[1], 15, z[2], 0, 3, Enum.Material.Asphalt, asphalt)
		if z[1] < 0 then
			p.CFrame *= CFrame.Angles(0, math.pi, 0)
		end
		paint(p, ids.s1)
	end
	-- Sidewalks, 10 stud clear, segmented around the pocket and driveway.
	for _, range in { { -360, -25 }, { 25, 360 } } do
		rect("Sidewalk", range[1], -42, range[2], -32, 0.8, 3, Enum.Material.Concrete, concrete)
	end
	rect("Sidewalk", -360, 32, -25, 42, 0.8, 3, Enum.Material.Concrete, concrete)
	rect("Sidewalk", 25, 32, 100, 42, 0.8, 3, Enum.Material.Concrete, concrete)
	rect("Sidewalk", 250, 32, 360, 42, 0.8, 3, Enum.Material.Concrete, concrete)
	for _, z in { { -240, -42 }, { 42, 240 } } do
		rect("Sidewalk", -25, z[1], -15, z[2], 0.8, 3, Enum.Material.Concrete, concrete)
	end
	rect("Sidewalk", 15, -240, 25, -42, 0.8, 3, Enum.Material.Concrete, concrete)
	for _, z in { { 42, 123 }, { 183, 240 } } do
		rect("Sidewalk", 15, z[1], 25, z[2], 0.8, 3, Enum.Material.Concrete, concrete)
	end
	-- Sidewalk corner quadrants fill only their own polygons.
	for _, x in { { -25, -15 }, { 15, 25 } } do
		for _, z in { { -42, -32 }, { 32, 42 } } do
			rect("Corner", x[1], z[1], x[2], z[2], 0.8, 3, Enum.Material.Concrete, concrete)
		end
	end
	local bay = rect("BusPocket", 130, 32, 220, 46, 0, 3, Enum.Material.Asphalt, asphalt)
	bay.Size, bay.CFrame =
		Vector3.new(14, 3, 90), CFrame.new(175, -1.5, 39) * CFrame.Angles(0, math.pi / 2, 0)
	paint(bay, ids.bay)
	polygon(
		"PocketTaper",
		{ Vector2.new(100, 32), Vector2.new(130, 32), Vector2.new(130, 46) },
		0,
		3,
		Enum.Material.Asphalt,
		asphalt
	)
	polygon(
		"PocketTaper",
		{ Vector2.new(220, 32), Vector2.new(250, 32), Vector2.new(220, 46) },
		0,
		3,
		Enum.Material.Asphalt,
		asphalt
	)
	polygon(
		"PocketWalk",
		{ Vector2.new(100, 32), Vector2.new(130, 46), Vector2.new(130, 56), Vector2.new(100, 42) },
		0.8,
		3,
		Enum.Material.Concrete,
		concrete
	)
	rect("Platform", 130, 46, 220, 56, 0.8, 3, Enum.Material.Concrete, concrete)
	polygon(
		"PocketWalk",
		{ Vector2.new(220, 46), Vector2.new(250, 32), Vector2.new(250, 42), Vector2.new(220, 56) },
		0.8,
		3,
		Enum.Material.Concrete,
		concrete
	)
	-- Actual 0→0.8 ramp, not a vertical invisible curb over the driveway.
	part(
		"DrivewayRamp",
		Vector3.new(60, 0.8, 10),
		CFrame.new(20, 0.4, 153) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.Material.Concrete,
		concrete,
		"WedgePart"
	)
	local parking = rect("Parking", 25, 123, 155, 220, 0.8, 3, Enum.Material.Asphalt, asphalt)
	paint(parking, ids.parking)
	-- Quay: mitered segments, every segment ends at a shared edge.
	local qp = {
		Vector2.new(-360, -120),
		Vector2.new(-240, -140),
		Vector2.new(-120, -150),
		Vector2.new(-25, -150),
	}
	local function promenade(points: { Vector2 })
		local left, right = {}, {}
		for i, p in points do
			local before = (p - points[math.max(1, i - 1)])
			local after = (points[math.min(#points, i + 1)] - p)
			local tangent = if i == 1
				then after.Unit
				elseif i == #points then before.Unit
				else (before.Unit + after.Unit).Unit
			local normal = Vector2.new(-tangent.Y, tangent.X)
			local segment = if i == #points then before.Unit else after.Unit
			local miter = 8 / math.max(0.5, normal:Dot(Vector2.new(-segment.Y, segment.X)))
			left[i], right[i] = p + normal * miter, p - normal * miter
		end
		for i = 1, #points - 1 do
			polygon(
				"Quay",
				{ left[i], right[i], right[i + 1], left[i + 1] },
				0.8,
				5,
				Enum.Material.Brick,
				Color3.fromRGB(159, 150, 132)
			)
			local a, b = right[i], right[i + 1]
			local mid = (a + b) / 2
			local edge = part(
				"QuayParapet",
				Vector3.new(0.8, 2.4, (b - a).Magnitude),
				CFrame.lookAt(Vector3.new(mid.X, 2, mid.Y), Vector3.new(b.X, 2, b.Y)),
				Enum.Material.Slate,
				Color3.fromRGB(147, 155, 153)
			)
			edge.CastShadow = false
		end
	end
	promenade(qp)
	promenade({
		Vector2.new(25, -150),
		Vector2.new(120, -150),
		Vector2.new(240, -135),
		Vector2.new(360, -105),
	})
	local spawn = Instance.new("SpawnLocation")
	spawn.Name, spawn.Size = "PrototypeSpawn", Vector3.new(8, 1, 8)
	spawn.CFrame, spawn.Anchored = CFrame.new(60, 1.3, 190), true
	spawn.Neutral, spawn.Transparency, spawn.CanCollide = true, 1, false
	spawn.Duration, spawn.Parent = 0, scene
	-- No new asset dependencies for the prototype traffic heads.
	for _, spec in
		{
			{ -28, -45, 0 },
			{ 28, 45, math.pi },
			{ -40, 35, -math.pi / 2 },
			{ 40, -35, math.pi / 2 },
		}
	do
		local cf = CFrame.new(spec[1], 0, spec[2]) * CFrame.Angles(0, spec[3], 0)
		part(
			"SignalPole",
			Vector3.new(0.45, 12, 0.45),
			cf * CFrame.new(0, 6, 0),
			Enum.Material.Metal,
			Color3.fromRGB(80, 91, 96)
		)
		part(
			"SignalCase",
			Vector3.new(1.8, 4.8, 1.3),
			cf * CFrame.new(0, 10, -0.5),
			Enum.Material.Metal,
			Color3.fromRGB(34, 42, 45)
		)
		for index, name in { "Red", "Amber", "Green" } do
			local lens = part(
				"Signal" .. name,
				Vector3.new(1.1, 1.1, 0.15),
				cf * CFrame.new(0, 11.5 - (index - 1) * 1.45, -1.18),
				Enum.Material.Glass,
				Color3.fromRGB(35, 45, 40)
			)
			lens.CanCollide, lens.CanQuery = false, false
			lens:SetAttribute("Axis", if spec[3] == 0 or spec[3] == math.pi then "S1" else "A0")
		end
	end
	scene.Parent = workspace
	-- Voxel mask owns everything outside modular cover. 4 stud cells only;
	-- leave the terrain top below physical road/sidewalk, never through it.
	local terrain = workspace.Terrain
	terrain:Clear()
	terrain.WaterColor = Color3.fromRGB(48, 116, 138)
	terrain.WaterTransparency, terrain.WaterWaveSize, terrain.WaterWaveSpeed = 0.25, 0.08, 5
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(117, 95, 62))
	for cx = MIN.X, MAX.X - 1, 16 do
		local nx = math.min(16, MAX.X - cx)
		local materials, occupancies = {}, {}
		for ix = 1, nx do
			materials[ix], occupancies[ix] = {}, {}
			local x = (cx + ix - 0.5) * 4
			for iy = 1, MAX.Y - MIN.Y do
				materials[ix][iy], occupancies[ix][iy] = {}, {}
				local low = (MIN.Y + iy - 1) * 4
				for iz = 1, MAX.Z - MIN.Z do
					local z = (MIN.Z + iz - 0.5) * 4
					local shore = -176 + 0.0004 * x * x
					local height = -1.6
						+ math.max(0, (math.abs(x) - 340) / 12)
						+ math.max(0, (z - 290) / 14)
					local dirt = z >= 240 and math.abs(x - 5 * math.sin((z - 240) / 70)) <= 14
					if dirt then
						height = -2
							- 0.8 * math.exp(-((x + 5) ^ 2 + (z - 282) ^ 2) / 50)
							- 1.0 * math.exp(-((x - 6) ^ 2 + (z - 318) ^ 2) / 60)
					end
					if z < shore then
						height = -15
					end
					local cover = (math.abs(z) <= 46 and math.abs(x) <= 364)
						or (math.abs(x) <= 29 and math.abs(z) <= 244)
					cover = cover
						or (x >= 96 and x <= 254 and z >= 28 and z <= 60)
						or (x >= 12 and x <= 159 and z >= 119 and z <= 224)
					local qz = if x < 0
						then -150 + math.max(0, -x - 120) / 12
						else -150 + math.max(0, x - 120) / 8
					cover = cover
						or (math.abs(x) <= 364 and math.abs(x) >= 21 and math.abs(z - qz) <= 17)
					if cover then
						-- Terrain contour is ~2 stud above this occupancy height.
						-- Cut below the deck, without a deep trench outside its edge.
						height = math.min(height, -2.8)
					end
					if math.abs(x) <= 14 and z >= 228 and z <= 248 then
						-- Specific asphalt/soil mouth: buried soil support stays below
						-- the opaque deck, then meets its end with a <0.2 stud drop.
						height = -2.15
					end
					local solid = math.clamp((height - low) / 4, 0, 1)
					local mat = if dirt then Enum.Material.Ground else Enum.Material.Grass
					if solid <= 0 and z < shore and low < -6 then
						solid, mat = math.clamp((-6 - low) / 4, 0, 1), Enum.Material.Water
					end
					materials[ix][iy][iz] = if solid > 0 then mat else Enum.Material.Air
					occupancies[ix][iy][iz] = solid
				end
			end
		end
		terrain:WriteVoxels(
			Region3.new(
				Vector3.new(cx * 4, MIN.Y * 4, MIN.Z * 4),
				Vector3.new((cx + nx) * 4, MAX.Y * 4, MAX.Z * 4)
			),
			4,
			materials,
			occupancies
		)
		task.wait()
	end
	terrain:SetAttribute("CityV2TerrainRevision", "city-v2-node-1")
	local region = terrain:CopyRegion(Region3int16.new(MIN, MAX))
	region.Name = "CityV2TerrainRegion"
	region:SetAttribute("MinCell", Vector3.new(MIN.X, MIN.Y, MIN.Z))
	region:SetAttribute("Revision", "city-v2-node-1")
	return scene, region
end

return Bake
