--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Players = game:GetService("Players")
local ParkingClearance = require(script.Parent.ParkingClearance)
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Config = require(ReplicatedStorage.Shared.vehicle.VehicleConfig)
local Map = require(ReplicatedStorage.Shared.world.WorldGeography)
local PersonalParking = require(ReplicatedStorage.Shared.world.PersonalParking)
local WorldLayout = require(ReplicatedStorage.Shared.world.ProductionLayout)
local Routes = require(ReplicatedStorage.Shared.world.TransitRoutes)
local Factory = require(script.Parent.VehicleFactory)
local Physics = require(script.Parent.VehiclePhysics)
local Tuning = require(ReplicatedStorage.Shared.vehicle.CarTuning)
local ParkingLifecycle = require(script.Parent.VehicleParkingLifecycle)
local Equipment = require(script.Parent.VehicleEquipment)
local MotionGuard = require(script.Parent.MotionGuard)
local Moped = require(script.Parent.Moped)
local Appearance = require(script.Parent.VehicleAppearance)
local MeshLibrary = require(script.Parent.Parent.world.MeshLibrary)
local FleetFactory = require(script.Parent.ServiceVehicleFactory)
local Catalog = require(script.Parent.Parent.game.VehicleCatalog)
local DealerConfig = require(script.Parent.Parent.game.DealerConfig)
local TransportConfig = require(script.Parent.Parent.game.PersonalTransportConfig)
local Service = {}
local personalIdle: any = nil
function Service.setPersonalIdleHandler(handler: any)
	personalIdle = handler
end
local records: { [string]: any } = {}
local departureRecovery: { [number]: { [string]: boolean } } = {}
local function recordKey(player: Player, kind: string, id: string?): string
	return tostring(player.UserId)
		.. ":"
		.. kind
		.. (if kind == "Personal" then ":" .. (id or "volna") else "")
end
local pendingSpawns: { [string]: CFrame | boolean } = {}
local FACTION_KINDS = { Patrol = true, Ambulance = true, CivicCar = true }
local KINDS = {
	"Patrol",
	"Ambulance",
	"CivicCar",
	"Work",
	"Personal",
	"Training",
	"Taxi",
	"CarCourier",
	"Sanitation",
	"Bus",
	"Minibus",
	"Tram",
	"Trolley",
	"TestDrive",
}
local FLEET_KINDS = {
	Taxi = true,
	CarCourier = true,
	Sanitation = true,
	Bus = true,
	Minibus = true,
	Tram = true,
	Trolley = true,
}
local folder: Folder
local canDrive: (Player, string, string?) -> boolean = function(
	_player: Player,
	_kind: string,
	_id: string?
)
	return false
end
-- Parking is a separate server capability; Return never grants Drive or entry.
local canPark: (Player, string) -> boolean = canDrive
local permissionNotice: (Player, string) -> () = function(_player: Player, _message: string) end
function Service.setPermissionValidator(
	validator: (Player, string, string?) -> boolean,
	notice: (Player, string) -> (),
	parkingValidator: ((Player, string) -> boolean)?
)
	canDrive = validator
	canPark = parkingValidator or validator
	permissionNotice = notice
end

local function simulationOwner(record: any, driver: Player?)
	local car = record.car
	if record.simulationDriver == driver then
		return
	end
	record.simulationDriver = driver
	record.physics.clear()
	for _, object in car.chassis:GetChildren() do
		if object:IsA("VectorForce") then
			object.Force = Vector3.zero
		end
	end
	car.model:SetAttribute("SimulationDriver", if driver then driver.UserId else 0)
	car.model:SetAttribute("SimulationLease", (car.model:GetAttribute("SimulationLease") or 0) + 1)
	if car.chassis.Parent and not car.chassis.Anchored then
		car.chassis:SetNetworkOwner(driver)
	end
	if driver then
		local tuned = Tuning.get(car.model:GetAttribute("CatalogId"))
		record.motionGuard = MotionGuard.new(
			if car.model:GetAttribute("VehicleKernel") == "DeliveryBikeV1"
				then 30 / 1.008
				elseif tuned then math.max(Config.ForwardSpeed, tuned.SpeedKmh / 1.008)
				else Config.ForwardSpeed
		)
		record.motionPosition = car.chassis.Position
	end
end

