--!strict
-- One simulator per assembly. The server grants/revokes this lease; no client
-- position, speed or ownership claim is accepted by a RemoteEvent.
local Shared = game:GetService("ReplicatedStorage").Shared.vehicle
local Config = require(Shared.VehicleConfig)
local CarDynamics = require(Shared.VehicleDynamics)
local BikeDynamics = require(Shared.MopedDynamics)
local Tuning = require(Shared.CarTuning)
local Simulation = {}
function Simulation.bind(model: Model): any?
	local root = model:FindFirstChild("Chassis")
	local bike = model:GetAttribute("VehicleKernel") == "DeliveryBikeV1"
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local car: any = { model = model, chassis = root, wheels = {} }
	local function wheel(name: string, mount: Vector3, front: boolean, driven: boolean): boolean
		local visual = model:FindFirstChild(name .. "Wheel")
		local force = root:FindFirstChild(name .. "GroundForce")
		local attachment = root:FindFirstChild(name .. "Contact")
		local joint = visual and visual:FindFirstChild("WheelVisual")
		if not visual or not force or not attachment or not joint then
			return false -- an Atomic model can still arrive one replication step later
		end
		table.insert(car.wheels, {
			name = name,
			mount = mount,
			front = front,
			driven = driven,
			visual = visual,
			force = force,
			attachment = attachment,
			joint = joint,
			length = Config.SuspensionRestLength,
			spin = 0,
			steering = 0,
			grounded = false,
		})
		return true
	end
	if bike then
		car.torque = root:FindFirstChildOfClass("Torque")
		if
			not car.torque
			or not wheel("Front", Vector3.new(0, 0, -2), true, false)
			or not wheel("Rear", Vector3.new(0, 0, 2), false, true)
		then
			return nil
		end
		return BikeDynamics.new(car)
	end
	for _, axle in Config.Axles do
		for _, side in { -1, 1 } do
			if
				not wheel(
					axle.Name .. (if side < 0 then "Left" else "Right"),
					Vector3.new(side * Config.TrackWidth / 2, 0, axle.Z),
					axle.Steering,
					axle.Driven
				)
			then
				return nil
			end
		end
	end
	return CarDynamics.new(car, Tuning.apply(Config, model:GetAttribute("CatalogId")))
end
function Simulation.observe(model: Model)
	for _, part in model:GetChildren() do
		local spin = part:GetAttribute("WheelSpin")
		if not part:IsA("BasePart") or type(spin) ~= "number" then
			continue
		end
		local joint = part:FindFirstChild("WheelVisual")
		if not joint or not joint:IsA("Motor6D") then
			continue
		end
		local angle = part:GetAttribute("SteeringDegrees") or 0
		local length = part:GetAttribute("SpringLength")
		local mount: Vector3? = nil
		if model:GetAttribute("VehicleKernel") == "DeliveryBikeV1" then
			mount = Vector3.new(0, -0.95, if part.Name == "FrontWheel" then -2 else 2)
		else
			for _, axle in Config.Axles do
				for _, side in { -1, 1 } do
					if
						part.Name
						== axle.Name .. (if side < 0 then "LeftWheel" else "RightWheel")
					then
						mount = Vector3.new(
							side * Config.TrackWidth / 2,
							-(length or Config.SuspensionRestLength),
							axle.Z
						)
					end
				end
			end
		end
		if mount then
			joint.C0 = CFrame.new(mount)
				* CFrame.Angles(0, -math.rad(angle), 0)
				* CFrame.Angles(spin, 0, 0)
		end
	end
end
return Simulation
