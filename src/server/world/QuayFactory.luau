--!strict

local Meshes = require(script.Parent.MeshLibrary)
local Spaces = require(script.Parent.LandmarkSpaces)
local Quay = {}
function Quay.create(parent: Model, map: any, shore: (number) -> number)
	local model = Instance.new("Model")
	model.Name, model.Parent = "VolgaQuay", parent
	local stone, paving = Color3.fromRGB(146, 148, 137), Color3.fromRGB(201, 191, 170)
	local stairs = { -430, -200, -80, 190, 430 }
	-- Distant scenery closes the finite water horizon without extending the city.
	for i = -2, 2 do
		Meshes.place(
			"VolgaFarBank",
			model,
			CFrame.new(i * 705, -10.9, -1450 - math.abs(i) * 65),
			Vector3.new(4.5, 6 + i % 2, 4)
		)
	end
	local function block(
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material?,
		collision: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material =
			name, size, frame, color, material or Enum.Material.Concrete
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery =
			true, false, collision ~= false, collision ~= false
		p.TopSurface, p.BottomSurface, p.Parent =
			Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, model
		return p
	end
	local distantWater = block(
		"DistantWater",
		Vector3.new(7000, 0.12, 6000),
		CFrame.new(0, -11.18, -3120),
		Color3.fromRGB(68, 112, 128),
		Enum.Material.SmoothPlastic,
		false
	)
	distantWater.CastShadow, distantWater.Reflectance = false, 0.08
	-- Short courses allow real stair apertures. Never place a full-width invisible wall across them.
	for i = 2, #map.Coast do
		local a, b = map.Coast[i - 1], map.Coast[i]
		local delta = b - a
		local angle = -math.atan2(delta.Y, delta.X)
		local count = math.ceil(delta.Magnitude / 10)
		local cuts = { 0, 1 }
		for j = 1, count - 1 do
			table.insert(cuts, j / count)
		end
		for _, x in stairs do
			for _, side in { -1, 1 } do
				local t = (x + side * 8 - a.X) / delta.X
				if t > 0 and t < 1 then
					table.insert(cuts, t)
				end
			end
		end
		table.sort(cuts)
		for j = 2, #cuts do
			local t0, t1 = cuts[j - 1], cuts[j]
			if t1 - t0 < 0.0001 then
				continue
			end
			local p = a:Lerp(b, (t0 + t1) / 2)
			local width = delta.Magnitude * (t1 - t0)
			local f = CFrame.new(p.X, 0, p.Y) * CFrame.Angles(0, angle, 0)
			block(
				"Beach",
				Vector3.new(width, 0.6, 18),
				f * CFrame.new(0, -10.1, 0),
				Color3.fromRGB(192, 179, 143),
				Enum.Material.Sand
			)
			local opening = false
			for _, x in stairs do
				if math.abs(p.X - x) < 7.999 then
					opening = true
				end
			end
			if not opening then
				block(
					"LowerPromenade",
					Vector3.new(width, 3.9, 12),
					f * CFrame.new(0, -8.45, 10),
					paving
				)
				block(
					"MiddlePromenade",
					Vector3.new(width, 7.2, 12),
					f * CFrame.new(0, -6.8, 22),
					paving
				)
				block(
					"UpperPromenade",
					Vector3.new(width, 10.58, 20),
					f * CFrame.new(0, -5.11, 38),
					paving
				)
				for _, wall in { { 4, -8.3, 3.5 }, { 16, -5, 3.8 }, { 28, -1.55, 3.5 } } do
					block(
						"RetainingStone",
						Vector3.new(width, wall[3], 0.7),
						f * CFrame.new(0, wall[2], wall[1]),
						stone
					)
				end
				do
					Meshes.place(
						"Railing",
						model,
						f * CFrame.new(0, 0.2, 28),
						Vector3.new(width / 12, 0.7, 1)
					)
				end
			end
		end
	end
	for _, x in stairs do
		local z = shore(x)
		local function flight(startZ: number, startY: number, rise: number, count: number)
			for i = 1, count do
				local top = startY + rise * i / count
				block(
					"GraniteStep",
					Vector3.new(16, top + 10.4, 1.1),
					CFrame.new(x, (top - 10.4) / 2, z + startZ + i - 0.5),
					stone
				)
			end
		end
		flight(0, -9.8, 3.3, 8)
		block("LowerLanding", Vector3.new(24, 0.5, 6), CFrame.new(x, -6.75, z + 11), paving)
		flight(13, -6.5, 3.3, 8)
		block("MiddleLanding", Vector3.new(24, 0.5, 5), CFrame.new(x, -3.45, z + 23), paving)
		flight(25.5, -3.2, 3.38, 9)
		block("UpperLanding", Vector3.new(24, 0.5, 11), CFrame.new(x, -0.07, z + 40), paving)
		for _, side in { -1, 1 } do
			for _, run in
				{ { 0, 8, -9.8, -6.5 }, { 13, 21, -6.5, -3.2 }, { 25.5, 34.5, -3.2, 0.18 } }
			do
				local a = Vector3.new(x + side * 8, run[3] + 2.6, z + run[1])
				local b = Vector3.new(x + side * 8, run[4] + 2.6, z + run[2])
				block(
					"StairHandrail",
					Vector3.new(0.12, 0.12, (b - a).Magnitude),
					CFrame.lookAt((a + b) / 2, b),
					Color3.fromRGB(54, 68, 67),
					Enum.Material.Metal,
					false
				)
				for _, p in { a, b } do
					block(
						"StairPost",
						Vector3.new(0.12, 2.6, 0.12),
						CFrame.new(p - Vector3.new(0, 1.3, 0)),
						stone,
						Enum.Material.Metal,
						false
					)
				end
			end
		end
		local endZ = if x < 0 then -332 else -302
		local startZ = z + 46
		block(
			"QuayAccess",
			Vector3.new(8, 0.15, math.abs(endZ - startZ)),
			CFrame.new(x, 0.075, (startZ + endZ) / 2),
			paving
		)
	end
	-- Cafes sit in widened upper park pockets, with outdoor tables and separate pedestrian routes.
	for index, x in { -350, -55, 290 } do
		local z = shore(x) + 63
		block(
			"CafeTerrace",
			Vector3.new(42, 0.18, 26),
			CFrame.new(x, 0.09, z),
			paving,
			Enum.Material.Pavement
		)
		local f = CFrame.new(x, 0.18, z + 8)
		Meshes.place("Kiosk", model, f)
		block("CafeCollision", Vector3.new(13.8, 9.1, 9.8), f * CFrame.new(0, 4.55, 0), stone).Transparency =
			1
		Spaces.brandSign("Bakery", f * CFrame.new(0, 8.2, -5.5), 12, block)
		for _, dx in { -13, 13 } do
			Meshes.place(
				"CourtyardSet",
				model,
				CFrame.new(x + dx, 0.18, z - 3) * CFrame.Angles(0, math.pi, 0),
				0.65
			)
			block(
				"CafeTable",
				Vector3.new(3.3, 0.2, 3.3),
				CFrame.new(x + dx, 2.5, z - 7),
				Color3.fromRGB(174, 143, 104),
				Enum.Material.Wood,
				false
			)
			block(
				"CafeTableLeg",
				Vector3.new(0.3, 2.4, 0.3),
				CFrame.new(x + dx, 1.2, z - 7),
				stone,
				Enum.Material.Metal,
				false
			)
		end
		block("CafeWalk", Vector3.new(6, 0.15, 17), CFrame.new(x, 0.075, z - 19), paving)
		Meshes.place("StreetLantern", model, CFrame.new(x + 20, 0, z - 9), 0.8)
		Meshes.place("LindenTree", model, CFrame.new(x - 21, 0, z + 6), 0.95)
		if index % 2 == 1 then
			Meshes.place("LindenTree", model, CFrame.new(x + 22, 0, z + 6), 0.8)
		end
	end
	for _, grove in
		{ { -490, 68 }, { -275, 64 }, { 55, 62 }, { 155, 68 }, { 380, 66 }, { 493, 60 } }
	do
		local x, z = grove[1], shore(grove[1]) + grove[2]
		for _, dx in { -7, 8 } do
			Meshes.place(
				"LindenTree",
				model,
				CFrame.new(x + dx, 0, z + (if dx < 0 then -4 else 5)),
				if dx < 0 then 0.95 else 0.75
			)
		end
		Meshes.place("BushCluster", model, CFrame.new(x, 0.1, z - 10), 0.85)
	end
	for i, x in { -505, -270, -150, 70, 370, 510 } do
		local z = shore(x) + 43
		Meshes.place(
			"CourtyardSet",
			model,
			CFrame.new(x, 0.2, z) * CFrame.Angles(0, math.pi, 0),
			0.75
		)
		Meshes.place("StreetLantern", model, CFrame.new(x + 13, 0, z), 0.85)
		block("QuayFlowerRim", Vector3.new(12, 0.45, 5), CFrame.new(x - 2, 0.225, z + 10), stone)
		for _, dx in { -4, 0, 4 } do
			Meshes.place("BushCluster", model, CFrame.new(x + dx - 2, 0.45, z + 10), 0.45)
			block(
				"QuayFlowers",
				Vector3.new(1.8, 0.15, 1.8),
				CFrame.new(x + dx - 2, 1, z + 10),
				if i % 2 == 0 then Color3.fromRGB(209, 166, 111) else Color3.fromRGB(177, 107, 119),
				Enum.Material.Grass,
				false
			)
		end
	end
end
return Quay
