--!strict
local Config = require(script.Parent.MopedConfig)
local Zone = require(script.Parent.SurfaceZone)
local Dynamics = {}
function Dynamics.new(car: any): any
	local body = car.chassis
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances =
		Enum.RaycastFilterType.Exclude, { car.model }
	params.RespectCanCollide = true
	params.CollisionGroup = "RPVehicle"
	local physics = {}
	-- Surface under the bike last step: courtyards and off-road cap the speed.
	local bikeZone: Zone.Kind = "Road"
	function physics.clear()
		for _, wheel in car.wheels do
			wheel.force.Force = Vector3.zero
		end
		car.torque.Torque = Vector3.zero
	end
	function physics.step(
		throttle: number,
		steer: number,
		parked: boolean,
		dt: number,
		observeOnly: boolean?
	): number
		local frame, mass = body.CFrame, body.AssemblyMass
		local speed = body.AssemblyLinearVelocity:Dot(frame.LookVector)
		local contacts = 0
		local stepZone: Zone.Kind = "Road"
		local zoneCap = Zone.capKmh(bikeZone)
		local capSpeed = if zoneCap then zoneCap / 1.008 else math.huge
		local angular = body.AssemblyAngularVelocity
		for _, wheel in car.wheels do
			local pos = frame:PointToWorldSpace(wheel.mount)
			local hit = workspace:Raycast(pos, -Vector3.yAxis * 2.8, params)
			local force = Vector3.zero
			if hit and hit.Normal.Y > 0.45 then
				contacts += 1
				stepZone = Zone.slower(stepZone, Zone.classify(hit.Instance, hit.Material))
				local v = body.AssemblyLinearVelocity
				local spring = mass * workspace.Gravity
				local load = math.clamp(
					(2.3 - hit.Distance) * spring - v.Y * math.sqrt(spring * mass) * 0.85,
					0,
					mass * workspace.Gravity * 2
				)
				local brake = parked or throttle * speed < -0.3
				local limit = math.min(
					if throttle < 0 then Config.ReverseSpeed else Config.MaxSpeedKmh / 1.008,
					capSpeed
				)
				local longitudinal = if brake
					then math.clamp(
						-speed * Config.BrakeResponse,
						-Config.BrakeDeceleration,
						Config.BrakeDeceleration
					)
					elseif throttle == 0 then -speed * Config.CoastResponse
					else throttle * math.min(
						Config.Acceleration,
						math.max(0, (limit - math.abs(speed)) * Config.SpeedResponse)
					)
				-- Too fast for a courtyard or a lawn: the bike is slowed down.
				if not brake and math.abs(speed) > capSpeed + 0.5 then
					longitudinal = -math.sign(speed)
						* math.min(Config.BrakeDeceleration * 0.5, (math.abs(speed) - capSpeed) * 4)
				end
				force = hit.Normal * load
					+ frame.LookVector * (longitudinal * mass / 2)
					- frame.RightVector
						* math.clamp(v:Dot(frame.RightVector) * mass * 4, -load, load)
			end
			if not observeOnly then
				wheel.force.Force = force
			end
			wheel.spin += speed / 0.85 * math.min(dt, 0.05)
			if not observeOnly then
				wheel.joint.C0 = CFrame.new(0, -0.95, wheel.mount.Z)
					* CFrame.Angles(0, if wheel.mount.Z < 0 then -steer * 0.35 else 0, 0)
					* CFrame.Angles(wheel.spin, 0, 0)
			end
			wheel.visual:SetAttribute("WheelSpin", wheel.spin)
			wheel.visual:SetAttribute(
				"SteeringDegrees",
				if wheel.mount.Z < 0 then math.deg(steer * 0.35) else 0
			)
		end
		-- Physical upright/yaw torque: no CFrame or velocity writes while travelling.
		-- Separate bounded damping for the narrow roll inertia; the initial common
		-- gain could destabilize dismount. Contact forces act at COM in this bike model.
		local errorAxis = frame:VectorToObjectSpace(frame.UpVector:Cross(Vector3.yAxis))
		local localAngular = frame:VectorToObjectSpace(angular)
		local upright = frame:VectorToWorldSpace(
			Vector3.new(
				math.clamp(errorAxis.X * 50 - localAngular.X * 18, -100, 100),
				0,
				math.clamp(errorAxis.Z * 12 - localAngular.Z * 2.7, -40, 40)
			)
		) * mass
		local yaw = -steer * math.clamp(speed / 9, -1.7, 1.7)
		if not observeOnly then
			car.torque.Torque = if contacts > 0
				then upright + Vector3.yAxis * math.clamp(
					(yaw - angular.Y) * mass * 8,
					-mass * 60,
					mass * 60
				)
				else Vector3.zero
		end
		if contacts > 0 then
			bikeZone = stepZone
		end
		car.model:SetAttribute("GroundedWheels", contacts)
		car.model:SetAttribute("SurfaceZone", bikeZone)
		return speed
	end
	return physics
end

return Dynamics
