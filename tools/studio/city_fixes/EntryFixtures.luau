--!strict
-- Reuse previously imported hardware. No mesh creates a second building shell.
local Fixtures = {}
local doorColors = {
	Color3.fromRGB(61, 83, 84),
	Color3.fromRGB(81, 83, 70),
	Color3.fromRGB(79, 64, 62),
	Color3.fromRGB(70, 86, 101),
	Color3.fromRGB(71, 69, 73),
	Color3.fromRGB(83, 88, 81),
	Color3.fromRGB(74, 82, 82),
}
local function copied(
	source: Instance,
	name: string,
	parent: Instance,
	position: CFrame,
	size: Vector3?,
	color: Color3?
): MeshPart
	local raw = assert(source:FindFirstChild(name, true), source.Name .. " / " .. name) :: MeshPart
	local p = raw:Clone()
	for _, child in p:GetChildren() do
		if not child:IsA("SurfaceAppearance") then
			child:Destroy()
		end
	end
	p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery = true, false, false, false
	p.CFrame = position
	if size then
		p.Size = size
	end
	if color then
		local appearance = p:FindFirstChildOfClass("SurfaceAppearance")
		if appearance then
			appearance.Color = color
		else
			p.Color = color
		end
	end
	p:SetAttribute("PaletteMesh", source.Name .. "/" .. name)
	p:SetAttribute("FacadeDetail", true)
	p.Parent = parent
	return p
end

local function label(
	gui: SurfaceGui,
	msg: string,
	box: UDim2,
	pos: UDim2,
	font: Enum.Font,
	col: Color3
)
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Text, text.TextColor3, text.Font, text.TextScaled = msg, col, font, true
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.Size, text.Position, text.Parent = box, pos, gui
end

local signColors: { [string]: Color3 } = {
	Cafe = Color3.fromRGB(95, 56, 46),
	Dealer = Color3.fromRGB(33, 61, 78),
	Postal = Color3.fromRGB(39, 73, 112),
	Police = Color3.fromRGB(38, 57, 85),
	Clinic = Color3.fromRGB(43, 99, 91),
	Grocery = Color3.fromRGB(36, 104, 63),
	Mechanic = Color3.fromRGB(118, 56, 39),
	Fuel = Color3.fromRGB(102, 45, 46),
	School = Color3.fromRGB(44, 78, 117),
}

function Fixtures.sign(
	parent: Instance,
	name: string,
	cf: CFrame,
	width: number,
	height: number,
	title: string,
	sub: string?,
	key: string?
)
	-- A transparent, noninteractive GUI carrier draws only the wall plaque. It adds no mesh or collision.
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.Transparency = name, true, 1
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Size, p.CFrame = Vector3.new(width, height, 0.04), cf
	p:SetAttribute("FacadeDetail", true)
	p.Parent = parent
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.SizingMode =
		"Надпись", Enum.NormalId.Back, Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud, gui.MaxDistance, gui.LightInfluence, gui.AlwaysOnTop =
		76, if key then 190 else 90, 0.28, false
	gui.Parent = p
	local back = Instance.new("Frame")
	back.Size, back.BorderSizePixel, back.BackgroundColor3 =
		UDim2.fromScale(1, 1), 0, signColors[key or ""] or Color3.fromRGB(45, 67, 75)
	back.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color, stroke.Thickness, stroke.ApplyStrokeMode =
		Color3.fromRGB(223, 216, 187), 3, Enum.ApplyStrokeMode.Border
	stroke.Parent = back
	local warm = Color3.fromRGB(249, 244, 219)
	if sub and sub ~= "" then
		label(
			gui,
			title,
			UDim2.fromScale(0.92, 0.52),
			UDim2.fromScale(0.04, 0.05),
			Enum.Font.GothamBold,
			warm
		)
		label(
			gui,
			sub,
			UDim2.fromScale(0.91, 0.28),
			UDim2.fromScale(0.045, 0.64),
			Enum.Font.GothamMedium,
			Color3.fromRGB(223, 223, 207)
		)
	else
		label(
			gui,
			title,
			UDim2.fromScale(0.9, 0.81),
			UDim2.fromScale(0.05, 0.08),
			Enum.Font.GothamBold,
			warm
		)
	end
	return p
