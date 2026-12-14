--!strict

local Meshes = require(script.Parent.MeshLibrary)
local Landscape = require(script.Parent.CourtyardLandscape)
local PavingUnion = require(script.Parent.PavingUnion)
local Factory = {}
function Factory.create(parent: Model, courts: { any })
	for index, court in courts do
		local model = Instance.new("Model")
		model.Name, model.Parent = "Courtyard_" .. court.Name, parent
		model:SetAttribute("CourtId", court.Name)
		model:SetAttribute("ResidentialMembers", #court.Members)
		local function block(
			name: string,
			size: Vector3,
			frame: CFrame,
			color: Color3,
			material: Enum.Material?
		): Part
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
			p.Material, p.Anchored, p.CanTouch = material or Enum.Material.Concrete, true, false
			p.TopSurface, p.BottomSurface, p.Parent =
				Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, model
			return p
		end
		local paving = Color3.fromRGB(179, 174, 151)
		block(
			"YardGarden",
			Vector3.new(court.W, 0.1, court.D),
			CFrame.new(court.X, 0.05, court.Z),
			Color3.fromRGB(119, 139, 92),
			Enum.Material.Grass
		)
		local walkRects: { PavingUnion.Rect } = {}
		local function walk(name: string, a: Vector2, b: Vector2, width: number)
			if (b - a).Magnitude < 0.05 then
				return
			end
			if math.abs(a.X - b.X) < 0.0001 or math.abs(a.Y - b.Y) < 0.0001 then
				local horizontal = math.abs(a.Y - b.Y) < 0.0001
				local dx = if horizontal then 0.15 else width / 2
				local dz = if horizontal then width / 2 else 0.15
				table.insert(walkRects, {
					x0 = math.min(a.X, b.X) - dx,
					x1 = math.max(a.X, b.X) + dx,
					z0 = math.min(a.Y, b.Y) - dz,
					z1 = math.max(a.Y, b.Y) + dz,
				})
				return
			end
			local c = (a + b) / 2
			block(
				name,
				Vector3.new(width, 0.14, (b - a).Magnitude + 0.3),
				CFrame.new(c.X, 0.07, c.Y) * CFrame.Angles(0, math.atan2(b.X - a.X, b.Y - a.Y), 0),
				paving
			)
		end
		-- Every member has two actual doorway links, rather than a decorative yard label.
		for _, path in court.Paths do
			local a, b =
				Vector2.new(path.From[1], path.From[2]), Vector2.new(path.To[1], path.To[2])
			walk("DoorWalk_" .. path.Building, a, b, 4.2)
			walk("YardWalk", b, Vector2.new(court.X, b.Y), 4.2)
		end
		walk(
			"YardSpine",
			Vector2.new(court.X, court.Z - court.D / 2),
			Vector2.new(court.X, court.Z + court.D / 2),
			5
		)
		if court.Kind ~= "Pocket" then
			walk(
				"YardCrossWalk",
				Vector2.new(court.X - court.W / 2, court.Z),
				Vector2.new(court.X + court.W / 2, court.Z),
				5
			)
		end
		if court.Access then
			local gate, sidewalk = court.Access[1], court.Access[2]
			walk("CourtGateWalk", Vector2.new(court.X, court.Z), Vector2.new(gate[1], gate[2]), 4.2)
			walk(
				"CourtStreetWalk",
				Vector2.new(gate[1], gate[2]),
				Vector2.new(sidewalk[1], sidewalk[2]),
				4.2
			)
		end
		for tile, r in PavingUnion.rectangles(walkRects) do
			block(
				"YardPaving" .. tile,
				Vector3.new(r.x1 - r.x0, 0.14, r.z1 - r.z0),
				CFrame.new((r.x0 + r.x1) / 2, 0.07, (r.z0 + r.z1) / 2),
				paving
			)
		end
		local roomy = court.Kind == "Play" and court.W > 100 and court.D > 55
		local variant = index % 3
		local playX = court.X + (if variant == 2 then 1 else -1) * court.W * 0.2
		local playZ = court.Z + (if variant == 1 then 1 else -1) * court.D * 0.2
		if roomy then
			block(
				"PlaySurface",
				Vector3.new(22, 0.16, 21),
				CFrame.new(playX, 0.16, playZ),
				Color3.fromRGB(180, 141, 112),
				Enum.Material.Rubber
			)
			Meshes.place("Playground", model, CFrame.new(playX, 0.25, playZ), 0.65)
			-- Small marked courtyard parking, separated from the central play area.
			block(
				"CourtyardParking",
				Vector3.new(30, 0.15, 14),
				CFrame.new(court.X + court.W * 0.24, 0.1, court.Z + court.D * 0.25),
				Color3.fromRGB(111, 118, 115),
				Enum.Material.Asphalt
			)
			for offset = -15, 15, 10 do
				block(
					"CourtParkingLine",
					Vector3.new(0.14, 0.025, 11),
					CFrame.new(court.X + court.W * 0.24 + offset, 0.19, court.Z + court.D * 0.25),
					Color3.fromRGB(225, 221, 204)
				)
			end
		end
		local benchX = court.X
			+ (if roomy then (if variant == 0 then 1 else -1) * court.W * 0.28 else -court.W * 0.12)
		Meshes.place(
			"CourtyardSet",
			model,
			CFrame.new(benchX, 0.16, court.Z - court.D * 0.2)
				* CFrame.Angles(0, if court.Kind == "Pocket" then math.pi / 2 else 0, 0),
			if court.Kind == "Pocket" then 0.55 else 0.75
		)
		Meshes.place(
			"WasteShelter",
			model,
			CFrame.new(court.X + court.W / 2 - 7, 0.1, court.Z + court.D / 2 - 5),
			if court.Kind == "Pocket" then 0.5 else 0.75
		)
		for _, side in { -1, 1 } do
			local x, z = court.X + side * (court.W / 2 - 5), court.Z - side * court.D * 0.25
			Meshes.place(
				"LindenTree",
				model,
				CFrame.new(x, 0.1, z),
				if court.Kind == "Pocket" then 0.6 else 0.85
			)
			Meshes.place(
				"BushCluster",
				model,
				CFrame.new(x, 0.1, z + 8),
				if court.Kind == "Pocket" then 0.5 else 0.8
			)
		end
		Meshes.place(
			"StreetLantern",
			model,
			CFrame.new(court.X - court.W / 2 + 3, 0.1, court.Z + court.D / 2 - 4),
			0.65
		)
		if court.Kind ~= "Pocket" then
			for _, side in { -1, 1 } do
				for _, endSide in { -1, 1 } do
					local f = CFrame.new(
						court.X + side * court.W / 2,
						0.1,
						court.Z + endSide * (court.D / 2 - 6)
					) * CFrame.Angles(0, math.pi / 2, 0)
					Meshes.place("Railing", model, f, Vector3.new(0.8, 0.6, 1))
				end
			end
		end
		Landscape.create(model, court, index)
		if index % 4 == 0 then
			task.wait()
		end
	end
end
return Factory
