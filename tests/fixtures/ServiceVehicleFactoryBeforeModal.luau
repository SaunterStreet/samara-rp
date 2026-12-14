--!strict

-- Factory/controller boundary only. The owning service must authorize drivers,
-- rate-limit Drive, validate shifts/fares, and call physics from one server clock.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Default = require(ReplicatedStorage.Shared.vehicle.VehicleConfig)
local Routes = require(ReplicatedStorage.Shared.world.TransitRoutes)
local World = require(ReplicatedStorage.Shared.world.ProductionLayout)
local Definitions = require(script.Parent.ServiceVehicleConfig)
local Catalog = require(script.Parent.Parent.game.VehicleCatalog)
local CarFactory = require(script.Parent.VehicleFactory)
local AcceptedPhysics = require(script.Parent.VehiclePhysics)
local Meshes = require(script.Parent.Parent.world.MeshLibrary)
local Factory = {}
local active = 0

local function finite(x: any): boolean
	return type(x) == "number" and x == x and math.abs(x) < 1e8
end

local function bounded(v: Vector3): boolean
	return finite(v.X)
		and finite(v.Y)
		and finite(v.Z)
		and v.X >= World.Min[1]
		and v.X <= World.Max[1]
		and v.Z >= World.Min[2]
		and v.Z <= World.Max[2]
		and v.Y > -30
		and v.Y < 300
end

local function validFrame(frame: CFrame): boolean
	for _, value in { frame:GetComponents() } do
		if not finite(value) then
			return false
		end
	end
	return bounded(frame.Position)
end

local function description(kind: string): (any?, any?)
	local cfg = Definitions.get(kind)
	local appearance = if cfg and cfg.Mode == "AcceptedCar" then Catalog.get(cfg.CatalogId) else nil
	return cfg, appearance
end

function Factory.availability(kind: string): (boolean, string)
	local cfg, appearance = description(kind)
	if not cfg then
		return false, "UnknownServiceKind"
	end
	local asset = if appearance then appearance.Asset else cfg.Asset
	if not script.Parent.Parent.world.meshes:FindFirstChild(asset) then
		return false, "MissingOriginalShell:" .. tostring(asset)
	end
	return true, "Available"
end

function Factory.prepare(kind: string): (boolean, string)
	local available, reason = Factory.availability(kind)
	if not available then
		return false, reason
	end
	local cfg, appearance = description(kind)
	local ok, problem = pcall(function()
		Meshes.prepareAll({ if appearance then appearance.Asset else cfg.Asset, "CarWheel" })
	end)
	return ok, if ok then "Prepared" else "MeshPreparation:" .. tostring(problem)
end

function Factory.spawnFrame(kind: string, progress: number?): CFrame?
	local cfg = Definitions.get(kind)
	if not cfg then
		return nil
	end
	if cfg.RouteId then
		local p, direction = Routes.sample(Routes.get(cfg.RouteId), progress or 0)
		local height = cfg.WheelRadius + cfg.SuspensionRestLength - cfg.SuspensionSag + 0.18
		return CFrame.lookAt(p + Vector3.yAxis * height, p + Vector3.yAxis * height + direction)
	end
	return Factory.parkingFrame(kind)
end

function Factory.parkingFrame(kind: string, slot: number?): CFrame?
	local cfg = Definitions.get(kind)
	local index = slot or 0
	if not cfg or cfg.Mode == "GuidedTram" or not finite(index) or index < 0 or index % 1 ~= 0 then
		return nil -- The staging pavement is not a rail spur.
	end
	local height = if cfg.Mode == "AcceptedCar"
		then 2.83
		else cfg.WheelRadius + cfg.SuspensionRestLength - cfg.SuspensionSag + 0.18
	for _, parking in World.ParkingAreas do
		local service = Definitions.get(parking.Job)
		if service and service.Id == cfg.Id then
			local p = Vector3.new(parking.X, height, parking.Z)
			local entrance = parking.Access[1]
			local frame = CFrame.lookAt(p, Vector3.new(entrance[1], height, entrance[2]))
			-- Current authored bays face ±X. Refuse diagonal bays until their
			-- exact rectangle packing is authored rather than overestimate room.
			if math.abs(frame.LookVector.Z) > 0.001 then
				return nil
			end
			local envelope = cfg.Envelope or Vector3.new(8, 5, 16)
			local pitchX, pitchZ = envelope.X + 4, envelope.Z + 4
			local columns = math.floor((parking.D - 4) / pitchX)
			local rows = math.floor((parking.W - 4) / pitchZ)
			if columns < 1 or rows < 1 or index >= columns * rows then
				return nil
			end
			local right = ((index % columns) - (columns - 1) / 2) * pitchX
			local longitudinal = (math.floor(index / columns) - (rows - 1) / 2) * pitchZ
			return frame * CFrame.new(right, 0, longitudinal)
		end
	end
	return nil