local function leave(record: any)
	simulationOwner(record, nil)
	if record.parkingLifecycle and (record.throttle ~= 0 or record.steer ~= 0) then
		record.parkingLifecycle.invalidate("NonNeutralExitRequest")
	end
	record.throttle, record.steer = 0, 0
	local humanoid = record.car.seat.Occupant
	if humanoid then
		humanoid.Sit = false
		local weld = record.car.seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		local character = humanoid.Parent
		task.defer(function()
			if
				character
				and character:IsA("Model")
				and character.Parent
				and record.car.model.Parent
			then
				character:PivotTo(record.car.chassis.CFrame * CFrame.new(-8, 2, 0))
			end
		end)
	end
end

local workParking: ((Player) -> { CFrame })? = nil
function Service.setWorkParking(resolver: (Player) -> { CFrame })
	workParking = resolver
end

local function parkFrame(player: Player, kind: string, ignoreKey: string?): CFrame?
	if kind == "Work" and workParking then
		return Service.findParking(player, workParking(player))
	end
	if kind == "Personal" then
		return Service.findParking(player, PersonalParking.Bays)
	end
	local registry = require(ReplicatedStorage.Shared.world.CityRegistry).active()
	if registry and registry.SpawnFrames[kind] then
		return Service.findParking(player, registry.SpawnFrames[kind])
	end
	if registry and registry.Manual then
		return nil
	end
	local base = if kind == "TestDrive" then DealerConfig.TestSpawn.Position else Map.Parking[kind]
	local bias = math.abs(player.UserId) % 3
	for offset = 0, 5 do
		local slot = (bias + offset) % 6
		local personalSlots = { -55, -40, -25, 25, 40, 55 }
		local isRoadJob = kind == "Taxi" or kind == "CarCourier" or kind == "Sanitation"
		local progress = slot * 45
		if FLEET_KINDS[kind] and not isRoadJob then
			local hub = WorldLayout.JobHubs[kind].Position
			local nearest = Routes.project(Routes.get(kind), Vector3.new(hub[1], hub[2], hub[3]))
			if nearest then
				progress += nearest.Progress
			end
		end
		local serviceFrame = if kind == "TestDrive"
			then DealerConfig.TestSpawn * CFrame.new(-slot * 12, 0, 0)
			elseif isRoadJob then FleetFactory.parkingFrame(kind, slot)
			elseif FLEET_KINDS[kind] then FleetFactory.spawnFrame(kind, progress)
			else nil
		if FLEET_KINDS[kind] and not serviceFrame then
			continue
		end
		local frame = serviceFrame
			or CFrame.new(
				base
					+ Vector3.new(
						if kind == "Work" or kind == "Training"
							then slot * 15
							else personalSlots[slot + 1],
						0,
						0
					)
			)
		-- Rail/line fleets remain on their authored route. Road-job positions
		-- come from bounded bays inside the visible parking area.
		-- All slots face their exit. The courier lot connects to the street on
		-- its -Z edge; facing the storefront forced an unnecessary tight U-turn.
		local clear = true
		for key, pending in pendingSpawns do
			if
				key ~= ignoreKey
				and typeof(pending) == "CFrame"
				and (pending.Position - frame.Position).Magnitude
					< (if serviceFrame and not isRoadJob then 40 else 14)
			then
				clear = false
			end
		end
		for _, record in records do
			if record.key == ignoreKey then
				continue
			end
			if
				(record.car.chassis.Position - frame.Position).Magnitude
					< (if serviceFrame and not isRoadJob then 40 else 14)
				or (
					record.reserved
					and (record.reserved.Position - frame.Position).Magnitude
						< (if serviceFrame and not isRoadJob then 40 else 14)
				)
			then
				clear = false
			end
		end
		if clear then
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = if player.Character
				then { player.Character }
				else {}
			local box = if serviceFrame
					and not isRoadJob
					and kind ~= "TestDrive"
				then Vector3.new(12, 7, 37)
				else Vector3.new(10, 7, 22)
			for _, part in workspace:GetPartBoundsInBox(frame * CFrame.new(0, 2, 0), box, params) do
				if
					part.CanCollide
					and (
						not ignoreKey
						or not records[ignoreKey]
						or not part:IsDescendantOf(records[ignoreKey].car.model)
					)
				then
					clear = false
					break
				end
			end
			if clear then
				return frame
			end
		end
	end
	return nil
