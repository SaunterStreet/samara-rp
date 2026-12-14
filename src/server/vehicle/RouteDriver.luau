--!strict

-- Pure server steering/speed intent. The physical controller remains the sole
-- writer of forces; this helper never moves an assembly or trusts a client.
local Routes = require(game:GetService("ReplicatedStorage").Shared.world.TransitRoutes)
local Driver = {}

function Driver.command(
	route: any,
	config: any,
	frame: CFrame,
	velocity: Vector3,
	hint: number?,
	stop: number
): any
	local projection = Routes.project(route, frame.Position, hint, 100)
	if not projection or projection.Distance > (if config.Mode == "GuidedTram" then 7 else 9) then
		return { Throttle = 0, Steer = 0, Parked = true, Fault = "RouteCorridorExceeded" }
	end
	local speed = velocity:Dot(frame.LookVector)
	local remaining = Routes.delta(route, projection.Progress, stop)
	local lookAhead = math.clamp(math.abs(speed) * 0.7 + 12, 12, 30)
	local target = Routes.sample(route, projection.Progress + lookAhead)
	local localTarget = frame:PointToObjectSpace(Vector3.new(target.X, frame.Position.Y, target.Z))
	local square = localTarget.X ^ 2 + localTarget.Z ^ 2
	local curvature = if square > 1 then 2 * localTarget.X / square else 0
	local angle = math.deg(math.atan(config.Wheelbase * curvature))
	local steer = math.clamp(angle * (1 + math.abs(speed) / 45) / config.MaxSteeringDegrees, -1, 1)
	local _, ahead = Routes.sample(route, projection.Progress + 40)
	local curve = math.acos(math.clamp(projection.Direction:Dot(ahead), -1, 1)) / 40
	local desired = math.min(config.ForwardSpeed * 0.72, 22, math.sqrt(7 / math.max(curve, 0.0001)))
	desired = math.min(desired, math.sqrt(2 * 6 * math.max(0, remaining - 2)))
	local braking = speed > desired + 0.65 or remaining < 1.5
	local throttle = if braking
		then 0
		else math.clamp(
			((desired - speed) * 1.1 + desired * config.DriveResistance) / config.Acceleration,
			0,
			1
		)
	return {
		Throttle = throttle,
		Steer = if config.Mode == "GuidedTram" then 0 else steer,
		Parked = braking,
		Progress = projection.Progress,
		RouteError = projection.Distance,
		Remaining = remaining,
		Speed = speed,
		DesiredSpeed = desired,
		Fault = if remaining < -10 then "MissedScheduledStop" else nil,
	}
end

return table.freeze(Driver)
