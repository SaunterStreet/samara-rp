--!strict
-- Cosmetic additions only; station doors, walkable floors and collision proxies stay intact.
local Collection = game:GetService("CollectionService")
local Art = {}
function Art.create(city: Model)
	local station = city:FindFirstChild("RailStation")
	if not station then
		return
	end
	local root = Instance.new("Model")
	root.Name, root.Parent = "StationArchitecturalDetails", station
	local silver, stone, warm =
		Color3.fromRGB(164, 181, 190), Color3.fromRGB(222, 222, 214), Color3.fromRGB(255, 223, 151)
	local function part(
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, frame, color, material
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
			true, false, false, false, false
		p.TopSurface, p.BottomSurface, p.Parent =
			Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, root
		return p
	end
	for _, p in station:GetDescendants() do
		if p:IsA("MeshPart") then
			if p.Material == Enum.Material.Glass then
				p.Color, p.Reflectance = Color3.fromRGB(99, 157, 180), 0.28
			elseif p.Material == Enum.Material.Metal then
				p.Color, p.Reflectance = silver, 0.12
			elseif p.Material == Enum.Material.Concrete then
				p.Material, p.MaterialVariant, p.Color =
					Enum.Material.Granite, "SamaraStationGranite", stone
			end
		end
	end
	-- The clear central approach is x=-12..12. Stone plinths stop before it.
	for _, x in { -61, 61 } do
		local p = part(
			"GranitePlinth",
			Vector3.new(78, 1.8, 0.45),
			CFrame.new(x, 1.1, 348.2),
			stone,
			Enum.Material.Granite
		)
		p.MaterialVariant = "SamaraStationGranite"
	end
	for _, x in { -8, 0, 8, 16, 24, 32, 40 } do
		part(
			"TowerMullion",
			Vector3.new(0.18, 84, 0.22),
			CFrame.new(x, 124, 407.7),
			silver,
			Enum.Material.Metal
		)
	end
	for y = 86, 166, 10 do
		part(
			"TowerTransom",
			Vector3.new(48, 0.15, 0.22),
			CFrame.new(16, y, 407.7),
			silver,
			Enum.Material.Metal
		)
	end
	for i, row in { { 168, 188, 1.1 }, { 188, 204, 0.65 }, { 204, 214, 0.24 } } do
		local mast = part(
			"Spire" .. i,
			Vector3.new(row[3], row[2] - row[1], row[3]),
			CFrame.new(16, (row[1] + row[2]) / 2, 435),
			silver,
			Enum.Material.Metal
		)
		mast.Reflectance = 0.25
	end
	-- Solid dial, metal rim and raised ticks/hands; no world UI or new Light objects.
	local center = Vector3.new(16, 124, 407.3)
	local rim = part(
		"ClockRim",
		Vector3.new(0.28, 11.2, 11.2),
		CFrame.new(center) * CFrame.Angles(0, math.pi / 2, 0),
		silver,
		Enum.Material.Metal
	)
	rim.Shape = Enum.PartType.Cylinder
	local face = part(
		"ClockFace",
		Vector3.new(0.3, 10.4, 10.4),
		CFrame.new(center - Vector3.new(0, 0, 0.2)) * CFrame.Angles(0, math.pi / 2, 0),
		Color3.fromRGB(247, 240, 219),
		Enum.Material.SmoothPlastic
	)
	face.Shape = Enum.PartType.Cylinder
	for hour = 0, 11 do
		local angle = hour * math.pi / 6
		part(
			"ClockTick",
			Vector3.new(0.16, 0.5, 0.12),
			CFrame.new(center + Vector3.new(math.sin(angle) * 4.5, math.cos(angle) * 4.5, -0.42))
				* CFrame.Angles(0, 0, -angle),
			Color3.fromRGB(36, 52, 64),
			Enum.Material.Metal
		)
	end
	part(
		"MinuteHand",
		Vector3.new(0.18, 3.7, 0.14),
		CFrame.new(center + Vector3.new(0, 1.55, -0.5)),
		Color3.fromRGB(36, 52, 64),
		Enum.Material.Metal
	)
	part(
		"HourHand",
		Vector3.new(2.9, 0.24, 0.14),
		CFrame.new(center + Vector3.new(-1.15, 0, -0.52)),
		Color3.fromRGB(36, 52, 64),
		Enum.Material.Metal
	)
	for _, x in { -10, 42 } do
		local p = part(
			"EveningEdge",
			Vector3.new(0.16, 80, 0.18),
			CFrame.new(x, 126, 407.6),
			warm,
			Enum.Material.Metal
		)
		Collection:AddTag(p, "SamaraArtWindow")
	end
	for _, x in { -20, 20 } do
		local trim = part(
			"CanopyEdge",
			Vector3.new(0.2, 0.18, 31),
			CFrame.new(x, 16, 369),
			warm,
			Enum.Material.Metal
		)
		Collection:AddTag(trim, "SamaraArtWindow")
	end
end
return Art