end

local function weld(root: BasePart, child: BasePart)
	local joint = Instance.new("WeldConstraint")
	joint.Part0, joint.Part1, joint.Parent = root, child, child
end

local function detail(
	model: Model,
	root: BasePart,
	name: string,
	size: Vector3,
	pose: CFrame,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, pose
	p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = true, collide == true, collide == true, false
	p.Transparency = 1
	p.CollisionGroup = if collide then "RPServiceInterior" else "RPVehicle"
	p.Parent = model
	weld(root, p)
	return p
end

local function heavyCar(parent: Instance, origin: CFrame, cfg: any, name: string): any
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	local root = Instance.new("Part")
	root.Name, root.Size, root.CFrame = "Chassis", cfg.ChassisSize, origin
	root.Anchored, root.Transparency, root.RootPriority = true, 1, 127
	root.CollisionGroup, root.CanTouch = "RPVehicle", false
	root.CustomPhysicalProperties = PhysicalProperties.new(
		cfg.Mass * (1 - cfg.BallastFraction) / (root.Size.X * root.Size.Y * root.Size.Z),
		0.4,
		0,
		100,
		100
	)
	root.Parent, model.PrimaryPart = model, root
	local ballast = Instance.new("Part")
	ballast.Name, ballast.Size = "Ballast", Vector3.new(root.Size.X * 0.8, 0.4, root.Size.Z * 0.8)
	ballast.CFrame, ballast.Transparency, ballast.CanCollide, ballast.CanQuery, ballast.CanTouch =
		origin * CFrame.new(cfg.CenterOfMassOffset), 1, false, false, false
	ballast.CustomPhysicalProperties = PhysicalProperties.new(
		cfg.Mass * cfg.BallastFraction / (ballast.Size.X * ballast.Size.Y * ballast.Size.Z),
		0.4,
		0
	)
	ballast.Parent = model
	weld(root, ballast)
	local driver = Instance.new("VehicleSeat")
	driver.Name, driver.Size, driver.CFrame =
		"DriverSeat", Vector3.new(2, 0.5, 2), origin * CFrame.new(cfg.DriverOffset)
	driver.Massless, driver.CanCollide, driver.CanTouch, driver.CanQuery, driver.Transparency =
		true, false, false, false, 1
	driver.HeadsUpDisplay, driver.Disabled, driver.Torque, driver.MaxSpeed, driver.TurnSpeed =
		false, true, 0, 0, 0
	driver.Parent = model
	weld(root, driver)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.KeyboardKeyCode, prompt.RequiresLineOfSight =
		"EnterServiceDriver", Enum.KeyCode.F, false
	prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.Enabled =
		"Сесть за руль", cfg.Name, 12, false
	prompt.Parent = driver
	local wheels = {}
	for _, axle in
		{
			{ Name = "Front", Z = -cfg.Wheelbase / 2, Front = true },
			{ Name = "Rear", Z = cfg.Wheelbase / 2, Front = false },
		}
	do
		for _, side in { -1, 1 } do
			local mount = Vector3.new(side * cfg.TrackWidth / 2, 0, axle.Z)
			local pose =
				CFrame.new(mount - Vector3.yAxis * (cfg.SuspensionRestLength - cfg.SuspensionSag))
			local visual = Instance.new("Part")
			visual.Name, visual.Size, visual.CFrame =
				axle.Name .. (if side < 0 then "Left" else "Right"),
				Vector3.new(cfg.WheelWidth, cfg.WheelRadius * 2, cfg.WheelRadius * 2),
				origin * pose
			visual.Massless, visual.CanCollide, visual.CanTouch, visual.CanQuery, visual.Transparency =
				true, false, false, false, 1
			visual.Parent = model
			local motor = Instance.new("Motor6D")
			motor.Name, motor.Part0, motor.Part1, motor.C0, motor.Parent =
				"WheelVisual", root, visual, pose, visual
			local attachment = Instance.new("Attachment")
			attachment.Name, attachment.Position, attachment.Parent =
				visual.Name .. "Contact", mount, root
			local force = Instance.new("VectorForce")
			force.Attachment0, force.RelativeTo, force.ApplyAtCenterOfMass, force.Force =
				attachment, Enum.ActuatorRelativeTo.World, false, Vector3.zero
			force.Parent = root
			local wheelModel = Meshes.place("CarWheel", model, visual.CFrame, cfg.WheelRadius / 1.5)
			for _, object in wheelModel:GetChildren() do
				if object:IsA("BasePart") then
					object.Anchored, object.Massless, object.CanCollide, object.CanQuery, object.CanTouch =
						false, true, false, false, false
					weld(visual, object)
				end
			end
			table.insert(wheels, {
				mount = mount,
				front = axle.Front,
				visual = visual,
				joint = motor,
				attachment = attachment,
				force = force,
				spin = 0,
			})
		end
	end
	local body = Meshes.attach(cfg.Asset, model, root)
	Meshes.tint(body, "VehiclePaint", cfg.Color)
	local floorOffset = cfg.FloorOffset or Vector3.zero
	detail(
		model,
		root,
		"PassengerFloor",
		Vector3.new(cfg.FloorWidth, 0.25, cfg.FloorLength),
		origin * CFrame.new(floorOffset + Vector3.new(0, cfg.FloorY, 0)),
		true
	)
	if cfg.Id == "sanitation" then
		detail(
			model,
			root,
			"RefuseContainerCollision",
			Vector3.new(9.5, 5.8, 11),
			origin * CFrame.new(0, 2.4, 3.8),
			true
		)
		for label, position in { ContainerLift = cfg.LiftPosition, DumpPoint = cfg.DumpPosition } do
			local anchor = Instance.new("Attachment")
			anchor.Name, anchor.Position, anchor.Parent = label, position, root
		end
	end
	if cfg.Id == "trolley" then
		for i, base in cfg.PoleBases do
			local tip = cfg.PoleTips[i]
			local a, b = origin:PointToWorldSpace(base), origin:PointToWorldSpace(tip)
			local pole = detail(
				model,
				root,
				"TrolleyPole" .. i,
				Vector3.new(0.11, 0.11, (b - a).Magnitude),
				CFrame.lookAt((a + b) / 2, b),
				false
			)
			pole.Transparency, pole.Material, pole.Color =
				0, Enum.Material.Metal, Color3.fromRGB(71, 81, 83)
		end
	end
	if cfg.Id == "tram" then
		local base, tip = cfg.PantographBase, cfg.PantographTip
		local middleY = (base.Y + tip.Y) / 2
		local function rod(a: Vector3, b: Vector3)
			local first, last = origin:PointToWorldSpace(a), origin:PointToWorldSpace(b)
			local p = detail(
				model,
				root,
				"Pantograph",
				Vector3.new(0.1, 0.1, (last - first).Magnitude),
				CFrame.lookAt((first + last) / 2, last),
				false
			)
			p.Transparency, p.Material, p.Color = 0, Enum.Material.Metal, Color3.fromRGB(75, 78, 78)
		end
		for _, x in { -1.7, 1.7 } do
			local foot, head = Vector3.new(x, base.Y, base.Z), Vector3.new(x, tip.Y, tip.Z)
			for _, z in { base.Z - 2.8, base.Z + 2.8 } do
				local elbow = Vector3.new(x, middleY, z)
				rod(foot, elbow)
				rod(elbow, head)
			end
		end
		rod(tip - Vector3.xAxis * 2.2, tip + Vector3.xAxis * 2.2)
	end
	if cfg.Id == "bus" or cfg.Id == "tram" or cfg.Id == "trolley" then
		for _, z in { -7, 7 } do
			local anchor = Instance.new("Attachment")
			anchor.Name, anchor.Position, anchor.Parent = "CabinLight", Vector3.new(0, 5.7, z), root
			local light = Instance.new("PointLight")
			light.Brightness, light.Range, light.Shadows, light.Color =
				0.45, 10, false, Color3.fromRGB(245, 231, 201)
			light.Parent = anchor
		end
	end
	model:SetAttribute(
		"VehicleKernel",
		if cfg.Mode == "GuidedTram" then "ServiceTramForcesV1" else "ServiceHeavyRaycastV1"
	)
	model.Parent = parent
	return { model = model, chassis = root, seat = driver, prompt = prompt, wheels = wheels }
end

local function heavyPhysics(car: any, cfg: any, route: any?): any
	local root, steering, direction, dwell, visualTime = car.chassis, 0, 1, 0, 0
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.RespectCanCollide =
		Enum.RaycastFilterType.Exclude, { car.model }, true
	params.CollisionGroup = "RPVehicle"
	local guide, align, progress = nil, nil, nil
	if route then
		local attachment = Instance.new("Attachment")
		attachment.Name, attachment.Parent = "RouteGuide", root
		guide = Instance.new("VectorForce")
		guide.Name, guide.Attachment0, guide.RelativeTo, guide.ApplyAtCenterOfMass =
			"TrackGuideForce", attachment, Enum.ActuatorRelativeTo.World, true
		guide.Parent = root
		align = Instance.new("AlignOrientation")
		align.Name, align.Mode, align.Attachment0, align.RigidityEnabled =
			"TrackOrientation", Enum.OrientationAlignmentMode.OneAttachment, attachment, false
		align.MaxTorque, align.MaxAngularVelocity, align.Responsiveness =
			cfg.Mass * cfg.MaxTorquePerMass, cfg.MaxAngularVelocity, cfg.OrientationResponse
		align.Parent = root
	end
	local function clear()
		steering, direction, dwell, visualTime, progress = 0, 1, 0, 0, nil
		for _, wheel in car.wheels do
			wheel.force.Force = Vector3.zero
		end
		if guide then
			guide.Force = Vector3.zero
		end
		if align then
			align.Enabled = false
		end
	end
	local function step(throttle: number, steer: number, parked: boolean, dt: number): number
		if root.Anchored or not finite(throttle) or not finite(steer) or not finite(dt) then
			clear()
			return 0
		end
		throttle, steer, dt =
			math.clamp(throttle, -1, 1), math.clamp(steer, -1, 1), math.clamp(dt, 1 / 240, 1 / 20)
		local fault = if bounded(root.Position) then nil else "OutsideExpandedWorld"
		local mass = root.AssemblyMass
		local forward = root.CFrame.LookVector
		local projection = if route
			then Routes.project(route, root.Position, progress, cfg.RouteSearchWindow)
			else nil
		if route then
			if not projection or projection.Distance > cfg.RouteCorridor then
				fault = fault or "TrackCorridorExceeded"
			else
				progress = projection.Progress
				local _, look = Routes.sample(route, progress + cfg.RouteLookAhead)
				forward = look
			end
		end
		local speed = root.AssemblyLinearVelocity:Dot(forward)
		local brake = parked or fault ~= nil
		if route then
			brake = brake or throttle < 0
			throttle, steer = math.max(0, throttle), 0
		else
			local requested = if throttle < 0 then -1 elseif throttle > 0 then 1 else direction
			if requested ~= direction then
				brake = true
				if math.abs(speed) < 0.6 then
					dwell += dt
					if dwell >= cfg.DirectionSwitchDelay then
						direction, dwell = requested, 0
						brake = parked or fault ~= nil
					end
				else
					dwell = 0
				end
			else
				dwell = 0
			end
		end
		local maxSpeed = if direction < 0 then cfg.ReverseSpeed else cfg.ForwardSpeed
		local target = steer * cfg.MaxSteeringDegrees / (1 + math.abs(speed) / 45)
		local rate = if steer == 0 then cfg.CenteringRate else cfg.SteeringRate
		steering += math.clamp(target - steering, -rate * dt, rate * dt)
		local quarter = mass / #car.wheels
		local load = quarter * workspace.Gravity
		local stiffness = load / cfg.SuspensionSag
		local damping = 2 * cfg.DampingRatio * math.sqrt(stiffness * quarter)
		local grounded = 0
		visualTime += dt
		for _, wheel in car.wheels do
			local angle = if wheel.front and not route then steering else 0
			local heading = if route
				then forward
				else (root.CFrame * CFrame.Angles(0, -math.rad(angle), 0)).LookVector
			local origin = root.CFrame:PointToWorldSpace(wheel.mount)
			local reach = cfg.WheelRadius + cfg.SuspensionRestLength + cfg.SuspensionDroop
			local weight, lengthSum, position, normal, surfaceVelocity =
				0, 0, Vector3.zero, Vector3.zero, Vector3.zero
			if root.CFrame.UpVector.Y > 0.2 then
				for i = -1, 1 do
					local hit = workspace:Raycast(
						origin + heading * (i * 0.75),
						-root.CFrame.UpVector * reach,
						params
					)
					if hit and hit.Normal.Y > 0.4 then
						local w = if i == 0 then 2 else 1
						weight += w
						lengthSum += hit.Distance * w
						position += hit.Position * w
						normal += hit.Normal * w
						surfaceVelocity += hit.Instance:GetVelocityAtPosition(hit.Position) * w
					end
				end
			end
			local force, suspensionLength =
				Vector3.zero, cfg.SuspensionRestLength + cfg.SuspensionDroop
			if weight > 0 then
				grounded += 1
				position, normal, surfaceVelocity =
					position / weight, normal.Unit, surfaceVelocity / weight
				suspensionLength = math.clamp(
					lengthSum / weight - cfg.WheelRadius,
					0.1,
					cfg.SuspensionRestLength + cfg.SuspensionDroop
				)
				local velocity = root:GetVelocityAtPosition(position) - surfaceVelocity
				local support = math.clamp(
					stiffness * (cfg.SuspensionRestLength - suspensionLength)
						- damping * velocity:Dot(normal),
					0,
					load * cfg.MaxSuspensionLoad
				)
				local tangentForward = heading - normal * heading:Dot(normal)
				tangentForward = tangentForward.Unit
				local lateral = tangentForward:Cross(normal)
				local longitudinal = velocity:Dot(tangentForward)
				local gravity = Vector3.new(0, -workspace.Gravity, 0) * quarter
				local resistance = if math.abs(throttle) > 0.01
					then cfg.DriveResistance
					else cfg.CoastResponse
				local longitudinalForce = if brake
					then math.clamp(
						-longitudinal * quarter * cfg.BrakeResponse - gravity:Dot(tangentForward),
						-quarter * cfg.BrakeDeceleration,
						quarter * cfg.BrakeDeceleration
					)
					else throttle * quarter * cfg.Acceleration * math.clamp(
						(maxSpeed - math.abs(speed)) / 4,
						0,
						1
					) - longitudinal * quarter * resistance - gravity:Dot(tangentForward)
				local sideForce = if route
					then 0
					else math.clamp(
						-velocity:Dot(lateral) * quarter * cfg.LateralResponse
							- gravity:Dot(lateral),
						-quarter * cfg.MaxLateralAcceleration,
						quarter * cfg.MaxLateralAcceleration
					)
				local tangent = tangentForward * longitudinalForce + lateral * sideForce
				local grip = support * cfg.TireFriction
				if tangent.Magnitude > grip then
					tangent *= grip / tangent.Magnitude
				end
				force = normal * support + tangent
				wheel.attachment.Position = root.CFrame:PointToObjectSpace(position)
				wheel.spin = (wheel.spin - longitudinal / cfg.WheelRadius * dt) % (2 * math.pi)
			end
			wheel.force.Force = force
			if visualTime >= cfg.VisualInterval then
				wheel.joint.C0 = CFrame.new(wheel.mount - Vector3.yAxis * suspensionLength)
					* CFrame.Angles(0, -math.rad(angle), 0)
					* CFrame.Angles(wheel.spin, 0, 0)
			end
		end
		if guide and align then
			align.Enabled = projection ~= nil and fault == nil and grounded >= 2
			if align.Enabled then
				align.CFrame = CFrame.lookAt(Vector3.zero, forward)
				local correction = projection.Position
					- Vector3.new(root.Position.X, 0, root.Position.Z)
				local sideways = root.AssemblyLinearVelocity
					- forward * root.AssemblyLinearVelocity:Dot(forward)
				local acceleration = correction * cfg.RouteGuideGain
					- Vector3.new(sideways.X, 0, sideways.Z) * cfg.RouteGuideDamping
				if acceleration.Magnitude > cfg.MaxGuideAcceleration then
					acceleration = acceleration.Unit * cfg.MaxGuideAcceleration
				end
				guide.Force = acceleration * mass
			else
				guide.Force = Vector3.zero
			end
		end
		if visualTime >= cfg.VisualInterval then
			visualTime = 0
			car.model:SetAttribute("GroundedWheels", grounded)
			car.model:SetAttribute("ServiceSteeringDegrees", steering)
			car.model:SetAttribute("ServiceFault", fault)
			car.model:SetAttribute("RouteProgress", progress)
			car.model:SetAttribute("RouteError", projection and projection.Distance or nil)
		end
		return speed
	end
	return { step = step, clear = clear }
end

function Factory.create(
	parent: Instance,
	origin: CFrame,
	kind: string,
	options: any?
): (any?, string)
	local cfg, appearance = description(kind)
	if not cfg or not validFrame(origin) then
		return nil, "InvalidServiceSpawn"
	end
	if active >= Definitions.MaximumActive then
		return nil, "ServiceFleetFull"
	end
	local prepared, problem = Factory.prepare(kind)
	if not prepared then
		return nil, problem
	end
	-- Preparation can yield. Reserve after it and before any assembly bake yields.
	if active >= Definitions.MaximumActive then
		return nil, "ServiceFleetFull"
	end
	local route = if cfg.Mode == "GuidedTram" then Routes.get(cfg.RouteId) else nil
	if route then
		local projection = Routes.project(route, origin.Position)
		if not projection or projection.Distance > cfg.RouteCorridor then
			return nil, "TramSpawnOutsideTrack"
		end
	end
	for _, group in { "RPVehicle", "RPCharacter", "RPServiceInterior" } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable("RPServiceInterior", "RPCharacter", true)
	active += 1
	local reserved = true
	local function releaseSlot()
		if reserved then
			reserved = false
			active -= 1
		end
	end
	local car: any = nil
	local ok, result = pcall(function()
		local name = if options and type(options.Name) == "string"
			then string.sub(options.Name, 1, 70)
			else "Service_" .. cfg.Id
		local definition: any = cfg
		if appearance then
			local art = table.clone(appearance)
			if cfg.Id == "taxi" then
				art.Paint = Color3.fromRGB(210, 174, 73)
			end
			definition = table.clone(Default)
			definition.DriverOffset =
				Vector3.new(Default.DriverOffset.X, appearance.SeatY, Default.DriverOffset.Z)
			definition.ModelName = name
			car = CarFactory.create(parent, origin, definition, art)
			-- The accepted factory can yield while baking paint. This single spawn
			-- placement restores the requested pose before the controller is exposed.
			car.chassis.Anchored = true
			car.model:PivotTo(origin)
			car.chassis.AssemblyLinearVelocity, car.chassis.AssemblyAngularVelocity =
				Vector3.zero, Vector3.zero
		else
			car = heavyCar(parent, origin, cfg, name)
		end
		car.prompt.Enabled = false
		car.model:SetAttribute("VehicleKind", kind)
		car.model:SetAttribute("ServiceKind", cfg.Id)
		car.model:SetAttribute("DoorsOpen", true)
		if options and finite(options.OwnerUserId) then
			car.model:SetAttribute("OwnerUserId", options.OwnerUserId)
		end
		local record: any = {
			car = car,
			kind = kind,
			definition = definition,
			config = cfg,
			passengerSeats = {},
			destroyed = false,
		}
		local connections = {}
		for index, offset in cfg.Passengers do
			local seat = Instance.new("Seat")
			seat.Name, seat.Size, seat.CFrame =
				"PassengerSeat" .. index, Vector3.new(1.8, 0.25, 1.8), origin * CFrame.new(offset)
			seat.Massless, seat.Transparency, seat.CanCollide, seat.CanTouch, seat.CanQuery, seat.Disabled =
				true, 1, false, false, false, true
			seat.Parent = car.model
			weld(car.chassis, seat)
			table.insert(record.passengerSeats, seat)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText =
				"EnterServicePassenger", "Сесть пассажиром", cfg.Name
			prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Enabled =
				Enum.KeyCode.F, 10, false, false
			prompt.Parent = seat
		end
		car.passengerSeats, car.passengerSeat = record.passengerSeats, record.passengerSeats[1]
		record.passengerSeat = car.passengerSeat
		record.physics = if appearance
			then AcceptedPhysics.new(car, Default)
			else heavyPhysics(car, cfg, route)
		local function ownership()
			if not car.chassis.Anchored and car.chassis.Parent then
				car.chassis:SetNetworkOwner(nil)
			end
		end
		function record.wake()
			if record.destroyed then
				return
			end
			car.chassis.Anchored = false
			record.physics.clear()
			ownership()
		end
		function record.inBounds(): boolean
			return bounded(car.chassis.Position)
		end
		function record.setDoorsOpen(value: boolean): boolean
			if
				record.destroyed
				or car.chassis.AssemblyLinearVelocity.Magnitude > cfg.BoardingSpeed
			then
				return false
			end
			car.model:SetAttribute("DoorsOpen", value == true)
			return true
		end
		function record.boardPassenger(human: Humanoid, index: number?): (boolean, string)
			if record.destroyed or (index ~= nil and (not finite(index) or index % 1 ~= 0)) then
				return false, "PassengerUnavailable"
			end
			local seat = record.passengerSeats[index or 1]
			local character = human.Parent
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if
				not seat
				or seat.Occupant
				or human.Health <= 0
				or human.SeatPart ~= nil
				or not root
				or not root:IsA("BasePart")
			then
				return false, "PassengerUnavailable"
			end
			if
				car.chassis.AssemblyLinearVelocity.Magnitude > cfg.BoardingSpeed
				or not car.model:GetAttribute("DoorsOpen")
			then
				return false, "StopAndOpenDoors"
			end
			if (root.Position - seat.Position).Magnitude > cfg.BoardingRadius then
				return false, "PassengerTooFar"
			end
			seat:Sit(human)
			ownership()
			task.defer(ownership) -- SeatWeld creation can occur after Sit returns.
			return true, "PassengerSeatingRequested"
		end
		local function eject(seat: Seat | VehicleSeat)
			local human = seat.Occupant
			if human then
				human.Sit = false
				local joint = seat:FindFirstChild("SeatWeld")
				if joint then
					joint:Destroy()
				end
			end
		end
		function record.ejectPassengers()
			for _, seat in record.passengerSeats do
				eject(seat)
			end
		end
		function record.ejectAll()
			record.ejectPassengers()
			eject(car.seat)
		end
		function record.reset(frame: CFrame, emergency: boolean?): (boolean, string)
			if record.destroyed or not validFrame(frame) then
				return false, "InvalidResetPose"
			end
			if route then
				local projection = Routes.project(route, frame.Position)
				if not projection or projection.Distance > cfg.RouteCorridor then
					return false, "TramResetOutsideTrack"
				end
			end
			if
				not emergency
				and car.chassis.AssemblyLinearVelocity.Magnitude > cfg.BoardingSpeed
			then
				return false, "StopBeforeReset"
			end
			record.ejectAll()
			task.wait()
			car.chassis.Anchored = true
			car.model:PivotTo(frame)
			car.chassis.AssemblyLinearVelocity, car.chassis.AssemblyAngularVelocity =
				Vector3.zero, Vector3.zero
			record.physics.clear()
			car.model:SetAttribute("DoorsOpen", true)
			return true, "ResetParked"
		end
		local released = false
		local function release()
			if released then
				return
			end
			released, record.destroyed = true, true
			releaseSlot()
			for _, connection in connections do
				connection:Disconnect()
			end
		end
		function record.destroy(force: boolean?): (boolean, string)
			if record.destroyed then
				return true, "AlreadyDestroyed"
			end
			local occupied = car.seat.Occupant ~= nil
			for _, seat in record.passengerSeats do
				occupied = occupied or seat.Occupant ~= nil
			end
			if occupied and not force then
				return false, "OccupantsMustExit"
			end
			record.ejectAll()
			record.physics.clear()
			release()
			car.model:Destroy()
			return true, "Destroyed"
		end
		for _, seat in { car.seat, table.unpack(record.passengerSeats) } do
			table.insert(
				connections,
				seat:GetPropertyChangedSignal("Occupant"):Connect(function()
					ownership()
					local human = car.seat.Occupant
					local player = if human and human.Parent
						then Players:GetPlayerFromCharacter(human.Parent)
						else nil
					car.model:SetAttribute("DriverUserId", if player then player.UserId else 0)
				end)
			)
		end
		table.insert(
			connections,
			car.model.Destroying:Connect(function()
				record.ejectAll()
				release()
			end)
		)
		return record
	end)
	if not ok then
		releaseSlot()
		if car and car.model then
			car.model:Destroy()
		end
		return nil, "ServiceFactoryFailure:" .. tostring(result)
	end
	return result, "CreatedParked"
end

return Factory
