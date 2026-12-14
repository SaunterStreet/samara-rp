--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DefaultConfig = require(ReplicatedStorage.Shared.vehicle.VehicleConfig)
local Appearance = require(script.Parent.VehicleAppearance)

local VehicleFactory = {}

local Types = require(ReplicatedStorage.Shared.vehicle.VehicleTypes)
export type Wheel = Types.Wheel
export type Vehicle = Types.Vehicle

local function part(model: Model, name: string, size: Vector3, frame: CFrame): Part
	local result = Instance.new("Part")
	result.Name = name
	result.Size = size
	result.CFrame = frame
	result.TopSurface = Enum.SurfaceType.Smooth
	result.BottomSurface = Enum.SurfaceType.Smooth
	result.CollisionGroup = "RPVehicle"
	result.Parent = model
	return result
end

local function weld(chassis: BasePart, child: BasePart)
	local joint = Instance.new("WeldConstraint")
	joint.Part0 = chassis
	joint.Part1 = child
	joint.Parent = child
end

function VehicleFactory.create(
	parent: Instance,
	origin: CFrame,
	config: DefaultConfig.Definition?,
	appearance: any?
): Vehicle
	Appearance.prepare(false, appearance) -- bake before any physical assembly is published
	local cfg = config or DefaultConfig
	local model = Instance.new("Model")
	model.Name = cfg.ModelName
	model:SetAttribute("VehicleKernel", "ArcadeRaycastV1")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local size = cfg.ChassisSize
	local chassis = part(model, "Chassis", size, origin)
	chassis.Color = Color3.fromRGB(56, 112, 165)
	local coreMass = cfg.ChassisMass * (1 - cfg.BallastFraction)
	chassis.CustomPhysicalProperties =
		PhysicalProperties.new(coreMass / (size.X * size.Y * size.Z), 0.3, 0, 100, 100)
	chassis.RootPriority = 127
	model.PrimaryPart = chassis

	local ballastSize = Vector3.new(size.X * 0.8, 0.4, size.Z * 0.8)
	local ballast = part(model, "Ballast", ballastSize, origin * CFrame.new(cfg.CenterOfMassOffset))
	ballast.Transparency = 1
	ballast.CanCollide = false
	ballast.CanTouch = false
	ballast.CustomPhysicalProperties = PhysicalProperties.new(
		cfg.ChassisMass * cfg.BallastFraction / (ballastSize.X * ballastSize.Y * ballastSize.Z),
		0.3,
		0
	)
	weld(chassis, ballast)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 0.6, 2)
	seat.CFrame = origin * CFrame.new(cfg.DriverOffset)
	seat.CanCollide = false
	seat.Massless = true
	seat.CollisionGroup = "RPVehicle"
	seat.HeadsUpDisplay = false
	seat.Disabled = true
	seat.Torque = 0
	seat.MaxSpeed = 0
	seat.TurnSpeed = 0
	seat.Parent = model
	weld(chassis, seat)

	-- Original cosmetic shell: massless, no collision/query, same physical assembly and tuning.
	for _, detail in
		{
			{
				"Cabin",
				Vector3.new(4.7, 2.1, 5),
				Vector3.new(0, 1.5, 1),
				Color3.fromRGB(81, 121, 139),
			},
			{
				"Roof",
				Vector3.new(4.9, 0.25, 5.3),
				Vector3.new(0, 2.7, 1),
				Color3.fromRGB(59, 98, 120),
			},
			{
				"LeftHeadlight",
				Vector3.new(1.5, 0.45, 0.2),
				Vector3.new(-1.7, 0.1, -6.1),
				Color3.fromRGB(240, 225, 177),
			},
			{
				"RightHeadlight",
				Vector3.new(1.5, 0.45, 0.2),
				Vector3.new(1.7, 0.1, -6.1),
				Color3.fromRGB(240, 225, 177),
			},
			{
				"RearLights",
				Vector3.new(4.7, 0.35, 0.2),
				Vector3.new(0, 0, 6.1),
				Color3.fromRGB(190, 60, 49),
			},
		}
	do
		local visual = part(
			model,
			detail[1] :: string,
			detail[2] :: Vector3,
			origin * CFrame.new(detail[3] :: Vector3)
		)
		visual.Color = detail[4] :: Color3
		visual.Massless, visual.CanCollide, visual.CanTouch, visual.CanQuery =
			true, false, false, false
		weld(chassis, visual)
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EnterDriver"
	prompt.ActionText = L10n.source("Text.c9f9f04f1028")
	prompt.ObjectText = L10n.source("Text.9f1df73aa2e6")
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 12
	prompt.Parent = seat

	local wheels: { Wheel } = {}
	for _, axle in cfg.Axles do
		for _, side in { -1, 1 } do
			local front = axle.Steering
			local name = axle.Name .. (if side < 0 then "Left" else "Right")
			local mount = Vector3.new(side * cfg.TrackWidth / 2, 0, axle.Z)
			local initial =
				CFrame.new(mount - Vector3.yAxis * (cfg.SuspensionRestLength - cfg.SuspensionSag))
			local visual = part(
				model,
				name .. "Wheel",
				Vector3.new(cfg.WheelWidth, cfg.WheelRadius * 2, cfg.WheelRadius * 2),
				origin * initial
			)
			visual.Shape = Enum.PartType.Cylinder
			visual.Color = Color3.fromRGB(35, 37, 40)
			visual.Massless = true
			visual.CanCollide = false
			visual.CanTouch = false
			visual.CanQuery = false
			-- One rigid assembly: these joints animate visual wheels, not separate solver bodies.
			local joint = Instance.new("Motor6D")
			joint.Name = "WheelVisual"
			joint.Part0 = chassis
			joint.Part1 = visual
			joint.C0 = initial
			joint.Parent = visual

			local attachment = Instance.new("Attachment")
			attachment.Name = name .. "Contact"
			attachment.Position = mount
			attachment.Parent = chassis
			local force = Instance.new("VectorForce")
			force.Name = name .. "GroundForce"
			force.Attachment0 = attachment
			force.RelativeTo = Enum.ActuatorRelativeTo.World
			force.ApplyAtCenterOfMass = false
			force.Force = Vector3.zero
			force.Parent = chassis
			table.insert(wheels, {
				name = name,
				mount = mount,
				front = front,
				driven = axle.Driven,
				visual = visual,
				joint = joint,
				attachment = attachment,
				force = force,
				length = cfg.SuspensionRestLength,
				spin = 0,
				steering = 0,
				grounded = false,
			})
		end
	end
	local car = { model = model, chassis = chassis, seat = seat, prompt = prompt, wheels = wheels }
	local ok, problem = pcall(function()
		model.Parent = parent
		chassis:SetNetworkOwner(nil)
		Appearance.apply(car, false, appearance)
	end)
	if not ok then
		model:Destroy()
		error(problem)
	end
	return car
end

return VehicleFactory
