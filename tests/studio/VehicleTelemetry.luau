--!strict

-- Read-only motion probe except for diagnostic attributes. Execute through Studio MCP.
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local car = workspace:FindFirstChild("PrototypeCar")
assert(car and car:IsA("Model"), "Start Play before running the vehicle probe")
local root = car:FindFirstChild("Chassis")
assert(root and root:IsA("BasePart"), "Vehicle chassis missing")
local requested = car:GetAttribute("ProbeDuration")
local duration = if typeof(requested) == "number" then math.clamp(requested, 3, 30) else 15
car:SetAttribute("ProbeResult", "")
car:SetAttribute("ProbeStatus", "Recording")
task.spawn(function()
	local samples = {}
	local start = os.clock()
	local simulationTime = 0
	local connection = RunService.PreSimulation:Connect(function(dt)
		simulationTime += dt
	end)
	while car.Parent and os.clock() - start < duration do
		local r = root :: BasePart
		local sample: { [string]: any } = {
			t = os.clock() - start,
			simT = simulationTime,
			phase = car:GetAttribute("TestPhase") or "idle",
			x = r.Position.X,
			y = r.Position.Y,
			z = r.Position.Z,
			speed = r.AssemblyLinearVelocity:Dot(r.CFrame.LookVector),
			lateral = r.AssemblyLinearVelocity:Dot(r.CFrame.RightVector),
			vertical = r.AssemblyLinearVelocity.Y,
			yaw = r.AssemblyAngularVelocity.Y,
			lookX = r.CFrame.LookVector.X,
			lookZ = r.CFrame.LookVector.Z,
			up = r.CFrame.UpVector.Y,
			steering = car:GetAttribute("SteeringDegrees"),
			grounded = car:GetAttribute("GroundedWheels"),
			braking = car:GetAttribute("Braking"),
			occupied = (car:FindFirstChild("DriverSeat") :: VehicleSeat).Occupant ~= nil,
		}
		local maxPoseError = 0
		local maxAngleError = 0
		local slipSum = 0
		local slipCount = 0
		for _, name in { "FrontLeftWheel", "FrontRightWheel", "RearLeftWheel", "RearRightWheel" } do
			local wheel = car:FindFirstChild(name)
			if wheel and wheel:IsA("BasePart") then
				local joint = wheel:FindFirstChild("WheelVisual") :: Motor6D
				local axis = r.CFrame:VectorToObjectSpace(wheel.CFrame.RightVector)
				local angle = math.deg(math.atan2(axis.Z, axis.X))
				local expected = wheel:GetAttribute("SteeringDegrees") :: number
				maxAngleError = math.max(maxAngleError, math.abs(angle - expected))
				maxPoseError = math.max(
					maxPoseError,
					(r.CFrame:PointToObjectSpace(wheel.Position) - joint.C0.Position).Magnitude
				)
				sample[name .. "Angle"] = angle
				sample[name .. "Length"] = wheel:GetAttribute("SpringLength")
				if wheel:GetAttribute("Grounded") then
					local side = wheel.CFrame.RightVector * Vector3.new(1, 0, 1)
					local contact = wheel.Position - Vector3.yAxis * wheel.Size.Y / 2
					local slip = r:GetVelocityAtPosition(contact):Dot(side.Unit)
					slipSum += slip * slip
					slipCount += 1
				end
			end
		end
		sample.maxPoseError = maxPoseError
		sample.maxAngleError = maxAngleError
		sample.tireSlip = math.sqrt(slipSum / math.max(1, slipCount))
		table.insert(samples, sample)
		task.wait(0.05)
	end
	connection:Disconnect()
	if car.Parent then
		car:SetAttribute("ProbeResult", HttpService:JSONEncode(samples))
		car:SetAttribute("ProbeStatus", "Complete")
	end
end)
return "Vehicle telemetry recording started"
