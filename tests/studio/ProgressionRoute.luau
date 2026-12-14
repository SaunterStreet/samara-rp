--!strict

-- Test-only Client route driver. Car attribute TestRoute contains {x,z,speedStudsPerSecond}.
-- Moves only by ordinary Drive intentions. No body/velocity assignment during travel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local player = Players.LocalPlayer
local car = workspace.Vehicles:WaitForChild(
	(player:GetAttribute("TestVehicleKind") or "Work") .. "_" .. player.UserId
) :: Model
local root = car.Chassis :: BasePart
local config = require(ReplicatedStorage.Shared.vehicle.VehicleConfig)
local steering = require(ReplicatedStorage.Shared.vehicle.VehicleSteering)
local remote = ReplicatedStorage.VehicleControl :: RemoteEvent
local points = HttpService:JSONDecode(car:GetAttribute("TestRoute") :: string)
assert(
	car.DriverSeat.Occupant and car.DriverSeat.Occupant.Parent == player.Character,
	"Seat driver first"
)
local controller = player.PlayerScripts.Client :: LocalScript
controller.Enabled = false
car:SetAttribute("TestRouteStatus", "Running")
task.spawn(function()
	local start, index, minUp, traveled = os.clock(), 1, 1, 0
	local previousPosition = root.Position
	while index <= #points and os.clock() - start < 100 do
		local point = points[index]
		local target = Vector3.new(point[1], root.Position.Y, point[2])
		local offset = root.CFrame:PointToObjectSpace(target)
		local separation = (target - root.Position).Magnitude
		minUp = math.min(minUp, root.CFrame.UpVector.Y)
		traveled += (root.Position - previousPosition).Magnitude
		previousPosition = root.Position
		if minUp < 0.5 or not car.DriverSeat.Occupant then
			break
		end
		if separation < 8 then
			index += 1
		else
			local errorAngle = math.atan2(offset.X, -offset.Z)
			local desired = math.deg(
				math.atan2(2 * config.Wheelbase * math.sin(errorAngle), math.max(6, separation))
			)
			local speed = root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
			local targetSpeed = if math.abs(errorAngle) > 1
				then math.min(7, point[3])
				else math.min(point[3], math.max(3, separation * 0.6))
			local throttle = if speed > targetSpeed + 3
				then -0.5
				else math.clamp(0.25 + (targetSpeed - speed) * 0.3, 0, 1)
			remote:FireServer(
				"Drive",
				throttle,
				if car:GetAttribute("VehicleKernel") == "DeliveryBikeV1"
					then (if math.abs(errorAngle) > 1.2
						then math.sign(errorAngle)
						else math.clamp(
							18 * math.sin(errorAngle) / math.max(8, math.min(16, separation)),
							-1,
							1
						))
					else steering.intentForAngle(desired, speed, config)
			)
		end
		task.wait(0.05)
	end
	remote:FireServer("Drive", -1, 0)
	task.wait(0.4)
	remote:FireServer("Exit")
	car:SetAttribute("TestRouteStatus", if index > #points then "Complete" else "Failed")
	car:SetAttribute(
		"TestRouteSummary",
		HttpService:JSONEncode({
			seconds = os.clock() - start,
			reached = index - 1,
			total = #points,
			minUp = minUp,
			distance = traveled,
		})
	)
end)
return "City route running"