end

function Service.get(player: Player, kind: string, id: string?): any
	if kind ~= "Personal" or id then
		return records[recordKey(player, kind, id)]
	end
	local nearest, distance = nil, math.huge
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for _, r in records do
		if r.owner ~= player or r.car.model:GetAttribute("VehicleKind") ~= "Personal" then
			continue
		end
		if r.car.seat.Occupant and r.car.seat.Occupant.Parent == player.Character then
			return r
		end
		local d = if root and root:IsA("BasePart")
			then (r.car.chassis.Position - root.Position).Magnitude
			else 0
		if d < distance then
			nearest, distance = r, d
		end
	end
	return nearest
end

function Service.findParking(player: Player, candidates: { CFrame }, ignoreId: string?): CFrame?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local frames = table.clone(candidates)
	table.sort(frames, function(a, b)
		return (a.Position - root.Position).Magnitude < (b.Position - root.Position).Magnitude
	end)
	local own = if ignoreId then Service.get(player, "Personal", ignoreId) else nil
	local ignore: { Instance } = { character :: Model }
	if own then
		table.insert(ignore, own.car.model)
	end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = ignore
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances, ray.RespectCanCollide = ignore, true
	for _, frame in frames do
		if not ParkingClearance.open(frame, overlap, ray) then
			continue
		end
		local clear = true
		for key, pending in pendingSpawns do
			if
				key ~= recordKey(player, "Personal", ignoreId)
				and typeof(pending) == "CFrame"
				and (pending.Position - frame.Position).Magnitude < 15
			then
				clear = false
			end
		end
		if clear then
			return frame
		end
	end
	return nil
end

-- DEV fixture is a server capability, never a VehicleControl action.
function Service.devFlip(player: Player): (boolean, string)
	local record = Service.get(player, "Personal")
	if not record then
		return false, L10n.source("Text.0f300271c7a2")
	end
	leave(record)
	record.physics.clear()
	local root = record.car.chassis
	root.Anchored = false
	root:SetNetworkOwner(nil)
	record.car.model:PivotTo(root.CFrame * CFrame.Angles(0, 0, math.pi))
	root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
	record.needsRecovery = true
	return true, L10n.source("Text.d486ab3010c1")
end

-- Verify the same original body/wheels used at spawn before charging a buyer.
-- Native bake failure must leave money/ownership and the live world untouched.
function Service.takeDepartureRecovery(player: Player): { [string]: boolean }?
	local id = departureRecovery[player.UserId]
	departureRecovery[player.UserId] = nil
	return id
end

function Service.prepareCatalog(catalogId: string): (boolean, string)
	local entry = Catalog.get(catalogId)
	if not entry or not MeshLibrary.has(entry.Asset) then
		return false, L10n.source("Text.f80181ab6aa6")
	end
	local ok, reason = pcall(Appearance.prepare, false, entry)
	if not ok then
		warn("[Vehicle] catalog preparation failed: " .. tostring(reason))
		return false, L10n.source("Text.79d97846e1fc")
	end
	return true, "Prepared"
end

function Service.remove(player: Player, kind: string, id: string?): (boolean, string)
	local record = Service.get(player, kind, id)
	if not record then
		return true, "AlreadyRemoved"
	end
	if record.car.seat.Occupant then
		return false, "ExitVehicleFirst"
	end
	if record.fleet then
		local ok, reason = record.fleet.destroy()
		if not ok then
			return false, reason
		end
	end
	if record.parkingLifecycle then
		record.parkingLifecycle.close("Removed")
	end
	record.connection:Disconnect()
	record.car.model:Destroy()
	records[record.key] = nil
	return true, "Removed"
end

