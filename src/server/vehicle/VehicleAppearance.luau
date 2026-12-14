--!strict

local Meshes = require(script.Parent.Parent.world.MeshLibrary)
local Appearance = {}

function Appearance.prepare(bike: boolean, appearance: any?)
	Meshes.prepareAll({
		if bike then "DeliveryMopedBody" elseif appearance then appearance.Asset else "VolnaBody",
		if bike then "MopedWheel" else "CarWheel",
	})
end

function Appearance.apply(car: any, bike: boolean, appearance: any?)
	local mass = car.chassis.AssemblyMass
	local asset = if appearance then appearance.Asset else ""
	car.model:SetAttribute(
		"WheelStyle",
		if asset == "VolnaClassicBody"
			then "Classic"
			elseif asset == "YantarHatchBody" then "Hatch"
			elseif asset == "VolnaSedanBody" then "Alloy"
			elseif asset == "KurganVanBody" then "Utility"
			else "Steel"
	)
	for _, object in car.model:GetChildren() do
		if object:IsA("BasePart") then
			object.Transparency = 1
		end
	end
	local shell = Meshes.attach(
		if bike then "DeliveryMopedBody" elseif appearance then appearance.Asset else "VolnaBody",
		car.model,
		car.chassis
	)
	if not bike then
		Meshes.tint(
			shell,
			"VehiclePaint",
			if appearance then appearance.Paint else Color3.fromRGB(51, 109, 105)
		)
	end
	if not bike then
		for name, x in { Left = -1.85, Right = -0.65 } do
			local grip = Instance.new("Attachment")
			grip.Name = "CabinHand" .. name
			grip.Position = Vector3.new(x, 1.68, -1.62)
			grip.Parent = car.chassis
		end
	end
	for _, wheel in car.wheels do
		wheel.visual.Transparency = 1
		local visual =
			Meshes.attach(if bike then "MopedWheel" else "CarWheel", car.model, wheel.visual)
		visual:SetAttribute("VehicleVisualRole", "Wheel")
		for _, p in visual:GetDescendants() do
			if p:IsA("BasePart") then
				p:SetAttribute("VehicleWheelArt", true)
			end
		end
	end
	car.model:SetAttribute(
		"VisualLibrary",
		if shell:GetAttribute("CreatorStoreArt") then "CreatorStoreMVP" else "SamaraBlenderV1"
	)
	car.model:SetAttribute("VisualMassDifference", car.chassis.AssemblyMass - mass)
	assert(math.abs(car.chassis.AssemblyMass - mass) < 0.001, "Visual shell changed physical mass")
end

return Appearance
