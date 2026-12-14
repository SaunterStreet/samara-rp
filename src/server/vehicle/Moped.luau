--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Independent, intentionally simple delivery e-bike. Does not use or retune passenger-car physics.
local Moped = {}
local Appearance = require(script.Parent.VehicleAppearance)

function Moped.create(parent: Instance, origin: CFrame, name: string): any
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	model:SetAttribute("VehicleKernel", "DeliveryBikeV1")
	local function part(
		label: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		core: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = label, size, origin * offset, color
		p.CollisionGroup, p.Massless = "RPVehicle", not core
		p.CanCollide, p.CanTouch, p.CanQuery = core == true, false, core == true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local orange, dark = Color3.fromRGB(226, 143, 65), Color3.fromRGB(35, 47, 51)
	local body = part("Chassis", Vector3.new(1.2, 0.6, 4.6), CFrame.identity, orange, true)
	body.CustomPhysicalProperties = PhysicalProperties.new(12, 0.3, 0)
	body.RootPriority, model.PrimaryPart = 127, body
	local function attach(p: BasePart)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = body, p, p
	end
	attach(part("Battery", Vector3.new(0.8, 1.1, 2), CFrame.new(0, 0.7, 0), dark))
	attach(part("HandleStem", Vector3.new(0.2, 2, 0.2), CFrame.new(0, 1.4, -1.8), dark))
	attach(part("Handlebar", Vector3.new(2.5, 0.2, 0.2), CFrame.new(0, 2.4, -1.8), dark))
	attach(part("ParcelBox", Vector3.new(1.8, 1.3, 1.6), CFrame.new(0, 1.3, 1.7), orange))
	local seat = Instance.new("VehicleSeat")
	seat.Name, seat.Size, seat.CFrame =
		"DriverSeat", Vector3.new(1.5, 0.4, 1.5), origin * CFrame.new(0, 0.5, 0.2)
	seat.Massless, seat.CanCollide, seat.CanTouch = true, false, false
	seat.CollisionGroup, seat.HeadsUpDisplay = "RPVehicle", false
	seat.MaxSpeed, seat.Torque, seat.TurnSpeed = 0, 0, 0
	seat.Parent = model
	attach(seat)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText =
		"EnterDriver", L10n.source("Text.6b00320fa4ee"), L10n.source("Text.5255b6eb18a2")
	prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight =
		Enum.KeyCode.F, 12, false
	prompt.Parent = seat
	-- Replicated presentation targets, not physical constraints or extra forces.
	local poseTargets = {}
	for _, side in { -1, 1 } do
		local target = {}
		for targetName, position in
			{
				Grip = Vector3.new(side * 1.05, 2.1, -1.1),
				Peg = Vector3.new(side * 0.85, -0.55, -1.05),
				Knee = Vector3.new(side * 0.9, 0.2, -1.3),
				Elbow = Vector3.new(side * 1.7, 1.35, -0.5),
			}
		do
			local attachment = Instance.new("Attachment")
			attachment.Name, attachment.Position, attachment.Parent =
				"Ride" .. targetName .. tostring(side), position, body
			target[targetName] = attachment
		end
		poseTargets[if side < 0 then "Left" else "Right"] = target
	end
	local poseControls: { IKControl } = {}
	local function clearPose()
		for _, control in poseControls do
			control:Destroy()
		end
		table.clear(poseControls)
	end
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		clearPose()
		local human = seat.Occupant
		local character = if human then human.Parent else nil
		if not human or not character or human.RigType ~= Enum.HumanoidRigType.R15 then
			return
		end
		for side, target in poseTargets do
			for _, chain in
				{ { "UpperArm", "Hand", "Grip", "Elbow" }, { "UpperLeg", "Foot", "Peg", "Knee" } }
			do
				local root, tip =
					character:FindFirstChild(side .. chain[1]),
					character:FindFirstChild(side .. chain[2])
				if root and tip then
					local control = Instance.new("IKControl")
					control.Name, control.Type =
						"MopedRide" .. side .. chain[2], Enum.IKControlType.Position
					control.ChainRoot, control.EndEffector, control.Target, control.Pole =
						root, tip, target[chain[3]], target[chain[4]]
					control.Weight, control.SmoothTime, control.Parent = 1, 0.15, human
					table.insert(poseControls, control)
				end
			end
		end
	end)
	model.Destroying:Connect(clearPose)

	local wheels = {}
	for _, z in { -2, 2 } do
		local visual = part(
			if z < 0 then "FrontWheel" else "RearWheel",
			Vector3.new(0.45, 1.7, 1.7),
			CFrame.new(0, -0.95, z),
			dark
		)
		visual.Shape = Enum.PartType.Cylinder
		local joint = Instance.new("Motor6D")
		joint.Name, joint.Part0, joint.Part1, joint.C0, joint.Parent =
			"WheelVisual", body, visual, CFrame.new(0, -0.95, z), visual
		local attachment = Instance.new("Attachment")
		attachment.Name = if z < 0 then "FrontContact" else "RearContact"
		attachment.Position, attachment.Parent = Vector3.new(0, 0, z), body
		local force = Instance.new("VectorForce")
		force.Name = if z < 0 then "FrontGroundForce" else "RearGroundForce"
		force.ApplyAtCenterOfMass = true
		force.Attachment0, force.RelativeTo, force.Parent =
			attachment, Enum.ActuatorRelativeTo.World, body
		table.insert(wheels, {
			mount = Vector3.new(0, 0, z),
			force = force,
			joint = joint,
			visual = visual,
			spin = 0,
		})
	end
	local control = Instance.new("Attachment")
	control.Parent = body
	local torque = Instance.new("Torque")
	torque.Attachment0, torque.RelativeTo, torque.Parent =
		control, Enum.ActuatorRelativeTo.World, body
	model.Parent = parent
	body:SetNetworkOwner(nil)
	local car = {
		model = model,
		chassis = body,
		seat = seat,
		prompt = prompt,
		wheels = wheels,
		torque = torque,
	}
	Appearance.apply(car, true)
	return car
end

Moped.new = require(game:GetService("ReplicatedStorage").Shared.vehicle.MopedDynamics).new

return Moped
