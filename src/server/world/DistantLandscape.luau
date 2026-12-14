--!strict
-- Bounded low-detail horizon; no collision, lights, scripts or moving objects.
local Landscape = {}
function Landscape.create(city: Model)
	local root = Instance.new("Model")
	root.Name, root.ModelStreamingMode = "DistantLandscape", Enum.ModelStreamingMode.Persistent
	local function shape(
		name: string,
		size: Vector3,
		position: Vector3,
		color: Color3,
		mesh: Enum.MeshType?
	)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position, p.Color = name, size, position, color
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow =
			true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		if mesh then
			local m = Instance.new("SpecialMesh")
			m.MeshType, m.Scale, m.Parent = mesh, size, p
			p.Size = Vector3.one
		end
		p.Parent = root
	end
	shape(
		"Volga",
		Vector3.new(5200, 1, 1600),
		Vector3.new(0, -3, -1390),
		Color3.fromRGB(68, 119, 142)
	)
	for _, row in { { 920, 0, 720, 2600 }, { -920, 0, 720, 2600 }, { 0, 930, 2600, 820 } } do
		shape(
			"GroundSkirt",
			Vector3.new(row[3], 1, row[4]),
			Vector3.new(row[1], -0.6, row[2]),
			Color3.fromRGB(104, 126, 88)
		)
	end
	for i = 0, 23 do
		local a = i * math.pi * 2 / 24
		local x, z = math.sin(a) * 1050, math.cos(a) * 1050
		if z > -600 then
			shape(
				"Hill",
				Vector3.new(420, 55 + i % 3 * 12, 350),
				Vector3.new(x, -30, z),
				Color3.fromRGB(91, 117, 87),
				Enum.MeshType.Sphere
			)
			for j = 1, 20 do
				shape(
					"Woodland",
					Vector3.new(18 + j % 3 * 3, 24 + j % 3 * 4, 18 + j % 3 * 3),
					Vector3.new(
						x + math.sin(j * 2.4) * 130,
						14 + j % 3 * 3,
						z + math.cos(j * 1.7) * 90
					),
					Color3.fromRGB(52 + j % 3 * 6, 83, 62),
					Enum.MeshType.Sphere
				)
			end
		end
	end
	for i = 1, 12 do
		shape(
			"Field",
			Vector3.new(160, 0.2, 210),
			Vector3.new(650 + i % 3 * 170, 1, -420 + math.floor(i / 3) * 220),
			Color3.fromRGB(135 + i % 2 * 18, 137, 81)
		)
		shape(
			"DistantHouse",
			Vector3.new(40, 30 + i % 4 * 12, 28),
			Vector3.new(-780 - i % 3 * 55, 10, -380 + i * 65),
			Color3.fromRGB(132, 141, 145)
		)
	end
	root.Parent = city
end
return Landscape
