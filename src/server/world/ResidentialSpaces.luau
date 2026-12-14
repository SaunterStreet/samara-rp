--!strict

-- One reusable, traversable entrance type. Apartments remain closed scenery.
local Spaces = {}
function Spaces.supports(entry: any): boolean
	return entry.Asset == "PanelFive"
		or entry.Asset == "ModernCourt"
		or entry.Asset == "PrivateDuplex"
end
function Spaces.create(entry: any, frame: CFrame, visual: Model, part: any, proxy: any)
	local function box(name: string, position: Vector3, size: Vector3)
		local p = proxy(entry.Id .. name, size, frame * CFrame.new(position))
		p.Parent = visual
	end
	if entry.Asset == "ModernCourt" then
		for _, volume in { { -20, 0, 22, 28, 53.8 }, { 20, 2, 22, 24, 45 }, { 0, 1, 18, 22, 49.4 } } do
			box(
				"ClosedWing",
				Vector3.new(volume[1], volume[5] / 2, volume[2]),
				Vector3.new(volume[3], volume[5], volume[4])
			)
		end
		return
	elseif entry.Asset == "PrivateDuplex" then
		for _, side in { -1, 1 } do
			box("ClosedCottage", Vector3.new(side * 17, 8.9, 0), Vector3.new(24, 17, 24))
		end
		return
	end
	visual:SetAttribute("AccessibleInterior", "ResidentialEntrance")
	box("UpperFloors", Vector3.new(0, (entry.H + 9.6) / 2, 0), Vector3.new(62, entry.H - 9.6, 28))
	for _, span in { { -31, -15.78 }, { -7.78, 31 } } do
		box(
			"EntranceSide",
			Vector3.new((span[1] + span[2]) / 2, 4.9, 0),
			Vector3.new(span[2] - span[1], 9.4, 28)
		)
	end
	box("EntranceFloor", Vector3.new(-11.78, 0.13, 0), Vector3.new(8, 0.26, 28))
	box("EntranceCeiling", Vector3.new(-11.78, 9.45, 0), Vector3.new(8, 0.22, 28))
	for _, z in { -8, 8 } do
		local lamp = part(
			entry.Id .. "EntryLight",
			Vector3.new(0.1, 0.1, 0.1),
			frame * CFrame.new(-11.78, 8.8, z),
			Color3.fromRGB(239, 223, 187),
			nil,
			false
		)
		lamp.Transparency, lamp.Parent = 1, visual
		local light = Instance.new("PointLight")
		light.Brightness, light.Range, light.Shadows = 0.55, 15, false
		light.Color, light.Parent = Color3.fromRGB(246, 229, 199), lamp
	end
end
return Spaces
