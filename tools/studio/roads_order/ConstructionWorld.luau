--!strict
-- Run in Edit. The building frame, crane and trailer use the reviewed city palette.
local Construction = {}
local v = Vector3.new
local concrete = Color3.fromRGB(162, 157, 146)
local iron = Color3.fromRGB(92, 107, 113)
local amber = Color3.fromRGB(220, 160, 63)

function Construction.install(city: Instance, palette: Instance)
	local site = city.Industrial.CityV3.Construction_008
	if site:FindFirstChild("RoadOrderYard") then
		return
	end
	local model = Instance.new("Model")
	model.Name = "RoadOrderYard"
	local function item(
		name: string,
		size: Vector3,
		pos: Vector3,
		material: Enum.Material,
		color: Color3,
		cf: CFrame?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf or CFrame.new(pos)
		p.Material, p.Color, p.CanTouch = material, color, false
		p.Parent = model
		return p
	end
	local function replica(name: string, pos: Vector3, scale: number, yaw: number)
		local src = assert(palette:FindFirstChild(name, true), name) :: Model
		local copy = src:Clone()
		copy:ScaleTo(copy:GetScale() * scale)
		local old, size = copy:GetBoundingBox()
		copy:PivotTo(
			CFrame.new(pos + v(0, size.Y / 2, 0))
				* CFrame.Angles(0, yaw, 0)
				* old.Rotation
				* old:ToObjectSpace(copy:GetPivot())
		)
		for _, p in copy:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanTouch = true, false
			end
		end
		copy.Parent = model
		return copy
	end
	item(
		"GravelPad",
		v(97, 0.24, 48),
		v(1650, 0.01, -368),
		Enum.Material.Pebble,
		Color3.fromRGB(136, 128, 111)
	)
	replica("In_Panel_Construction_Kit", v(1624, 0.14, -368), 0.61, math.rad(90))
	replica("In_Tower_Crane_Kb_405", v(1652, 0.16, -379), 0.45, math.rad(34))
	replica("cement_bag", v(1688, 0.18, -373), 1, 0)
	replica("hand_truck", v(1693, 0.18, -374), 0.95, 0.21)
	for i = 0, 4 do
		item(
			"HollowCoreSlab",
			v(8.4, 0.54, 3.1),
			v(1679, 0.55 + i * 0.81, -378.6),
			Enum.Material.Concrete,
			concrete
		)
		for _, x in { -2.65, 2.65 } do
			item(
				"TimberSpacer",
				v(0.4, 0.24, 3.25),
				v(1679 + x, 0.2 + i * 0.81, -378.6),
				Enum.Material.Wood,
				Color3.fromRGB(124, 92, 67)
			)
		end
	end
	for row = 0, 2 do
		for column = 0, 4 do
			item(
				"BrickBundle",
				v(1.32, 0.65, 2.5),
				v(1688 + column * 1.41 + (row % 2) * 0.25, 0.53 + 0.71 * row, -383),
				Enum.Material.Brick,
				Color3.fromRGB(157 + column * 4, 91 + row * 5, 67)
			)
		end
	end
	for i = 0, 3 do
		for _, x in { 1645, 1648 } do
			item(
				"ScaffoldUpright",
				v(0.2, 17, 0.2),
				v(x, 8.65, -381 + i * 5),
				Enum.Material.Metal,
				iron
			)
		end
	end
	for _, y in { 4, 10, 15 } do
		item(
			"WorkingPlatform",
			v(3.5, 0.25, 16),
			v(1646.5, y, -373.5),
			Enum.Material.WoodPlanks,
			concrete
		)
		item("Guardrail", v(0.16, 0.16, 16), v(1648, y + 2.3, -373.5), Enum.Material.Metal, iron)
	end
	for _, a in { { 1694, -383, 6.5 }, { 1685, -388, 4.9 } } do
		local mound = item(
			"Aggregate",
			v(a[3], 3.4, a[3] * 1.25),
			v(a[1], 0.5, a[2]),
			Enum.Material.Sand,
			Color3.fromRGB(170, 151, 108)
		)
		mound.Shape = Enum.PartType.Ball
	end
	for _, a in
		{ { 1602, -368, 0.24, 47 }, { 1624, -392, 44, 0.24 }, { 1667, -392, 41, 0.24 }, {
			1621,
			-344,
			39,
			0.24,
		} }
	do
		item(
			"SiteFence",
			v(a[3], 5.5, a[4]),
			v(a[1], 2.9, a[2]),
			Enum.Material.CorrodedMetal,
			Color3.fromRGB(106, 128, 124)
		)
	end
	local mixer = item(
		"MixerDrum",
		v(3.1, 3.6, 3.1),
		v(1692, 2.45, -379),
		Enum.Material.Metal,
		amber,
		CFrame.new(1692, 2.45, -379) * CFrame.Angles(0, 0.4, 0.82)
	)
	mixer.Shape = Enum.PartType.Cylinder
	item("MixerStand", v(3.6, 0.35, 2.1), v(1692, 0.95, -379), Enum.Material.Metal, iron)
	for _, x in { -1.35, 1.35 } do
		local wheel = item(
			"MixerWheel",
			v(0.3, 1.25, 1.25),
			v(1692 + x, 0.71, -379),
			Enum.Material.Rubber,
			iron
		)
		wheel.Shape = Enum.PartType.Cylinder
	end
	local board = item(
		"EntranceBoard",
		v(8, 3.3, 0.23),
		v(1697, 5, -368),
		Enum.Material.Metal,
		Color3.fromRGB(41, 74, 77),
		CFrame.new(1697, 5, -368) * CFrame.Angles(0, math.rad(-70), 0)
	)
	for _, dx in { -3.4, 3.4 } do
		item(
			"BoardPost",
			v(0.22, 4, 0.22),
			(board.CFrame * CFrame.new(dx, -3, 0)).Position,
			Enum.Material.Metal,
			iron
		)
	end
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.PixelsPerStud, gui.SizingMode =
			face, 65, Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency, label.Size, label.Font, label.TextScaled, label.TextColor3, label.Text =
			1,
			UDim2.fromScale(0.94, 0.85),
			Enum.Font.GothamBold,
			true,
			Color3.fromRGB(250, 246, 226),
			"СТРОИТЕЛЬНЫЙ\nУЧАСТОК"
		label.Position = UDim2.fromScale(0.03, 0.075)
		label.Parent = gui
	end
	item(
		"TruckApron",
		v(18, 0.2, 9),
		v(1703, 0.035, -361),
		Enum.Material.Asphalt,
		Color3.fromRGB(102, 102, 94),
		CFrame.new(1703, 0.035, -361) * CFrame.Angles(0, 0.29, 0)
	)
	model.Parent = site
	return #model:GetDescendants()
end
return Construction
