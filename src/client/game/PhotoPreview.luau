--!strict
local Preview = {}
local function color(n: number): Color3
	return Color3.fromRGB(math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
end
local function vector(v: { number }, scale: number): Vector3
	return Vector3.new(v[1], v[2], v[3]) / scale
end
local function grade(c: Color3, filter: number): Color3
	if filter == 3 then
		local l = c.R * 0.30 + c.G * 0.59 + c.B * 0.11
		return Color3.new(l, l, l)
	elseif filter == 2 then
		return Color3.new(math.min(1, c.R * 1.08 + 0.025), c.G * 0.97, c.B * 0.84)
	elseif filter == 4 then
		return Color3.new(c.R * 0.85, c.G * 0.86, math.min(1, c.B * 1.08 + 0.025))
	end
	return c
end
local function actor(world: WorldModel, row: any, filter: number)
	local cf = CFrame.new(vector(row[2], 10)) * CFrame.Angles(0, math.rad(row[3]), 0)
	local skin, shirt, trouser =
		grade(color(row[5]), filter), grade(color(row[6]), filter), grade(color(row[7]), filter)
	local function limb(name: string, at: CFrame, size: Vector3, tint: Color3, round: boolean?)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Color, p.CFrame, p.Anchored = name, size, tint, cf * at, true
		if round then
			p.Shape = Enum.PartType.Ball
		end
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = world
		return p
	end
	local function arm(sign: number, angle: number, front: number)
		local shoulder = CFrame.new(sign * 0.8, 0.72, 0)
			* CFrame.Angles(math.rad(front), 0, math.rad(angle))
		limb("Sleeve", shoulder * CFrame.new(0, -0.31, 0), Vector3.new(0.53, 0.72, 0.60), shirt)
		limb("Forearm", shoulder * CFrame.new(0, -0.93, 0), Vector3.new(0.47, 0.65, 0.5), skin)
	end
	limb("Head", CFrame.new(0, 1.52, 0), Vector3.new(1.12, 1.18, 1.04), skin, true)
	limb("Torso", CFrame.new(0, 0.16, 0), Vector3.new(1.48, 1.65, 0.76), shirt)
	for _, s in { -1, 1 } do
		limb(
			"Eye",
			CFrame.new(0.21 * s, 1.6, -0.485),
			Vector3.new(0.09, 0.1, 0.08),
			Color3.fromRGB(48, 43, 41),
			true
		)
		limb("Leg", CFrame.new(s * 0.38, -1.36, 0), Vector3.new(0.63, 1.48, 0.67), trouser)
		limb(
			"Shoe",
			CFrame.new(s * 0.38, -2.13, -0.12),
			Vector3.new(0.65, 0.28, 0.9),
			grade(Color3.fromRGB(69, 64, 62), filter)
		)
	end
	local look = row[8]
	if look then
		local hair = look[1]
		if hair >= 0 then
			local tone = grade(color(hair), filter)
			limb("Hair", CFrame.new(0, 1.94, 0.06), Vector3.new(1.2, 0.65, 1.06), tone, true)
			limb(
				"Fringe",
				CFrame.new(-0.25, 1.87, -0.35) * CFrame.Angles(0, 0, -0.22),
				Vector3.new(0.63, 0.28, 0.43),
				tone,
				true
			)
			limb("HairBack", CFrame.new(0, 1.50, 0.37), Vector3.new(1.12, 0.85, 0.53), tone, true)
		end
		for _, g in look[2] do
			local localCF = CFrame.new(vector(g[2], 100))
				* CFrame.fromOrientation(math.rad(g[4][1]), math.rad(g[4][2]), math.rad(g[4][3]))
			local overlay = limb(
				"CityGarment",
				localCF,
				vector(g[3], 100),
				grade(color(g[5]), filter),
				g[1] == 2
			)
			if g[1] == 3 then
				overlay.Shape = Enum.PartType.Cylinder
			end
		end
	end
	limb(
		"Smile",
		CFrame.new(0, 1.33, -0.445),
		Vector3.new(0.23, 0.04, 0.04),
		Color3.fromRGB(90, 55, 42),
		true
	)
	arm(-1, if row[4] == 4 then -134 else -8, 0)
	arm(
		1,
		if row[4] == 2 then 147 elseif row[4] == 4 then 134 else 8,
		if row[4] == 3 then 90 else 0
	)
end
function Preview.create(parent: Instance, f: any): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name, vp.Size, vp.BorderSizePixel = "ScenePreview", UDim2.fromScale(1, 1), 0
	local sunlight = math.clamp(math.sin((f.Light / 60 - 6) * math.pi / 12), 0, 1)
	vp.BackgroundColor3 = grade(
		if f.Zone == 1
			then Color3.fromRGB(57, 74, 101):Lerp(Color3.fromRGB(166, 205, 221), sunlight)
			else Color3.fromRGB(171, 159, 137),
		f.Filter
	)
	vp.Ambient = Color3.new(0.52, 0.55, 0.59):Lerp(Color3.new(0.78, 0.78, 0.76), sunlight)
	vp.LightColor = Color3.new(1, 0.93, 0.83)
	vp.LightDirection = Vector3.new(math.cos(f.Light / 1440 * math.pi * 2), -0.65, -0.7).Unit
	local world = Instance.new("WorldModel")
	world.Name, world.Parent = "SavedScene", vp
	local base = Instance.new("Part")
	base.Name, base.Size, base.Position, base.Anchored, base.Color =
		"Ground",
		Vector3.new(550, 0.2, 550),
		Vector3.new(0, f.GroundY / 10 - 0.1, 0),
		true,
		grade(color(f.Ground), f.Filter)
	base.TopSurface, base.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	base.Parent = world
	for _, row in f.Parts do
		local p: BasePart
		if row[1] == 4 then
			p = Instance.new("WedgePart")
		else
			local part = Instance.new("Part")
			if row[1] == 2 then
				part.Shape = Enum.PartType.Ball
			elseif row[1] == 3 then
				part.Shape = Enum.PartType.Cylinder
			end
			p = part
		end
		p.Name, p.Anchored, p.Color, p.Size =
			"CityDetail", true, grade(color(row[5]), f.Filter), vector(row[3], 10)
		p.CFrame = CFrame.new(vector(row[2], 10))
			* CFrame.fromOrientation(math.rad(row[4][1]), math.rad(row[4][2]), math.rad(row[4][3]))
		if row[6] > 0 then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType, mesh.MeshId, mesh.Scale =
				Enum.MeshType.FileMesh,
				"rbxassetid://" .. string.format("%.0f", row[6]),
				vector(row[7], 1000)
			if row[8] and row[8] > 0 then
				mesh.TextureId = "rbxassetid://" .. string.format("%.0f", row[8])
			end
			mesh.Parent = p
		end
		if p:IsA("Part") then
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		end
		p.Parent = world
	end
	for _, row in f.Actors do
		actor(world, row, f.Filter)
	end
	local cam = Instance.new("Camera")
	local data = f.Camera
	cam.FieldOfView, cam.CFrame =
		data[6],
		CFrame.new(data[1] / 10, data[2] / 10, data[3] / 10) * CFrame.fromOrientation(
			math.rad(data[5]),
			math.rad(data[4]),
			0
		)
	cam.Parent, vp.CurrentCamera = vp, cam
	vp.Parent = parent
	return vp
end
return Preview
