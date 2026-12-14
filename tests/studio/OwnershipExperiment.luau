--!strict

-- Temporary A/B fixture, outside Rojo. Stop and restore canonical Edit sources after use.
-- Execute once in Edit before the multiplayer test, then Server and the seated Client
-- only for variant B. Variant A uses the unchanged server controller.
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
if not RunService:IsRunning() then
	local service = game.ServerScriptService.Server.vehicle.VehicleService
	local needle = "local forwardSpeed = physics.step(throttle, steer, not active, dt)"
	local first, last = string.find(service.Source, needle, 1, true)
	assert(first and last, "Restore canonical sources and decorate tracing first")
	service.Source = string.sub(service.Source, 1, first - 1)
		.. [[local forwardSpeed = if car.model:GetAttribute("DriverPhysicsExperiment")
			then car.chassis.AssemblyLinearVelocity:Dot(car.chassis.CFrame.LookVector)
			else physics.step(throttle, steer, not active, dt)]]
		.. string.sub(service.Source, last + 1)
	local folder = Instance.new("Folder")
	folder.Name = "OwnershipExperiment"
	for _, name in { "VehicleFactory", "VehiclePhysics" } do
		service.Parent[name]:Clone().Parent = folder
	end
	folder.Parent = ReplicatedStorage
	return "Temporary ownership fixture installed; never save this decorated Place"
end
local car = workspace:WaitForChild("PrototypeCar") :: Model
local root = car:WaitForChild("Chassis") :: Part
local seat = car:WaitForChild("DriverSeat") :: VehicleSeat
assert(seat.Occupant, "Seat the test driver first")
if RunService:IsServer() then
	local driver = Players:GetPlayerFromCharacter(seat.Occupant.Parent :: Model)
	assert(driver, "Driver player missing")
	car:SetAttribute("DriverPhysicsExperiment", true)
	root:SetNetworkOwner(driver)
	return "Experimental owner: " .. driver.Name
end
assert(seat.Occupant.Parent == Players.LocalPlayer.Character, "Run only in the driver client")
local config = require(ReplicatedStorage.Shared.vehicle.VehicleConfig)
local factory = require(ReplicatedStorage.OwnershipExperiment.VehicleFactory)
local kernel = require(ReplicatedStorage.OwnershipExperiment.VehiclePhysics)
local wheels: { factory.Wheel } = {}
for _, axle in config.Axles do
	for _, side in { -1, 1 } do
		local name = axle.Name .. (if side < 0 then "Left" else "Right")
		local visual = car:FindFirstChild(name .. "Wheel") :: Part
		table.insert(wheels, {
			name = name,
			mount = Vector3.new(side * config.TrackWidth / 2, 0, axle.Z),
			front = axle.Steering,
			driven = axle.Driven,
			visual = visual,
			joint = visual:FindFirstChild("WheelVisual") :: Motor6D,
			attachment = root:FindFirstChild(name .. "Contact") :: Attachment,
			force = root:FindFirstChild(name .. "GroundForce") :: VectorForce,
			length = config.SuspensionRestLength,
			spin = 0,
			steering = 0,
			grounded = false,
		})
	end
end
local physics = kernel.new(
	{ model = car, chassis = root, seat = seat, prompt = seat.EnterDriver, wheels = wheels },
	config
)
local throttle, steer = 0, 0
local event = workspace:FindFirstChild("SteeringTraceClient") :: BindableEvent
assert(event, "Start the trace in the driver client first")
event.Event:Connect(function(kind, _, data)
	if kind == "send" then
		throttle, steer = data[2], data[3]
	end
end)
RunService.PreSimulation:Connect(function(dt)
	physics.step(throttle, steer, seat.Occupant == nil, dt)
end)
return "Identical kernel running locally for this temporary B trial"