end

function Fixtures.porch(palette: Instance, parent: Instance, frame: CFrame, tone: number): MeshPart
	local cabin = palette.Buildings.Night_site_cabin
	local power = palette.Buildings.In_Soviet_Electrical_Substation_Old
	-- Imported leaf/frame from a service entrance; separate original latch, glass canopy, braces, stone and sconce.
	local door = copied(
		power,
		"Service_Door",
		parent,
		frame * CFrame.new(0, 3.86, 0.18),
		Vector3.new(3.98, 7.30, 0.18),
		doorColors[tone]
	)
	door.Name = "DoorLeaf"
	local trim = copied(
		power,
		"Service_Door_Frame",
		parent,
		frame * CFrame.new(0, 3.95, 0.20),
		Vector3.new(4.20, 7.62, 0.19),
		Color3.fromRGB(172, 169, 151)
	)
	trim.Name = "DoorFrame"
	local latch = copied(
		cabin,
		"F_14_00",
		parent,
		frame * CFrame.new(1.37, 3.49, 0.36),
		Vector3.new(0.43, 0.50, 0.30),
		nil
	)
	latch.Name = "DoorHandle"
	local sill = copied(
		cabin,
		"F_02_00",
		parent,
		frame * CFrame.new(0, 0.23, 1.27),
		Vector3.new(5.8, 0.34, 2.62),
		nil
	)
	sill.Name = "Stoop"
	sill.CanCollide = true
	sill.CanQuery = true
	local hood = copied(
		cabin,
		"F_20_00",
		parent,
		frame * CFrame.new(0, 8.40, 1.12),
		Vector3.new(5.82, 0.13, 2.55),
		nil
	)
	hood.Name = "Canopy"
	hood.Transparency = 0.16
	local iron = copied(
		cabin,
		"F_21_00",
		parent,
		frame * CFrame.new(0, 8.54, 1.04),
		Vector3.new(5.86, 1.45, 2.60),
		nil
	)
	iron.Name = "CanopySupports"
	local light = palette.Street.security_light
	local shell = copied(
		light,
		"security_light",
		parent,
		frame * CFrame.new(2.70, 6.96, 0.37),
		Vector3.new(0.70, 0.87, 0.84),
		nil
	)
	shell.Name = "PorchLight"
	local lens = copied(
		light,
		"security_light_glass",
		parent,
		frame * CFrame.new(2.70, 6.48, 0.30),
		Vector3.new(0.65, 0.42, 0.64),
		nil
	)
	lens.Name = "PorchLightGlass"
	lens.Material = Enum.Material.Neon
	lens.Color = Color3.fromRGB(255, 227, 175)
	return door
end

-- The roof stand uses the cabin's original upright metal profile, seated through the roof skin.
function Fixtures.signUpright(
	palette: Instance,
	parent: Instance,
	at: CFrame,
	height: number,
	name: string
): MeshPart
	local pole = copied(
		palette.Buildings.Night_site_cabin,
		"F_04_00",
		parent,
		at,
		Vector3.new(0.27, height, 0.32),
		Color3.fromRGB(76, 80, 77)
	)
	pole.Name = name
	return pole
end

function Fixtures.shutter(
	palette: Instance,
	parent: Instance,
	cf: CFrame,
	width: number,
	height: number
)
	local roll = copied(
		palette.Street.rollershutter_door,
		"rollershutter_door",
		parent,
		cf,
		Vector3.new(width, height, 0.54),
		nil
	)
	roll.Name = "ServiceBayDoor"
end
return Fixtures
