--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Bounded force-driven scheduled fleet. No money,
-- XP, client transport authority, vehicle CFrame animation or hidden recovery.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Layout = require(ReplicatedStorage.Shared.world.ProductionLayout)
local Routes = require(ReplicatedStorage.Shared.world.TransitRoutes)
local Factory = require(script.Parent.Parent.vehicle.ServiceVehicleFactory)
local Driver = require(script.Parent.Parent.vehicle.RouteDriver)
local Meshes = require(script.Parent.Parent.world.MeshLibrary)
local Service = {}
local CityRegistry = require(ReplicatedStorage.Shared.world.CityRegistry).active()
local current: any = nil
function Service.depotStop(stops: any, kind: string, hub: Vector3?): string
	local selected, distance = stops[1].Id, math.huge
	for _, stop in stops do
		if stop.Id == kind .. "_Depot" then
			return stop.Id
		end
		local d = if hub then (stop.Position - hub).Magnitude else math.huge
		if d < distance then
			selected, distance = stop.Id, d
		end
	end
	return selected
end

-- A tile's CSG bounding box also covers the empty asphalt inside its curb.
-- Query the actual collision shape; a broad-phase box falsely parked the
-- entire fleet on otherwise clear turns. The probe never participates in physics.
function Service.obstacleAhead(
	root: BasePart,
	envelope: Vector3,
	probe: BasePart,
	overlap: OverlapParams
): boolean
	-- Suspension roll/pitch is local to the chassis. Extrapolating that tilt
	-- 33 studs ahead sinks the sensor into a 0.8-stud curb on a clear road.
	local forward = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	probe.CFrame = CFrame.lookAt(root.Position, root.Position + forward)
		* CFrame.new(0, 1, -envelope.Z / 2 - 9)
	for _, hit in workspace:GetPartsInPart(probe, overlap) do
		local model = hit:FindFirstAncestorOfClass("Model")
		if hit.CanCollide or (model and model:FindFirstChildOfClass("Humanoid")) then
			return true
		end
	end
	return false
end

local function canYieldRoute(record: any, manual: boolean): boolean
	if record.status == "Dwell" then
		return manual or record.currentStop == record.depotStop
	end
	if not manual then
		return false
	end
	if record.status == "Running" then
		return record.stuckFor >= 5
	end
	return record.status == "Aborted"
		and record.fault == "BlockedOrStuckWatchdog"
		and record.abortHookCompleted
end

-- Pure bounded recovery gate. Only the blocked-watchdog episode is eligible;
-- no position correction, driver replacement or financial action happens here.
function Service.recoveryReady(state: any, now: number, conditions: any): boolean
	if
		conditions.Fault ~= "BlockedOrStuckWatchdog"
		or not conditions.Stopped
		or not conditions.DriverValid
		or not conditions.RouteValid
		or not conditions.Empty
		or not conditions.AbortHookCompleted
		or not conditions.FinanceClear
		or not conditions.PathClear
	then
		state.clearSince = nil
		return false
	end
	if not state.clearSince or now < state.clearSince then
		state.clearSince = now
	end
	return now - state.clearSince >= 2
end

-- Pure deadline calculation, shared by the real Dwell gate and its tests.
function Service.exitHoldDeadline(now: number, departure: number, previous: number?): number?
	if
		now ~= now
		or departure ~= departure
		or math.abs(now) >= 1e12
		or math.abs(departure) >= 1e12
	then
		return nil
	end
	if previous ~= nil then
		return if previous == previous and math.abs(previous) < 1e12 then previous else nil
	end
	return math.min(now + 1, departure + 1)
end

local function invoke(hooks: any, name: string, ...: any)
	local callback = hooks[name]
	if type(callback) == "function" then
		local arguments = table.pack(...)
		task.defer(function()
			local ok, reason = pcall(callback, table.unpack(arguments, 1, arguments.n))
			if not ok then
				warn("[NPCTransit] " .. name .. ":" .. tostring(reason))
			end
		end)
	end