local function spawn(
	player: Player,
	kind: string,
	catalogId: string?,
	options: any?
): (boolean, string)
	if Service.get(player, kind, if kind == "Personal" then catalogId or "volna" else nil) then
		return false, "AlreadySpawned"
	end
	local count = 0
	for _ in records do
		count += 1
	end
	for key in pendingSpawns do
		if key ~= recordKey(player, kind, catalogId) then
			count += 1
		end
	end
	local district = workspace:FindFirstChild("SamaraDistrict")
	local publicFleet = district and district:FindFirstChild("NPCTransit")
	if publicFleet then
		count += #publicFleet:GetChildren()
	end
	if count >= TransportConfig.FleetLimit then
		return false, "ServiceFleetFull"
	end
	local transitLine = options and options.TransitLineId
	local departureFrames = {}
	if transitLine then
		local registry = require(ReplicatedStorage.Shared.world.CityRegistry).active()
		local line = registry and registry.Transit.Lines[transitLine]
		if not line or line.Kind ~= kind then
			return false, "InvalidRequest"
		end
		local route = Routes.get(transitLine)
		local fleetConfig = require(script.Parent.ServiceVehicleConfig).get(kind)
		local height = fleetConfig.WheelRadius
			+ fleetConfig.SuspensionRestLength
			- fleetConfig.SuspensionSag
			+ 0.8
		local first = Routes.project(route, Vector3.new(table.unpack(line.Stops[1].RoutePosition)))
		for offset = 0, math.min(first.Progress - 20, 150), 48 do
			local pos, tangent = Routes.sample(route, offset)
			pos += Vector3.yAxis * height
			table.insert(departureFrames, CFrame.lookAt(pos, pos + tangent))
		end
	end
	local frame = if transitLine
		then Service.findParking(player, departureFrames)
		elseif options and typeof(options.ParkingFrame) == "CFrame" then Service.findParking(
			player,
			{ options.ParkingFrame }
		)
		else parkFrame(player, kind)
	if not frame then
		return false, "ParkingFull"
	end
	pendingSpawns[recordKey(player, kind, catalogId)] = frame
	local isFleet = FLEET_KINDS[kind] == true
	local appearance = if kind ~= "Work" and not isFleet
		then Catalog.get(catalogId or "volna")
		else nil
	if
		kind ~= "Work"
		and not isFleet
		and (not appearance or not MeshLibrary.has(appearance.Asset))
	then
		return false, L10n.source("Text.2f0ee4c421e2")
	end
	local bike = kind == "Work" or (appearance ~= nil and appearance.Id == "moped")
	if appearance and options and options.Color then
		appearance = table.clone(appearance)
		appearance.Paint = appearance.Colors[options.Color] or appearance.Paint
	end
	local definition: any = table.clone(Config)
	if appearance then
		definition.DriverOffset =
			Vector3.new(Config.DriverOffset.X, appearance.SeatY, Config.DriverOffset.Z)
	end
	definition.ModelName = kind
		.. "_"
		.. tostring(player.UserId)
		.. (if kind == "Personal" then "_" .. (catalogId or "volna") else "")
	local fleet: any = nil
	if isFleet then
		local reason
		fleet, reason = FleetFactory.create(folder, frame, kind, {
			Name = definition.ModelName,
			OwnerUserId = player.UserId,
			TransitLineId = transitLine,
		})
		if not fleet then
			return false, reason
		end
	end
	if fleet and transitLine then
		fleet.LineId = transitLine
		fleet.car.model:SetAttribute("TransitLineId", transitLine)
		if kind == "Tram" then
			fleet.car.model:AddTag("RoadOrderTram")
		end
	end
	local car = if fleet
		then fleet.car
		elseif bike then Moped.create(folder, frame, definition.ModelName)
		else Factory.create(folder, frame, definition, appearance)
	car.model:SetAttribute("OwnerUserId", player.UserId)
	car.model:SetAttribute("VehicleKind", kind)
	car.model:SetAttribute(
		"CatalogId",
		if appearance then appearance.Id elseif fleet then fleet.config.CatalogId else "moped"
	)
	car.chassis.Color = if kind == "Work"
		then Color3.fromRGB(225, 139, 61)
		else Color3.fromRGB(67, 131, 139)
	car.prompt.ObjectText = if kind == "Work"
		then L10n.source("Text.5137f44a10bb")
		elseif kind == "Training" then L10n.source("Text.a7a68713cd0b")
		elseif fleet then fleet.displayName
		else appearance.Name .. L10n.source("Text.28f9b92c505f")
	car.seat.Disabled = true
	local key = recordKey(player, kind, catalogId)
	local record: any = {
		key = key,
		owner = player,
		car = car,
		physics = if fleet
			then fleet.physics
			elseif bike then Moped.new(car)
			else Physics.new(car, Tuning.apply(Config, appearance and appearance.Id)),
		fleet = fleet,
		boardPassenger = if fleet then fleet.boardPassenger else nil,
		setDoorsOpen = if fleet then fleet.setDoorsOpen else nil,
		ejectPassengers = if fleet then fleet.ejectPassengers else nil,
		throttle = 0,
		steer = 0,
		lastInput = 0,
		tokens = 40,
		tokenTime = os.clock(),
		recovering = false,
		lastReset = -100,
		diagnosticTime = 0,
	}
	records[key] = record
	Equipment.attach(record)
	car.model:SetAttribute("ResetSerial", 0)
	car.chassis.Anchored = true
	car.model:SetAttribute("Parked", true)
	car.prompt.Enabled = true
	if kind == "CarCourier" then
		ParkingLifecycle.bind(record, {
			validateRecordNow = function(candidate: any): boolean
				return records[key] == candidate and canPark(player, kind)
			end,
		})
	end
	local function wake()
		if record.parkingLifecycle then
			record.parkingLifecycle.invalidate("Wake")
		end
		if car.chassis.Anchored then
			car.chassis.Anchored = false
			record.physics.clear()
			car.chassis:SetNetworkOwner(nil)
		end
		record.parkTime = 0
		car.model:SetAttribute("Parked", false)
	end
	car.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		record.throttle, record.steer, record.lastInput = 0, 0, 0
		Equipment.driverChanged(record)
		local humanoid = car.seat.Occupant
		local seatedPlayer = if humanoid and humanoid.Parent
			then Players:GetPlayerFromCharacter(humanoid.Parent :: Model)
			else nil
		if
			humanoid
			and (
				seatedPlayer ~= player
				or not canDrive(player, kind, car.model:GetAttribute("CatalogId"))
			)
		then
			-- Seat:Sit may still be parenting SeatWeld. Eject after that engine operation finishes.
			car.model:SetAttribute("DriverUserId", 0)
			car.prompt.Enabled = false
			task.defer(function()
				if car.model.Parent and car.seat.Occupant == humanoid then
					leave(record)
				end
			end)
			return
		end
		if seatedPlayer == player then
			wake()
		end
		car.prompt.Enabled = car.seat.Occupant == nil
		simulationOwner(record, nil)
		car.model:SetAttribute("DriverUserId", if seatedPlayer == player then player.UserId else 0)
	end)
	car.prompt.Triggered:Connect(function(requester)
		if
			requester == player
			and (
				record.needsRecovery
				or not canDrive(player, kind, car.model:GetAttribute("CatalogId"))
			)
		then
			permissionNotice(
				player,
				if kind == "Personal"
					then L10n.source("Text.c840166ec0f1")
					else L10n.source("Text.fab6368df46f")
			)
			return
		end
		local character = requester.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			requester == player
			and canDrive(player, kind, car.model:GetAttribute("CatalogId"))
			and not record.recovering
			and not record.needsRecovery
			and not car.seat.Occupant
			and humanoid
			and humanoid.Health > 0
			and root
			and root:IsA("BasePart")
			and (root.Position - car.seat.Position).Magnitude <= 14
		then
			wake()
			car.seat:Sit(humanoid)
		end
	end)
	local function reset()
		if kind == "Personal" then
			permissionNotice(player, L10n.source("Text.b18a5671433a"))
			return
		end
		if record.recovering or os.clock() - record.lastReset < 10 then
			return
		end
		local destination = parkFrame(player, kind, record.key)
		if not destination then
			return
		end
		record.recovering, record.lastReset = true, os.clock()
		car.model:SetAttribute("ResetSerial", (car.model:GetAttribute("ResetSerial") or 0) + 1)
		wake()
		record.reserved = destination
		local occupant = car.seat.Occupant
		local character = if occupant then occupant.Parent else nil
		leave(record)
		if fleet then
			fleet.ejectPassengers()
		end
		task.delay(0.2, function()
			if records[key] ~= record then
				return
			end
			-- Another moving car can enter a reserved area during the exit delay.
			local finalDestination = parkFrame(player, kind, record.key)
			if not finalDestination then
				record.reserved, record.recovering = nil, false
				return
			end
			record.reserved = finalDestination
			record.physics.clear()
			if fleet then
				fleet.reset(finalDestination, true)
			else
				car.model:PivotTo(finalDestination)
				car.chassis.AssemblyLinearVelocity, car.chassis.AssemblyAngularVelocity =
					Vector3.zero, Vector3.zero
			end
			if
				character
				and character:IsA("Model")
				and character.Parent
				and player.Character == character
			then
				character:PivotTo(finalDestination * CFrame.new(-8, 2, 0))
			end
			record.reserved = nil
			record.recovering = false
		end)
	end
	record.reset = reset
	record.connection = RunService.PreSimulation:Connect(function(dt)
		if not car.model.Parent or not car.chassis.Parent then
			record.needsRecovery = true
			return
		end
		if car.chassis.Anchored then
			return
		end
		local occupant = car.seat.Occupant
		local active = occupant ~= nil
			and occupant.Health > 0
			and occupant.Parent == player.Character
			and os.clock() - record.lastInput < 0.5
			and not record.recovering
			and canDrive(player, kind, car.model:GetAttribute("CatalogId"))
		if not active then
			record.throttle, record.steer = 0, 0
		end
		local throttle = record.throttle
		if kind == "Personal" and car.model:GetAttribute("FuelEmpty") == true then
			local forward = car.chassis.AssemblyLinearVelocity:Dot(car.chassis.CFrame.LookVector)
			if throttle * forward >= 0 then
				throttle = 0
			end
		end
		local localDriver = not fleet
			and occupant ~= nil
			and occupant.Parent == player.Character
			and occupant.Health > 0
			and canDrive(player, kind, car.model:GetAttribute("CatalogId"))
			and not record.recovering
			and os.clock() >= (record.serverOnlyUntil or 0)
			and os.clock() - record.lastInput < 0.5
		simulationOwner(record, if localDriver then player else nil)
		local speed = record.physics.step(throttle, record.steer, not active, dt, localDriver)
		if localDriver then
			local p = car.chassis.Position
			local delta = p - record.motionPosition
			local horizontal = (delta * Vector3.new(1, 0, 1)).Magnitude
			local params = RaycastParams.new()
			params.FilterDescendantsInstances = { car.model, player.Character }
			params.RespectCanCollide = true
			local ground = workspace:Raycast(p, Vector3.new(0, -12, 0), params)
			local valid, reason = MotionGuard.step(
				record.motionGuard,
				dt,
				horizontal,
				(car.chassis.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude,
				p.Y,
				ground ~= nil
			)
			if valid and horizontal > 0.5 then
				local hit = workspace:Blockcast(
					CFrame.new(record.motionPosition) * car.chassis.CFrame.Rotation,
					Vector3.new(1, 0.5, 1),
					delta,
					params
				)
				if hit and hit.Normal.Y < 0.5 then
					valid, reason = false, "ThroughWall"
				end
			end
			record.motionPosition = p
			if not valid then
				warn("[Vehicle] motion rejected: " .. reason)
				record.serverOnlyUntil = os.clock() + 30
				simulationOwner(record, nil)
				if kind == "Personal" then
					record.needsRecovery = true
					leave(record)
					car.chassis.Anchored = true
				else
					reset()
				end -- one recovery, never continuous body transforms
			end
		end
		record.diagnosticTime += dt
		if record.diagnosticTime >= 0.1 then
			record.diagnosticTime = 0
			car.model:SetAttribute("ForwardSpeed", speed)
		end
		local p = car.chassis.Position
		if
			p.Y < -20
			or p.X < WorldLayout.Min[1]
			or p.X > WorldLayout.Max[1]
			or p.Z < WorldLayout.Min[2]
			or p.Z > WorldLayout.Max[2]
		then
			if kind == "Personal" then
				record.needsRecovery = true
				simulationOwner(record, nil)
				leave(record)
				car.chassis.Anchored = true
			else
				reset()
			end
		end
		record.stuckTime = if active
				and math.abs(record.throttle) > 0.5
				and car.chassis.AssemblyLinearVelocity.Magnitude < 1
			then (record.stuckTime or 0) + dt
			else 0
		if record.stuckTime >= TransportConfig.StuckSeconds then
			record.wasStuck = true
		elseif
			active
			and car.chassis.AssemblyLinearVelocity.Magnitude > 3
			and car.chassis.CFrame.UpVector.Y > 0.8
		then
			record.wasStuck = false
		end
	end)
	return true, "Spawned"
end

function Service.spawn(
	player: Player,
	kind: string,
	catalogId: string?,
	options: any?
): (boolean, string)
	local key = recordKey(player, kind, catalogId)
	if records[key] or pendingSpawns[key] then
		return false, "AlreadySpawned"
	end
	if
		kind ~= "TestDrive"
		and not Map.Parking[kind]
		and not FLEET_KINDS[kind]
		and not (FACTION_KINDS[kind] and options and typeof(options.ParkingFrame) == "CFrame")
	then
		return false, "InvalidRequest"
	end
	pendingSpawns[key] = true
	local ok, success, reason = pcall(spawn, player, kind, catalogId, options)
	pendingSpawns[key] = nil
	if not ok then
		warn("[Vehicle] spawn failed: " .. tostring(success))
		local partial = records[key]
		if partial then
			if partial.parkingLifecycle then
				partial.parkingLifecycle.close("SpawnFailed")
			end
			if partial.connection then
				partial.connection:Disconnect()
			end
			records[key] = nil
		end
		local model = folder:FindFirstChild(
			kind
				.. "_"
				.. player.UserId
				.. (if kind == "Personal" then "_" .. (catalogId or "volna") else "")
		)
		if model then
			model:Destroy()
		end
		return false, "VehicleUnavailable"
	end
	return success, reason
end

-- Authoritative lifecycle cleanup only. No Remote accepts this capability.
function Service.cancelService(player: Player, kind: string): (boolean, string)
	if not FLEET_KINDS[kind] then
		return false, "InvalidRequest"
	end
	local record = Service.get(player, kind)
	if not record then
		return true, "AlreadyRemoved"
	end
	record.recovering = true
	if record.parkingLifecycle then
		record.parkingLifecycle.close("ServiceCancelled")
	end
	record.throttle, record.steer = 0, 0
	record.physics.clear()
	record.connection:Disconnect()
	local ok, reason = record.fleet.destroy(true)
	if ok then
		records[record.key] = nil
	end
	return ok, reason
end

-- Server-only completion capability; ordinary client removal still requires exit.
function Service.finish(player: Player, kind: string, id: string?): (boolean, string)
	if kind == "Personal" and not id then
		local ids = {}
		for _, r in records do
			if r.owner == player and r.car.model:GetAttribute("VehicleKind") == kind then
				table.insert(ids, r.car.model:GetAttribute("CatalogId"))
			end
		end
		for _, carId in ids do
			Service.finish(player, kind, carId)
		end
		return true, "Removed"
	end
	local record = Service.get(player, kind, id)
	if not record then
		return true, "AlreadyRemoved"
	end
	leave(record)
	if record.fleet then
		return Service.cancelService(player, kind)
	end
	if record.parkingLifecycle then
		record.parkingLifecycle.close("Finished")
	end
	record.connection:Disconnect()
	record.car.model:Destroy()
	records[record.key] = nil
	return true, "Removed"
end

function Service.start()
	for _, name in { "RPVehicle", "RPCharacter" } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable("RPVehicle", "RPCharacter", false)
	PhysicsService:CollisionGroupSetCollidable("RPVehicle", "RPVehicle", true)
	local function characterAdded(character: Model)
		local function assign(object: Instance)
			if object:IsA("BasePart") then
				object.CollisionGroup = "RPCharacter"
			end
		end
		for _, object in character:GetDescendants() do
			assign(object)
		end
		character.DescendantAdded:Connect(assign)
	end
	local function playerAdded(player: Player)
		player.CharacterAdded:Connect(characterAdded)
		if player.Character then
			characterAdded(player.Character)
		end
	end
	Players.PlayerAdded:Connect(playerAdded)
	for _, player in Players:GetPlayers() do
		playerAdded(player)
	end
	folder = Instance.new("Folder")
	folder.Name, folder.Parent = "Vehicles", workspace
	RunService.Heartbeat:Connect(function(dt)
		-- Inspect rest after the solver; PreSimulation includes gravity's pending step velocity.
		for _, record in records do
			local car = record.car
			record.equipmentElapsed = (record.equipmentElapsed or 0) + dt
			if record.equipmentElapsed >= 0.1 then
				record.equipmentElapsed = 0
				Equipment.tick(record, os.clock())
			end
			if car.model:GetAttribute("VehicleKind") == "Personal" then
				if car.seat.Occupant then
					record.driverAbsentSince = nil
				else
					record.driverAbsentSince = record.driverAbsentSince or os.clock()
					if
						os.clock() - record.driverAbsentSince >= TransportConfig.IdleSeconds
						and not record.idleBusy
						and os.clock() >= (record.nextIdleAttempt or 0)
						and personalIdle
					then
						record.idleBusy = true
						record.nextIdleAttempt = os.clock() + 2
						task.spawn(function()
							personalIdle(record.owner, record)
							record.idleBusy = false
						end)
						continue
					end
				end
			end
			if car.model:GetAttribute("VehicleKind") == "CarCourier" then
				-- Its narrow exit policy requires observed occupied rest. Never
				-- fall back to the old empty-car speed-only parking timer.
				continue
			end
			if car.chassis.Anchored then
				continue
			end
			if
				not car.seat.Occupant
				and not record.recovering
				and car.chassis.AssemblyLinearVelocity.Magnitude < 0.2
				and car.chassis.CFrame.UpVector.Y > 0.95
				and (car.model:GetAttribute("GroundedWheels") or 0)
					>= (if car.model:GetAttribute("VehicleKind") == "Personal"
							or car.model:GetAttribute("VehicleKernel") == "DeliveryBikeV1"
						then 2
						else 4)
			then
				record.parkTime = (record.parkTime or 0) + dt
				if record.parkTime >= 2 then
					record.physics.clear()
					car.chassis.Anchored = true
					car.model:SetAttribute("Parked", true)
				end
			else
				record.parkTime = 0
			end
		end
	end)
	local remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = "VehicleControl", ReplicatedStorage
	remote.OnServerEvent:Connect(function(player: Player, action: any, throttle: any, steer: any)
		for _, kind in KINDS do
			local record = Service.get(player, kind)
			if
				not record
				or record.recovering
				or not record.car.seat.Occupant
				or record.car.seat.Occupant.Parent ~= player.Character
			then
				continue
			end
			local now = os.clock()
			record.tokens = math.min(40, record.tokens + (now - record.tokenTime) * 25)
			record.tokenTime = now
			if record.tokens < 1 then
				return
			end
			record.tokens -= 1
			if action == "Exit" then
				leave(record)
			elseif
				canDrive(player, kind, record.car.model:GetAttribute("CatalogId"))
				and Equipment.handle(record, action, now)
			then
				-- Driver-only, rate-limited cosmetics; state is server replicated.
				return
			elseif action == "Reset" then
				if
					record.car.chassis.AssemblyLinearVelocity.Magnitude < 2
					or record.car.chassis.CFrame.UpVector.Y < 0.3
				then
					record.reset()
				end
			elseif
				action == "Drive"
				and canDrive(player, kind, record.car.model:GetAttribute("CatalogId"))
				and typeof(throttle) == "number"
				and typeof(steer) == "number"
				and throttle == throttle
				and steer == steer
				and math.abs(throttle) <= 1
				and math.abs(steer) <= 1
			then
				if record.parkingLifecycle and (throttle ~= 0 or steer ~= 0) then
					record.parkingLifecycle.invalidate("NonNeutralDrive")
				end
				record.throttle, record.steer, record.lastInput = throttle, steer, now
			end
			return
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, record in records do
			local kind = record.car.model:GetAttribute("VehicleKind")
			if record.owner == player then
				if record.parkingLifecycle then
					record.parkingLifecycle.close("PlayerRemoving")
				end
				if
					kind == "Personal"
					and (
						record.needsRecovery
						or record.car.chassis.CFrame.UpVector.Y < 0.35
						or record.wasStuck
						or (record.stuckTime or 0) >= TransportConfig.StuckSeconds
					)
				then
					departureRecovery[player.UserId] = departureRecovery[player.UserId] or {}
					departureRecovery[player.UserId][record.car.model:GetAttribute("CatalogId")] =
						true
				end
				leave(record)
				record.connection:Disconnect()
				if record.fleet then
					record.fleet.destroy(true)
				else
					record.car.model:Destroy()
				end
				records[record.key] = nil
			end
		end
	end)
end

return Service
