--!strict

local DefaultConfig = require(script.Parent.VehicleConfig)
local Factory = require(script.Parent.VehicleTypes)
local Steering = require(script.Parent.VehicleSteering)
local Zone = require(script.Parent.SurfaceZone)

-- Same force equations as the server kernel; only the simulation owner steps them.
local VehiclePhysics = {}

function VehiclePhysics.new(car: Factory.Vehicle, config: DefaultConfig.Definition)
	local root = car.chassis
	local steering = 0
	local steeringResponse = 0
	local direction = 1
	local directionDwell = 0
	local visualTime = 0
	local drivenCount = 0
	for _, wheel in car.wheels do
		if wheel.driven then
			drivenCount += 1
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car.model }
	params.CollisionGroup = "RPVehicle"
	params.RespectCanCollide = true

	local function contact(origin: Vector3, up: Vector3, heading: Vector3, reach: number)
		local weight = 0
		local grassWeight = 0
		local distance = 0
		local position, normal, velocity = Vector3.zero, Vector3.zero, Vector3.zero
		local surface: BasePart? = nil
		local zone: Zone.Kind = "Road"
		-- Spatial tire footprint bridges narrow seams without retaining contact in air.
		-- It smooths road sampling, never the driver's steering input or tire forces.
		for index = -1, 1 do
			if config.ContactHalfLength == 0 and index ~= 0 then
				continue
			end
			local hit = workspace:Raycast(
				origin + heading * (index * config.ContactHalfLength),
				-up * reach,
				params
			)
			-- Narrow rails are collision barriers, never suspension support.
			if
				hit and (hit.Instance.Name == "ModeledRailCollider" or hit.Instance.Name == "Curb")
			then
				continue
			end
			if hit and hit.Normal.Y > 0.25 then
				local contribution = if index == 0 then 2 else 1
				weight += contribution
				if
					hit.Material == Enum.Material.Grass
					or hit.Material == Enum.Material.LeafyGrass
				then
					grassWeight += contribution
				end
				distance += hit.Distance * contribution
				position += hit.Position * contribution
				normal += hit.Normal * contribution
				velocity += hit.Instance:GetVelocityAtPosition(hit.Position) * contribution
				surface = hit.Instance
				zone = Zone.slower(zone, Zone.classify(hit.Instance, hit.Material))
			end
		end
		if not surface or weight == 0 then
			return nil
		end
		return {
			Distance = distance / weight,
			Grass = grassWeight >= weight / 2,
			Position = position / weight,
			Normal = normal.Unit,
			Velocity = velocity / weight,
			Instance = surface,
			Zone = zone,
		}
	end

	-- Surface under the car last step: courtyards and off-road cap the speed.
	local carZone: Zone.Kind = "Road"

	local function clear()
		steering, direction, directionDwell = 0, 1, 0
		steeringResponse = 0
	end

	local function step(
		throttle: number,
		steerInput: number,
		parked: boolean,
		dt: number,
		observeOnly: boolean?,
		handbrake: boolean?
	): number
		-- Limit controller integration after a stall; no velocity or body transform assignment.
		dt = math.clamp(dt, 1 / 240, 1 / 20)
		local frame = root.CFrame
		local forwardSpeed = root.AssemblyLinearVelocity:Dot(frame.LookVector)
		local steeringSpeed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local mass = root.AssemblyMass
		local quarterMass = mass / #car.wheels
		local load = quarterMass * workspace.Gravity
		local stiffness = load / config.SuspensionSag
		local damping = 2 * config.SuspensionDampingRatio * math.sqrt(stiffness * quarterMass)
		local intent = if parked then 0 else steerInput
		steeringResponse = Steering.response(steeringResponse, intent, steeringSpeed, dt, config)
		local target = Steering.angle(steeringResponse, steeringSpeed, config)
		local rate = if intent == 0
			then config.CenteringRate
			else Steering.rate(steeringSpeed, config)
		steering += math.clamp(target - steering, -rate * dt, rate * dt)

		local requestDirection = if throttle > 0 then 1 elseif throttle < 0 then -1 else 0
		local braking = parked
		if requestDirection ~= 0 and requestDirection ~= direction then
			braking = true
			if math.abs(forwardSpeed) < config.DirectionSwitchSpeed then
				directionDwell += dt
				if directionDwell >= config.DirectionSwitchDelay then
					direction = requestDirection
					directionDwell = 0
					braking = parked
				end
			else
				directionDwell = 0
			end
		else
			directionDwell = 0
		end
		if throttle == 0 and math.abs(forwardSpeed) < config.DirectionSwitchSpeed then
			braking = true -- hill hold at rest; no static downhill creep
		end
		local drive = if braking then 0 else throttle
		local maxSpeed = if drive < 0 then config.ReverseSpeed else config.ForwardSpeed
		local grounded = 0
		local zoneCap = Zone.capKmh(carZone)
		local capSpeed = if zoneCap then zoneCap / 1.008 else math.huge
		local stepZone: Zone.Kind = "Road"
		visualTime += dt
		local updateVisuals = visualTime >= config.VisualInterval
		for _, wheel in car.wheels do
			local angle = if wheel.front then steering else 0
			if wheel.front then
				angle = Steering.wheelAngle(angle, wheel.mount.X, config)
			end
			wheel.steering = angle
			local origin = frame:PointToWorldSpace(wheel.mount)
			local reach = config.WheelRadius + config.SuspensionRestLength + config.SuspensionDroop
			local heading = (frame * CFrame.Angles(0, -math.rad(angle), 0)).LookVector
			local hit = if frame.UpVector.Y > 0.2
				then contact(origin, frame.UpVector, heading, reach)
				else nil
			local tireLength = wheel.length
			-- The handbrake locks the rear axle only: the tail slides, the nose still steers.
			local locked = handbrake == true and not wheel.front
			wheel.grounded = hit ~= nil and hit.Normal.Y > 0.25
			local force = Vector3.zero
			if hit and wheel.grounded then
				grounded += 1
				stepZone = Zone.slower(stepZone, hit.Zone)
				local length = math.clamp(
					hit.Distance - config.WheelRadius,
					0.05,
					config.SuspensionRestLength + config.SuspensionDroop
				)
				wheel.length = length
				local groundVelocity = hit.Velocity
				local velocity = root:GetVelocityAtPosition(hit.Position) - groundVelocity
				local normal = hit.Normal
				local heave = (root.AssemblyLinearVelocity - groundVelocity):Dot(normal)
				local angular = velocity:Dot(normal) - heave
				-- Full heave damping, reduced differential damping for the smaller roll inertia.
				local damperVelocity = heave + angular * config.SuspensionAngularDampingScale
				local spring = math.clamp(
					stiffness * (config.SuspensionRestLength - length) - damping * damperVelocity,
					0,
					load * config.MaxSuspensionLoad
				)
				local forward = heading - normal * heading:Dot(normal)
				forward = forward.Unit
				local side = forward:Cross(normal).Unit
				local longitudinal = velocity:Dot(forward)
				local lateral = velocity:Dot(side)
				local gravity = Vector3.new(0, -workspace.Gravity, 0) * quarterMass
				local brakeLimit = math.min(
					quarterMass * config.BrakeDeceleration,
					config.BrakeTorque / config.WheelRadius
				)
				local longForce: number
				if locked and not braking then
					longForce = math.clamp(
						-longitudinal * quarterMass * config.BrakeResponse,
						-brakeLimit * 0.7,
						brakeLimit * 0.7
					)
				elseif braking then
					longForce = math.clamp(
						-longitudinal * quarterMass * config.BrakeResponse - gravity:Dot(forward),
						-brakeLimit,
						brakeLimit
					)
				elseif drive ~= 0 then
					local engineLimit = config.EnginePower / math.max(3, math.abs(forwardSpeed))
					-- Rear wheel drive. Brakes and lateral grip operate on all four contacts.
					local headroom = math.clamp(
						(
							math.min(
								if hit.Grass then math.min(maxSpeed, 10) else maxSpeed,
								capSpeed
							) - math.abs(forwardSpeed)
						) / 4,
						0,
						1
					)
					-- Arcade grade assistance is still a traction- and power-limited tire force.
					local requested = drive * mass * config.Acceleration * headroom
						- gravity:Dot(forward) * #car.wheels * config.GradeAssist
					longForce = if not wheel.driven
						then 0
						else math.clamp(requested, -engineLimit, engineLimit) / math.max(
							1,
							drivenCount
						)
					longForce -= math.clamp(
						longitudinal * quarterMass * config.CoastResponse,
						-quarterMass * config.CoastDeceleration,
						quarterMass * config.CoastDeceleration
					)
				else
					longForce = math.clamp(
						-longitudinal * quarterMass * config.CoastResponse,
						-quarterMass * config.CoastDeceleration,
						quarterMass * config.CoastDeceleration
					)
					longForce = math.clamp(
						longForce - gravity:Dot(forward) * config.GradeAssist,
						-brakeLimit,
						brakeLimit
					)
				end
				-- Rolling into a courtyard or onto a lawn too fast: the car is slowed down.
				if not braking and math.abs(longitudinal) > capSpeed + 0.5 then
					longForce -= math.sign(longitudinal) * quarterMass * 10
				end
				longForce -= longitudinal * math.abs(longitudinal) * config.AeroDrag * quarterMass
				local sideLimit = quarterMass
					* config.MaxLateralAcceleration
					* (if locked then 0.45 else 1)
				local gripFade =
					math.clamp((Steering.speedKmh(steeringSpeed, config) - 10) / 10, 0, 1)
				local lateralResponse = (
					config.LowSpeedLateralResponse
					+ (config.LateralResponse - config.LowSpeedLateralResponse) * gripFade
				) * (if locked then 0.6 else 1)
				local sideForce = math.clamp(
					-lateral * quarterMass * lateralResponse - gravity:Dot(side),
					-sideLimit,
					sideLimit
				)
				local tangent = forward * longForce + side * sideForce
				-- Shared friction circle: braking consumes grip available for cornering.
				if hit.Grass then
					tangent -= forward * longitudinal * quarterMass * 1.5
				end
				local grip = spring * config.TireFriction
				if tangent.Magnitude > grip then
					tangent *= grip / tangent.Magnitude
				end
				force = normal * spring + tangent
				if not observeOnly then
					wheel.attachment.Position = frame:PointToObjectSpace(hit.Position)
				end
				wheel.spin = (wheel.spin - longitudinal / config.WheelRadius * dt) % (2 * math.pi)
			else
				wheel.length = config.SuspensionRestLength + config.SuspensionDroop
			end
			-- Low curb faces lie below the chassis: oppose travel at tire height.
			-- This is a tire force, never a velocity/transform correction.
			local travel = root:GetVelocityAtPosition(origin)
			travel -= frame.UpVector * travel:Dot(frame.UpVector)
			if travel.Magnitude > 0.1 then
				local foot = origin
					- frame.UpVector
						* (math.min(tireLength, config.SuspensionRestLength) + config.WheelRadius - 0.12)
				local obstacle = workspace:Raycast(
					foot,
					travel.Unit * (config.WheelRadius + 0.5 + travel.Magnitude * dt),
					params
				)
				if
					obstacle
					and (obstacle.Instance.Name == "Curb" or obstacle.Instance.Name == "ModeledRailCollider")
					and obstacle.Normal:Dot(travel.Unit) < -0.2
				then
					force -= travel.Unit * quarterMass * math.min(
						travel.Magnitude / dt,
						workspace.Gravity * 2
					)
				end
			end
			if not observeOnly then
				wheel.force.Force = force
			end
			if updateVisuals then
				if not observeOnly then
					wheel.joint.C0 = CFrame.new(wheel.mount - Vector3.yAxis * wheel.length)
						* CFrame.Angles(0, -math.rad(angle), 0)
						* CFrame.Angles(wheel.spin, 0, 0)
				end
				wheel.visual:SetAttribute("SteeringDegrees", angle)
				wheel.visual:SetAttribute("SpringLength", wheel.length)
				wheel.visual:SetAttribute("Grounded", wheel.grounded)
				wheel.visual:SetAttribute("WheelSpin", wheel.spin)
			end
		end
		if updateVisuals then
			visualTime = 0
			car.model:SetAttribute("SteeringDegrees", steering)
			car.model:SetAttribute("GroundedWheels", grounded)
			car.model:SetAttribute("SurfaceZone", carZone)
			car.model:SetAttribute("Braking", braking)
			car.model:SetAttribute("Direction", direction)
		end
		if grounded > 0 then
			carZone = stepZone
		end
		return forwardSpeed
	end
	return { step = step, clear = clear }
end

return VehiclePhysics