end

local function stopsFor(kind: string, route: any): { any }
	local stops = {}
	for _, stop in Layout.Stops do
		if stop.Route == kind then
			local p = stop.RoutePosition
			local projection = Routes.project(route, Vector3.new(p[1], p[2], p[3]))
			assert(projection and projection.Distance < 0.1, "Authored stop is off route")
			table.insert(stops, {
				Id = stop.Id,
				Name = stop.Name,
				Progress = projection.Progress,
				Position = Vector3.new(stop.Position[1], stop.Position[2], stop.Position[3]),
				RoutePosition = projection.Position,
				DwellSeconds = math.max(8, stop.DwellSeconds),
			})
		end
	end
	table.sort(stops, function(a, b)
		return a.Progress < b.Progress
	end)
	assert(#stops >= 2 and #stops <= 24, "Transit stop budget exceeded")
	return stops
end

local function driverRig(
	template: Model,
	car: any,
	parent: Instance,
	kind: string
): (Model, Humanoid)
	local model = template:Clone()
	model.Name, model.ModelStreamingMode = "Driver_" .. kind, Enum.ModelStreamingMode.Atomic
	model:SetAttribute("NPCTransitDriver", true)
	local human = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	human.DisplayDistanceType, human.WalkSpeed, human.JumpPower, human.AutoRotate =
		Enum.HumanoidDisplayDistanceType.None, 0, 0, false
	for _, object in model:GetDescendants() do
		if object:IsA("BasePart") then
			-- Some authored R15 templates are anchored for their display pose.
			-- Every seated limb joins the same assembly as the moving chassis.
			object.Anchored, object.Massless, object.CanCollide, object.CanTouch, object.CanQuery =
				false, true, false, false, false
			object.CollisionGroup = "RPCharacter"
			if object.Name:find("Torso") or object.Name:find("Arm") then
				object.Color = Color3.fromRGB(76, 101, 119)
			elseif object.Name:find("Leg") or object.Name:find("Foot") then
				object.Color = Color3.fromRGB(47, 55, 65)
			else
				object.Color = Color3.fromRGB(206, 170, 137)
			end
		end
	end
	model.Parent = parent
	model:PivotTo(car.seat.CFrame * CFrame.new(0, 2, 0)) -- Initial driver spawn only.
	-- NPCs do not run the player's Animate LocalScript. Author one static
	-- seated pose through joint offsets, without adding an animation loop.
	for _, joint in model:GetDescendants() do
		if joint:IsA("Motor6D") then
			if joint.Name == "LeftHip" or joint.Name == "RightHip" then
				joint.C0 *= CFrame.Angles(math.rad(80), 0, 0)
			elseif joint.Name == "LeftKnee" or joint.Name == "RightKnee" then
				joint.C0 *= CFrame.Angles(math.rad(-80), 0, 0)
			elseif joint.Name == "LeftShoulder" or joint.Name == "RightShoulder" then
				joint.C0 *= CFrame.Angles(math.rad(35), 0, 0)
			end
		end
	end
	local head = model:FindFirstChild("Head") :: BasePart
	local cap = Meshes.place("CitizenCap", model, head.CFrame * CFrame.new(0, 0.47, 0))
	for _, object in cap:GetDescendants() do
		if object:IsA("BasePart") then
			object.Massless, object.Anchored, object.CanCollide, object.CanTouch, object.CanQuery =
				true, false, false, false, false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = head, object, object
		end
	end
	car.seat:Sit(human)
	return model, human
end

function Service.start(city: any, initialHooks: any?): any
	if current and not current.stopped then
		return current
	end
	local parent = if typeof(city) == "Instance" then city else city.model
	assert(
		typeof(parent) == "Instance" and parent:IsA("Model"),
		"NPC transit requires the existing city model"
	)
	local hooks = initialHooks or {}
	local controller: any = { stopped = false, failures = {}, records = {} }
	current = controller -- Reserve the singleton before asynchronous asset preparation.
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "NPCTransit", parent
	local connection: RBXScriptConnection? = nil
	local promptConnections = {}
	local depot = Instance.new("Folder")
	depot.Name, depot.Parent = "TransitDepotStandby", game:GetService("ServerStorage")
	function controller.setPlayerDrivers(counts: any)
		for _, record in controller.records do
			record.retireRequested = record.FleetIndex <= (counts[record.kind] or 0)
			if not record.retireRequested and record.status == "Depot" then
				local clear = true
				for _, other in controller.records do
					if
						other ~= record
						and other.status ~= "Depot"
						and (other.car.chassis.Position - record.car.chassis.Position).Magnitude
							< 45
					then
						clear = false
					end
				end
				for _, player in Players:GetPlayers() do
					local root = player.Character
						and player.Character:FindFirstChild("HumanoidRootPart")
					if root and (root.Position - record.car.chassis.Position).Magnitude < 45 then
						clear = false
					end
				end
				if not clear then
					continue
				end
				local vehicles = workspace:FindFirstChild("Vehicles")
				for _, model in if vehicles then vehicles:GetChildren() else {} do
					local body = model:FindFirstChild("Chassis")
					if
						body
						and body:IsA("BasePart")
						and (body.Position - record.car.chassis.Position).Magnitude < 45
					then
						clear = false
					end
				end
				if not clear then
					continue
				end
				record.car.model.Parent = folder
				record.wake()
				record.car.seat:Sit(record.driver)
				record.status = if record.currentStop then "Dwell" else "Running"
				record.fault, record.stuckFor = nil, 0
				record.dwellSince, record.dwellStarted = os.clock(), os.clock()
				record.command = { Throttle = 0, Steer = 0, Parked = true }
				record.car.model:SetAttribute("TransitStatus", record.status)
				record.car.model:SetAttribute("TransitAbortReason", nil)
				record.setDoorsOpen(record.status == "Dwell")
			end
		end
	end
	function controller.get(kind: string): any
		return controller.records[kind]
	end
	function controller.vehicles(): { any }
		local result = {}
		for _, record in controller.records do
			table.insert(result, record)
		end
		return result
	end
	function controller.setHooks(nextHooks: any)
		hooks = nextHooks or {}
	end
	function controller.snapshot(): { any }
		local result = {}
		for _, record in controller.records do
			table.insert(result, {
				Id = record.Id,
				Kind = record.kind,
				Status = record.status,
				CurrentStop = record.currentStop,
				NextStop = record.stops[record.stopIndex].Id,
				Progress = record.progress,
				StopSequence = record.stopSequence,
				Fault = record.fault,
				Position = record.car.chassis.Position,
				Passengers = record.passengerCount,
			})
		end
		return result
	end
	function controller.platformContext(record: any, stopId: string?, sequence: number?): any?
		if not record or controller.records[record.FleetKey or record.kind] ~= record then
			return nil
		end
		return Factory.platformContext(record, stopId, sequence)
	end
	function controller.platformAccess(
		record: any,
		human: Humanoid,
		stopId: string?,
		sequence: number?
	): any?
		if not controller.platformContext(record, stopId, sequence) then
			return nil
		end
		return Factory.platformAccess(record, human, stopId, sequence)
	end
	function controller.canBoardPassenger(record: any, human: Humanoid, index: number?): boolean
		return controller.records[record.FleetKey or record.kind] == record
			and not record.retireRequested
			and record.status == "Dwell"
			and record.canBoardPassenger(human, index) == true
	end
	-- One immutable deadline per closing operation/stop. No request can extend
	-- this Dwell beyond its ordinary departure time plus one second.
	function controller.holdExit(record: any, access: any, id: string): boolean
		if type(access) ~= "table" or type(id) ~= "string" or #id < 8 or #id > 80 then
			return false
		end
		local currentAccess = controller.platformContext(record, access.StopId, access.Sequence)
		if
			not currentAccess
			or currentAccess.Platform ~= access.Platform
			or type(id) ~= "string"
		then
			return false
		end
		local now = os.clock()
		local stop = record.stops[record.stopIndex]
		if record.exitHoldSequence ~= record.stopSequence then
			record.exitHoldSequence, record.exitHolds = record.stopSequence, {}
		end
		if not record.exitHolds[id] then
			local count = 0
			for _ in record.exitHolds do
				count += 1
			end
			if count >= 16 then
				return false
			end
			record.exitHolds[id] = Service.exitHoldDeadline(
				now,
				record.dwellSince + stop.DwellSeconds
			) or 0
		end
		return record.exitHolds[id] > now
	end
	function controller.releaseExit(record: any, id: string)
		if record and record.exitHolds and record.exitHolds[id] then
			record.exitHolds[id] = 0 -- Retain the used ID; retry cannot renew it.
		end
	end
	function controller.boardPassenger(
		kind: string,
		human: Humanoid,
		index: number?
	): (boolean, string)
		local record = controller.records[kind]
		if not record or record.status ~= "Dwell" then
			return false, "ScheduledVehicleNotStopped"
		end
		return record.boardPassenger(human, index)
	end
	local function prompts(record: any, enabled: boolean)
		local access = if enabled
				and not record.retireRequested
				and type(hooks.onBoardRequest) == "function"
			then controller.platformContext(record)
			else nil
		if access and not record.platformPrompt then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText =
				"Board" .. record.Id,
				L10n.source("Text.b7a69d2a3700"),
				record.config.Name .. " • " .. record.stops[record.stopIndex].Name
			prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight =
				Enum.KeyCode.F, 10, false
			record.platformPrompt = prompt
			table.insert(
				promptConnections,
				prompt.Triggered:Connect(function(player)
					local character = player.Character
					local human = character and character:FindFirstChildOfClass("Humanoid")
					if human and controller.platformAccess(record, human) then
						invoke(hooks, "onBoardRequest", player, record, nil)
					else
						-- B-009: отказ не должен быть молчаливым.
						invoke(hooks, "onBoardDenied", player, record)
					end
				end)
			)
		end
		if record.platformPrompt then
			record.platformPrompt.Enabled = access ~= nil
			if access then
				record.platformPrompt.ObjectText = record.config.Name
					.. " • "
					.. record.stops[record.stopIndex].Name
				record.platformPrompt.Parent = access.PromptParent or access.Platform
			end
		end
		for _, seat in record.passengerSeats do
			local prompt = seat:FindFirstChild("EnterServicePassenger")
			if prompt and prompt:IsA("ProximityPrompt") then
				prompt.Enabled = enabled
					and not record.retireRequested
					and type(hooks.onBoardRequest) == "function"
			end
		end
	end
	local function abort(record: any, reason: string)
		if record.status == "Aborted" then
			return
		end
		record.status, record.fault, record.currentStop = "Aborted", reason, nil
		record.exitHolds = {}
		record.recovery, record.recoveryTime, record.abortHookCompleted = {}, 0, false
		record.car.model:SetAttribute("TransitStatus", "Aborted")
		record.car.model:SetAttribute("TransitAbortReason", reason)
		record.car.model:SetAttribute("TransitCurrentStop", nil)
		prompts(record, false)
		local callback = hooks.onAbort
		if type(callback) == "function" then
			task.defer(function()
				local ok, problem = pcall(callback, record, reason)
				record.abortHookCompleted = ok
				if not ok then
					record.abortHookError = tostring(problem)
					warn("[NPCTransit] onAbort:" .. tostring(problem))
				end
			end)
		else
			record.abortHookCompleted = true
		end
	end
	local function blocked(record: any): boolean
		return Service.obstacleAhead(
			record.car.chassis,
			record.config.Envelope,
			record.obstacleProbe,
			record.overlap
		)
	end
	function controller.stop()
		if controller.stopped then
			return
		end
		controller.stopped = true
		if connection then
			connection:Disconnect()
		end
		for _, value in promptConnections do
			value:Disconnect()
		end
		for _, record in controller.records do
			abort(record, "ServiceStopped")
			if record.platformPrompt then
				record.platformPrompt:Destroy()
			end
			record.destroy(true)
		end
		folder:Destroy()
		depot:Destroy()
	end
	if not require(script.Parent.Parent.world.CityActivityConfig).DriverlessTransit then
		return controller
	end
	if CityRegistry and CityRegistry.Manual then
		local fleet = CityRegistry.Transit.Fleet
		if fleet.Tram + fleet.Bus + fleet.Trolley == 0 then
			return controller
		end
	end
	local description = Instance.new("HumanoidDescription")
	local ok, template = pcall(function()
		Meshes.prepareAll({ "CitizenCap" })
		if CityRegistry and CityRegistry.Manual then
			local library = game.ServerStorage:FindFirstChild("CreatorStoreTemplates")
			local rigs = library and library:FindFirstChild("CitizenAvatars")
			local rig = rigs and rigs:FindFirstChild("Citizen01")
			if rig and rig:IsA("Model") then
				return rig:Clone()
			end
		end
		return Players:CreateHumanoidModelFromDescriptionAsync(
			description,
			Enum.HumanoidRigType.R15
		)
	end)
	description:Destroy()
	if not ok then
		table.insert(controller.failures, "DriverTemplateUnavailable:" .. tostring(template))
		return controller
	end
	for _, kind in { "Bus", "Tram", "Trolley" } do
		local fleetSize = if CityRegistry then CityRegistry.Transit.Fleet[kind] else 1
		for fleetIndex = 1, fleetSize do
			if controller.stopped then
				break
			end
			local record: any = nil
			local driver: Model? = nil
			local created, failure = pcall(function()
				local route = Routes.get(kind)
				local stops = stopsFor(kind, route)
				local index = if fleetIndex == 1
					then (if kind == "Trolley" then 2 else 1)
					else 1 + math.floor((fleetIndex - 1) * #stops / fleetSize)
				local origin = Factory.spawnFrame(kind, stops[index].Progress - 60)
				assert(origin, "Authored route spawn unavailable")
				local overlap = OverlapParams.new()
				overlap.MaxParts, overlap.RespectCanCollide = 32, true
				for _, hit in
					workspace:GetPartBoundsInBox(
						origin * CFrame.new(0, 3, 0),
						Vector3.new(11, 6, 37),
						overlap
					)
				do
					assert(
						not hit.CanCollide,
						"Scheduled spawn obstructed by " .. hit:GetFullName()
					)
				end
				local fleetKey = if fleetIndex == 1 then kind else kind .. ":" .. fleetIndex
				local result, reason =
					Factory.create(folder, origin, kind, { Name = "NPC_" .. fleetKey })
				assert(result, reason)
				record = result
				local human: Humanoid
				driver, human = driverRig(template, record.car, record.car.model, kind)
				local deadline = os.clock() + 2
				while record.car.seat.Occupant ~= human and os.clock() < deadline do
					task.wait()
				end
				assert(record.car.seat.Occupant == human, "NPC driver SeatWeld unavailable")
				record.Id, record.NPC, record.route, record.stops =
					"NPC" .. fleetKey, true, route, stops
				record.FleetKey, record.FleetIndex = fleetKey, fleetIndex
				local work = type(city) == "table"
					and city.transportWork
					and city.transportWork[kind]
				record.depotStop = Service.depotStop(stops, kind, work and work.Hub)
				record.stopIndex, record.stopSequence, record.status, record.driver =
					index, 0, "Running", human
				record.progress = Routes.normalize(route, stops[index].Progress - 60)
				record.stuckFor, record.decisionTime, record.age, record.passengerCount = 0, 0, 0, 0
				record.command = { Throttle = 0, Steer = 0, Parked = true }
				local probe = Instance.new("Part")
				probe.Name = "ObstacleProbe_" .. fleetKey
				probe.Size = Vector3.new(record.config.Envelope.X + 1, 5, 18)
				probe.Anchored, probe.Transparency = true, 1
				probe.CanCollide, probe.CanTouch, probe.CanQuery = false, false, false
				probe.Parent = folder
				record.obstacleProbe = probe
				overlap = OverlapParams.new()
				overlap.FilterType, overlap.FilterDescendantsInstances, overlap.MaxParts =
					Enum.RaycastFilterType.Exclude, { record.car.model, probe }, 64
				overlap.RespectCanCollide = false
				record.overlap = overlap
				for seatIndex, seat in record.passengerSeats do
					local prompt = seat:FindFirstChild("EnterServicePassenger") :: ProximityPrompt
					table.insert(
						promptConnections,
						prompt.Triggered:Connect(function(player)
							if record.status == "Dwell" then
								invoke(hooks, "onBoardRequest", player, record, seatIndex)
							end
						end)
					)
				end
				record.car.model:SetAttribute("NPCTransit", true)
				record.car.model:SetAttribute("TransitStatus", "Running")
				record.setDoorsOpen(false)
				record.wake()
				controller.records[fleetKey] = record
			end)
			if not created then
				if record then
					record.destroy(true)
				elseif driver then
					driver:Destroy()
				end
				table.insert(controller.failures, kind .. ":" .. tostring(failure))
			end
		end
	end
	template:Destroy()
	connection = RunService.PreSimulation:Connect(function(dt)
		if controller.stopped then
			return
		end
		local now = os.clock()
		for _, record in controller.records do
			local updated, failure = pcall(function()
				local root = record.car.chassis
				if record.status == "Depot" then
					return
				end
				if
					record.retireRequested
					and canYieldRoute(record, CityRegistry ~= nil and CityRegistry.Manual == true)
					and root.AssemblyLinearVelocity.Magnitude < 1.2
				then
					local empty = true
					for _, seat in record.passengerSeats do
						if seat.Occupant then
							empty = false
						end
					end
					if empty and (not hooks.canResume or hooks.canResume(record)) then
						prompts(record, false)
						record.physics.clear()
						root.AssemblyLinearVelocity, root.AssemblyAngularVelocity =
							Vector3.zero, Vector3.zero
						root.Anchored = true
						record.status = "Depot"
						record.car.model:SetAttribute("TransitStatus", "Depot")
						record.car.model.Parent = depot
						return
					end
				end
				record.age += math.min(dt, 0.1)
				record.decisionTime += dt
				if record.status == "Aborted" then
					record.physics.step(0, 0, true, dt)
					if root.AssemblyLinearVelocity.Magnitude <= record.config.BoardingSpeed then
						record.setDoorsOpen(true)
					end
					if record.fault == "BlockedOrStuckWatchdog" then
						record.recoveryTime += dt
						if record.recoveryTime >= 0.1 then
							record.recoveryTime = 0
							local empty, finance = true, true
							for _, seat in record.passengerSeats do
								if seat.Occupant then
									empty = false
									break
								end
							end
							if type(hooks.canResume) == "function" then
								local checked, allowed = pcall(hooks.canResume, record)
								finance = checked and allowed == true
							end
							local projection =
								Routes.project(record.route, root.Position, record.progress, 100)
							local routeValid = projection ~= nil
								and projection.Distance
									<= (if record.config.Mode == "GuidedTram" then 7 else 9)
							if routeValid then
								local command = Driver.command(
									record.route,
									record.config,
									root.CFrame,
									root.AssemblyLinearVelocity,
									record.progress,
									record.stops[record.stopIndex].Progress
								)
								routeValid = command.Fault == nil and command.Remaining >= -6
							end
							if
								Service.recoveryReady(record.recovery, now, {
									Fault = record.fault,
									Stopped = root.AssemblyLinearVelocity.Magnitude
										<= record.config.BoardingSpeed,
									DriverValid = record.driver.Health > 0
										and record.driver.Parent ~= nil
										and record.car.seat.Occupant == record.driver,
									RouteValid = routeValid,
									Empty = empty,
									AbortHookCompleted = record.abortHookCompleted,
									FinanceClear = finance,
									PathClear = not blocked(record),
								}) and record.setDoorsOpen(false)
							then
								record.status, record.fault, record.abortHookError =
									"Running", nil, nil
								record.stuckFor, record.progress, record.decisionTime =
									0, projection.Progress, 0
								record.command = { Throttle = 0, Steer = 0, Parked = true }
								record.resumeCount = (record.resumeCount or 0) + 1
								record.car.model:SetAttribute("TransitStatus", "Running")
								record.car.model:SetAttribute("TransitAbortReason", nil)
								record.car.model:SetAttribute("TransitResumes", record.resumeCount)
							end
						end
					end
					return
				end
				if record.car.seat.Occupant ~= record.driver or record.driver.Health <= 0 then
					abort(record, "DriverOccupancyLost")
					return
				end
				if record.decisionTime >= 0.05 then
					local elapsed = math.min(record.decisionTime, 0.2)
					record.decisionTime = 0
					local stop = record.stops[record.stopIndex]
					local command = Driver.command(
						record.route,
						record.config,
						root.CFrame,
						root.AssemblyLinearVelocity,
						record.progress,
						stop.Progress
					)
					if command.Fault then
						abort(record, command.Fault)
						return
					end
					record.progress, record.command = command.Progress, command
					local stopped = math.abs(command.Remaining) <= 6
						and root.AssemblyLinearVelocity.Magnitude <= 1.2
					if record.status == "Dwell" then
						command.Throttle, command.Steer, command.Parked = 0, 0, true
						if not stopped then
							if
								math.abs(command.Remaining) > 8
								or now - record.dwellStarted > 40
							then
								abort(record, "ScheduledStopStabilityLost")
								return
							end
							record.dwellSince = now
							prompts(record, false)
						elseif now - record.dwellSince >= stop.DwellSeconds then
							local held = false
							for _, deadline in record.exitHolds or {} do
								if deadline > now then
									held = true
								end
							end
							if held then
								prompts(record, true)
							else
								prompts(record, false)
								record.setDoorsOpen(false)
								record.status, record.currentStop = "Running", nil
								record.stopIndex = record.stopIndex % #record.stops + 1
								invoke(hooks, "onDepart", record, stop)
							end
						else
							prompts(record, true)
						end
					elseif stopped then
						record.status, record.currentStop, record.dwellSince = "Dwell", stop.Id, now
						record.dwellStarted = now
						record.stopSequence += 1
						record.setDoorsOpen(true)
						command.Throttle, command.Parked = 0, true
						prompts(record, true)
						invoke(hooks, "onStop", record, stop)
					end
					if record.status == "Running" then
						local obstacle = blocked(record)
						if obstacle then
							command.Throttle, command.Parked = 0, true
						end
						if
							root.AssemblyLinearVelocity.Magnitude < 0.8
							and (obstacle or command.Throttle > 0.2)
						then
							record.stuckFor += elapsed
						else
							record.stuckFor = 0
						end
						if record.stuckFor > 25 then
							abort(record, "BlockedOrStuckWatchdog")
						end
					else
						record.stuckFor = 0
					end
					local passengers = 0
					for _, seat in record.passengerSeats do
						if seat.Occupant then
							passengers += 1
						end
					end
					record.passengerCount = passengers
					record.car.model:SetAttribute("TransitStatus", record.status)
					record.car.model:SetAttribute("TransitCurrentStop", record.currentStop)
					record.car.model:SetAttribute(
						"TransitNextStop",
						record.stops[record.stopIndex].Id
					)
				end
				local command = record.command
				record.physics.step(
					command.Throttle,
					command.Steer,
					command.Parked or record.status == "Aborted",
					dt
				)
			end)
			if not updated then
				abort(record, "ControllerFailure:" .. tostring(failure))
				record.physics.clear()
			end
		end
	end)
	return controller
end

return Service
