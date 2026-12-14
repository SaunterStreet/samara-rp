--!strict

-- Test-only constant-speed driver: no body pose/velocity writes while recording.
-- MCP supplies a JSON array of {seconds, steer}; execute in Client after seating.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
local car = workspace:WaitForChild("PrototypeCar") :: Model
local root = car:WaitForChild("Chassis") :: BasePart
local seat = car:WaitForChild("DriverSeat") :: VehicleSeat
assert(seat.Occupant and seat.Occupant.Parent == player.Character, "Seat local driver first")
local target = car:GetAttribute("HandlingTargetSpeed") :: number -- studs/s, never km/h
local plan = HttpService:JSONDecode(car:GetAttribute("HandlingPlan") :: string)
local remote = ReplicatedStorage:WaitForChild("VehicleControl") :: RemoteEvent
(player.PlayerScripts:WaitForChild("Client") :: LocalScript).Enabled = false
car:SetAttribute("HandlingStatus", "Running")
task.spawn(function()
	local sequence = 100000
	local integral, controlTime = 0, os.clock()
	for index, phase in plan do
		local start = os.clock()
		local first = true
		repeat
			local speed = root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
			local now = os.clock()
			local error = target - speed
			integral = math.clamp(integral + error * (now - controlTime), -3, 3)
			controlTime = now
			local throttle = math.clamp(0.25 + error * 0.2 + integral * 0.4, 0, 1)
			if phase[3] == "brake" then
				throttle = if speed > 0.75 then -1 else 0
				integral = 0
			end
			sequence += 1
			local event = workspace:FindFirstChild("SteeringTraceClient") :: BindableEvent?
			if event then
				if first then
					event:Fire(
						"scenarioInput",
						workspace:GetServerTimeNow(),
						{ index, phase[2], speed }
					)
				end
				event:Fire("send", workspace:GetServerTimeNow(), { sequence, throttle, phase[2] })
			end
			first = false
			remote:FireServer("Drive", throttle, phase[2], sequence)
			task.wait(0.05)
		until os.clock() - start >= phase[1] or seat.Occupant == nil
	end
	remote:FireServer("Drive", 0, 0)
	car:SetAttribute("HandlingStatus", "Complete")
end)
return "Handling speed driver started; canonical keyboard controller disabled until fresh Play"
