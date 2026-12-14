--!strict

-- Reused original static showroom model. No Seat, controller, constraints or new
-- vehicle physics assembly is created; gameplay still uses the outdoor terminal.
local Meshes = require(script.Parent.MeshLibrary)
local Details = {}
function Details.create(entry: any, frame: CFrame, visual: Model)
	if entry.Asset ~= "CarShowroom" and entry.Asset ~= "DrivingSchool" then
		return
	end
	local function paving(name: string, size: Vector3, pose: CFrame, material: Enum.Material)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanTouch = name, true, false
		p.Size, p.CFrame, p.Material, p.Color, p.Parent =
			size, pose, material, Color3.fromRGB(112, 118, 114), visual
		return p
	end
	-- The existing six personal slots need an actual turning aisle to reach the
	-- central service exit. Otherwise a normal turn clips the grass between lot
	-- and road. The existing street rail retains its opening only at the exit.
	if entry.Asset == "CarShowroom" then
		paving(
			"PersonalParkingTurningAisle",
			Vector3.new(140, 0.16, 20),
			CFrame.new(195, 0.12, 52),
			Enum.Material.Asphalt
		)
		paving(
			"DealerForecourt",
			Vector3.new(66, 0.14, 15),
			frame * CFrame.new(0, 0.12, -25.5),
			Enum.Material.Pavement
		)
		for _, origin in { { 157, 1 }, { 233, -1 } } do
			local x, side = origin[1], origin[2]
			local shaft = paving(
				"ExitArrow",
				Vector3.new(7, 0.025, 0.3),
				CFrame.new(x, 0.22, 54),
				Enum.Material.SmoothPlastic
			)
			shaft.Color, shaft.CanCollide, shaft.CanQuery =
				Color3.fromRGB(230, 228, 206), false, false
			for _, z in { -1, 1 } do
				local arrow = paving(
					"ExitArrowHead",
					Vector3.new(3, 0.025, 0.3),
					CFrame.new(x + side * 2.4, 0.22, 54 + z * 0.9)
						* CFrame.Angles(0, side * z * math.pi / 4, 0),
					Enum.Material.SmoothPlastic
				)
				arrow.Color, arrow.CanCollide, arrow.CanQuery = shaft.Color, false, false
			end
		end
	else
		paving(
			"SchoolForecourt",
			Vector3.new(47, 0.14, 12),
			frame * CFrame.new(0, 0.12, -20),
			Enum.Material.Pavement
		)
	end
	-- These two closed display fronts need clear shop glazing rather than the
	-- dark residential window tint; only the building's existing mesh is touched.
	for _, object in visual:GetDescendants() do
		if object:IsA("MeshPart") and object.Material == Enum.Material.Glass then
			object.Transparency, object.Reflectance = 0.72, 0.03
		end
	end
	for _, x in { -12, 12 } do
		local anchor = Instance.new("Part")
		anchor.Name, anchor.Anchored, anchor.Transparency = "InstitutionFill", true, 1
		anchor.CanCollide, anchor.CanQuery, anchor.CanTouch = false, false, false
		anchor.Size, anchor.CFrame, anchor.Parent =
			Vector3.one * 0.1, frame * CFrame.new(x, 11, 0), visual
		local light = Instance.new("PointLight")
		light.Brightness, light.Range, light.Shadows = 1.1, 24, false
		light.Color, light.Parent = Color3.fromRGB(248, 240, 219), anchor
	end
	if entry.Asset ~= "CarShowroom" then
		return
	end
	Meshes.prepareAll({ "VolnaBody", "CarWheel" })
	local display = Instance.new("Model")
	display.Name, display.Parent = "ShowroomDisplayCar", visual
	display:SetAttribute("SceneryOnly", true)
	-- Platform top1.775 + tire radius1.5 + wheel offset1.15 = root4.425.
	local pose = frame * CFrame.new(-10, 4.45, 0) * CFrame.Angles(0, math.rad(-18), 0)
	local body = Meshes.place("VolnaBody", display, pose)
	Meshes.tint(body, "VehiclePaint", Color3.fromRGB(72, 107, 119))
	for _, side in { -1, 1 } do
		for _, axle in { -1, 1 } do
			Meshes.place("CarWheel", display, pose * CFrame.new(side * 3.6, -1.15, axle * 4))
		end
	end
end
return Details
