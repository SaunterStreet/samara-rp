--!strict
-- Original static review set. No gameplay, remotes, downloaded art or real brands.
local Art = {}
local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position, p.Color = name, size, position, color
	p.Anchored, p.CanCollide, p.Material = true, false, material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function model(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name, m.Parent = name, parent
	return m
end
function Art.captureAvatar(player: Player, assets: Instance): Model
	local character = player.Character or player.CharacterAdded:Wait()
	local previous = character.Archivable
	character.Archivable = true
	local clone = character:Clone()
	character.Archivable = previous
	assert(clone, "Player avatar could not be cloned for the preview")
	local old = assets:FindFirstChild("PlayerAvatar")
	if old then
		old:Destroy()
	end
	clone.Name = "PlayerAvatar"
	for _, v in clone:GetDescendants() do
		if v:IsA("BaseScript") or v:IsA("ModuleScript") or v:IsA("Animator") then
			v:Destroy()
		elseif v:IsA("BasePart") then
			v.Anchored, v.CanCollide, v.LocalTransparencyModifier = true, false, 0
		end
	end
	clone:PivotTo(CFrame.identity)
	clone.Parent = assets
	return clone
end
function Art.viewport(
	parent: Instance,
	assets: Instance?,
	kind: string,
	x: number,
	y: number,
	w: number,
	h: number,
	paintIndex: number?
): ViewportFrame
	local v = Instance.new("ViewportFrame")
	v.Name, v.Position, v.Size =
		"Illustration_" .. kind, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	v.BackgroundColor3, v.BorderSizePixel = Color3.fromHex("DBE9FF"), 0
	v.Ambient, v.LightColor, v.LightDirection =
		Color3.fromRGB(205, 215, 215), Color3.new(1, 1, 1), Vector3.new(-1, -2, -3)
	v.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius, corner.Parent = UDim.new(0, 20), v
	local world = Instance.new("WorldModel")
	world.Parent = v
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	camera.Parent = v
	v.CurrentCamera = camera
	if kind == "Car" then
		local source = assets and assets:FindFirstChild("Volna")
		if source then
			local car = source:Clone()
			car.Parent = world
			for _, p in car:GetDescendants() do
				if p:IsA("MeshPart") then
					p.DoubleSided = true -- Review rendering only; existing game assets are untouched.
					local paint = assets
						and assets:GetAttribute("Paint" .. tostring(paintIndex or 1))
					if
						p:GetAttribute("TintGroup") == "VehiclePaint"
						and type(paint) == "string"
					then
						p.TextureID = paint
					end
				end
			end
		end
		part(
			world,
			"Podium",
			Vector3.new(20, 0.4, 24),
			Vector3.new(0, -1.5, 0),
			Color3.fromHex("C9DBFA")
		)
		camera.CFrame = CFrame.lookAt(Vector3.new(22, 12, -28), Vector3.new(0, 2, 0))
	else
		local source = assets and assets:FindFirstChild("PlayerAvatar")
		assert(source and source:IsA("Model"), "Preview requires the actual player avatar")
		local resident = source:Clone()
		resident.Parent = world
		local box, size = resident:GetBoundingBox()
		local center = box.Position
		local distance = math.max(size.Y, size.X / (w / h))
			/ (2 * math.tan(math.rad(camera.FieldOfView / 2)))
			* 1.12
		if kind == "Photo" then
			local head = resident:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				center = head.Position - Vector3.new(0, 0.35, 0)
				distance = 5.5
			end
		end
		part(
			world,
			"PhotoBackdrop",
			Vector3.new(20, 25, 0.2),
			Vector3.new(0, 2, 4),
			Color3.fromHex("BCD7FF")
		)
		camera.CFrame = CFrame.lookAt(center + Vector3.new(0, 0.1, -distance), center)
	end
	return v
end
function Art.world(parent: Instance, assets: Instance?): (Model, Camera, { BasePart })
	local m = model(parent, "SamaraUIReviewSet")
	local origin = Vector3.new(10000, 0, 10000)
	local function p(name: string, size: Vector3, pos: Vector3, color: string): Part
		return part(m, name, size, pos, Color3.fromHex(color))
	end
	p("Square", Vector3.new(160, 0.5, 120), Vector3.new(0, -0.3, 0), "D8DCD2")
	p("Road", Vector3.new(160, 0.1, 20), Vector3.new(0, 0.05, -14), "647581")
	p("Walkway", Vector3.new(160, 0.25, 15), Vector3.new(0, 0.2, 4), "E7DED0")
	p("Curb", Vector3.new(160, 0.5, 0.5), Vector3.new(0, 0.4, -3), "F6F0E4")
	for x = -60, 60, 10 do
		p("LaneDash", Vector3.new(5, 0.04, 0.18), Vector3.new(x, 0.12, -14), "F4EEE0")
	end
	for x = -60, 60, 4 do
		p("PavingSeam", Vector3.new(0.04, 0.02, 14), Vector3.new(x, 0.335, 4), "C6C4BB")
	end
	local function building(x: number, name: string, facade: string)
		p(name, Vector3.new(23, 18, 18), Vector3.new(x, 9, 23), facade)
		p("Roof", Vector3.new(25, 0.6, 20), Vector3.new(x, 18.3, 23), "F4F1E5")
		p("Cornice", Vector3.new(24, 0.4, 19), Vector3.new(x, 12, 23), "F4F1E5")
		for _, dx in { -7, 0, 7 } do
			p("Window", Vector3.new(3.6, 4, 0.16), Vector3.new(x + dx, 15, 13.9), "6396A0")
			p("WindowFrame", Vector3.new(0.14, 4, 0.2), Vector3.new(x + dx, 15, 13.78), "FFFFFF")
		end
		p("DoorFrame", Vector3.new(5.2, 8, 0.5), Vector3.new(x, 4, 13.7), "F6F0E4")
		p("GlassDoor", Vector3.new(4.3, 7, 0.2), Vector3.new(x, 3.7, 13.3), "47777E")
		p("Handle", Vector3.new(0.1, 1.1, 0.2), Vector3.new(x + 0.9, 4, 13.1), "DBDFD6")
		p("Awning", Vector3.new(21, 0.45, 3), Vector3.new(x, 9, 12), "2F6BFF")
		p("SignBoard", Vector3.new(15, 2.2, 0.3), Vector3.new(x, 10.6, 13.55), "F8F7EE")
		local sign = m:FindFirstChild("SignBoard")
		if sign and sign:IsA("BasePart") then
			sign.Name = "Sign_" .. name
		end
	end
	building(-36, "ПАСПОРТНЫЙ СТОЛ", "E3DDC8")
	building(0, "ГОРОДСКОЙ БАНК", "DBE5DF")
	building(36, "ПОСЫЛКА • КУРЬЕРЫ", "E9D5C3")
	for _, v in m:GetChildren() do
		if v:IsA("BasePart") and string.sub(v.Name, 1, 5) == "Sign_" then
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.SizingMode, gui.PixelsPerStud =
				Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60
			gui.Parent = v
			local t = Instance.new("TextLabel")
			t.Size, t.BackgroundTransparency = UDim2.fromScale(1, 1), 1
			t.Text, t.TextColor3, t.Font, t.TextSize =
				string.sub(v.Name, 6), Color3.fromHex("19343E"), Enum.Font.Nunito, 29
			t.Parent = gui
		end
	end
	for _, x in { -47, 46 } do
		p("TreeTrunk", Vector3.new(0.8, 7, 0.8), Vector3.new(x, 3.5, 9), "8C7258")
		local crown = p("TreeCrown", Vector3.new(9, 10, 9), Vector3.new(x, 10, 9), "88AF8C")
		crown.Shape = Enum.PartType.Ball
		p("Planter", Vector3.new(8, 1, 8), Vector3.new(x, 0.6, 9), "E9E3D4")
	end
	for _, x in { -15, 15 } do
		p("BenchSeat", Vector3.new(6, 0.3, 1.5), Vector3.new(x, 1.4, 9), "A88F6E")
		p("BenchBack", Vector3.new(6, 1.3, 0.3), Vector3.new(x, 2, 9.7), "A88F6E")
		for _, dx in { -2, 2 } do
			p("BenchFoot", Vector3.new(0.25, 1.3, 1.1), Vector3.new(x + dx, 0.65, 9), "536B75")
		end
	end
	local source = assets and assets:FindFirstChild("Volna")
	if source and source:IsA("Model") then
		local car = source:Clone()
		car:PivotTo(CFrame.new(0, 0, -14) * CFrame.Angles(0, math.pi / 2, 0))
		car.Parent = m
	end
	local anchors = {}
	for i, v in { Vector3.new(-36, 3, 10), Vector3.new(36, 3, 10), Vector3.new(0, 3, -14) } do
		local a = p("Marker" .. i, Vector3.new(0.2, 0.2, 0.2), v, "FFFFFF")
		a.Transparency = 1
		table.insert(anchors, a)
	end
	m.WorldPivot = CFrame.identity
	m:PivotTo(CFrame.new(origin))
	local camera = Instance.new("Camera")
	camera.Name = "UIReviewCamera"
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 53
	camera.CFrame = CFrame.lookAt(origin + Vector3.new(0, 27, -82), origin + Vector3.new(0, 5, 7))
	camera.Parent = m
	return m, camera, anchors
end
return Art
