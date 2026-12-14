--!strict
local WorkChoice = require(game:GetService("ReplicatedStorage").Shared.civic.WorkChoice)

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Server work evidence for five distinct service fleets. This module does not
-- accept client positions/durations or pay for a static route/vehicle marker.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Routes = require(ReplicatedStorage.Shared.world.TransitRoutes)
local BoardingBay = require(script.Parent.TransitBoardingBay)
local PublicLines = require(ReplicatedStorage.Shared.world.TransitLineRegistry)
local Layout = require(ReplicatedStorage.Shared.world.ProductionLayout)
local Career = require(script.Parent.CareerRules)
local Gate = require(script.Parent.OperationGate)
local Economy = require(script.Parent.EconomyConfig)
local Civic = require(script.Parent.CivicProgression)
local readControls = require(script.Parent.TransportWorkControls)
local Weekly = require(script.Parent.WeeklyRankRules)
local FreightDwell = require(script.Parent.FreightDwell)
local Today = require(script.Parent.TodayRules)
local Service = {}
local PARKING_RADIUS = 32

-- Parking aprons can contain a separate painted lane. Use the authored access
-- point only for a parked vehicle whose nearest lane has no connection.
function Service.findParkedRoute(
	find: any,
	vehicle: Vector3,
	parking: Vector3,
	target: Vector3
): (any, string?)
	local path, reason = find(vehicle, target)
	if
		not path
		and reason == "DisconnectedRoadAccess"
		and (vehicle - parking).Magnitude <= PARKING_RADIUS
	then
		return find(parking, target)
	end
	return path, reason
end

function Service.orderedTransitStops(kind: string, stops: any, route: any, progress: number): any
	local ordered = table.clone(stops)
	table.sort(ordered, function(a, b)
		return Routes.ahead(route, progress, a.Progress) < Routes.ahead(route, progress, b.Progress)
	end)
	-- A suburban operation includes the return journey, not just the outbound
	-- half. Revisit the starting platform before committing the piecework pay.
	if kind == "Minibus" and #ordered > 0 then
		table.insert(ordered, ordered[1])
	end
	return ordered
end
-- A long rail platform serves a stopped car along its marked boarding edge.
-- Keep the narrow lateral bound so the parallel track cannot claim the stop.
local function atPlatform(stop: any, position: Vector3): boolean
	if stop.PublicPlatform then
		return PublicLines.containsVehicle(stop.PublicPlatform, position)
	end
	local offset = position - stop.Parking
	if not stop.BoardingLength then
		return offset.Magnitude <= 25
	end
	local along = offset:Dot(stop.Along)
	return math.abs(along) <= stop.BoardingLength / 2
		and (offset - stop.Along * along).Magnitude <= 8
end
local registry = {
	{
		Id = "Minibus",
		Name = L10n.source("Text.4300720c57f6"),
		Level = 4,
		Event = "MinibusPaid",
		Transit = true,
	},
	{
		Id = "CarCourier",
		Name = L10n.source("Text.6e6be42c9d97"),
		Level = 2,
		Event = "CarCourierPaid",
	},
	{
		Id = "Sanitation",
		Name = L10n.source("Text.8de278a534da"),
		Level = 3,
		Event = "SanitationPaid",
	},
	{
		Id = "Bus",
		Name = L10n.source("Text.797bedf5c18d"),
		Level = 4,
		Event = "BusPaid",
		Transit = true,
	},
	{
		Id = "Tram",
		Name = L10n.source("Text.9543c9fce56e"),
		Level = 6,
		Event = "TramPaid",
		Transit = true,
	},
	{
		Id = "Trolley",
		Name = L10n.source("Text.ceeaeb7ff87a"),
		Level = 6,
		Event = "TrolleyPaid",
		Transit = true,
	},
}

local function point(value: any): Vector3?
	local p = if typeof(value) == "Vector3"
		then value
		elseif type(value) == "table" then value.Position
		else nil
	if
		p == nil
		and type(value) == "table"
		and type(value[1]) == "number"
		and type(value[2]) == "number"
		and type(value[3]) == "number"
	then
		p = Vector3.new(value[1], value[2], value[3])
	end
	if typeof(p) ~= "Vector3" then
		return nil
	end
	for _, n in { p.X, p.Y, p.Z } do
		if n ~= n or math.abs(n) > 10000 then
			return nil
		end
	end
	return p
end

local function actor(player: Player): (BasePart?, Humanoid?)
	local model = player.Character
	local root = model and model:FindFirstChild("HumanoidRootPart")
	local human = model and model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
		return nil, nil
	end
	return root, human
end

local function speed(part: BasePart): number
	local n = part.AssemblyLinearVelocity.Magnitude
	return if n == n then n else math.huge
end

local function hasWorkSurface(current: any, position: Vector3): boolean
	if not current.floorRay then
		local ray = RaycastParams.new()
		ray.FilterDescendantsInstances =
			{ current.character, current.record.car.model, current.props }
		ray.RespectCanCollide = true
		ray.IgnoreWater = true
		current.floorRay = ray
	end
	local floor = workspace:Raycast(position, Vector3.new(0, -8, 0), current.floorRay)
	return floor ~= nil and floor.Normal.Y >= 0.65
end

local function remove(value: Instance?)
	if value then
		value:Destroy()
	end
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material =
		name, size, frame, color, Enum.Material.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
	p.Parent = parent
	return p
end

local function decoration(parent: Instance, frame: CFrame, label: string, color: Color3): Model
	local model = Instance.new("Model")
	model.Name = label
	local base = part(model, "Body", Vector3.new(1.6, 1.2, 1.2), frame, color)
	part(
		model,
		"Seal",
		Vector3.new(1.64, 0.12, 1.24),
		frame * CFrame.new(0, 0.3, 0),
		Color3.fromRGB(213, 205, 183)
	)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= base then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = base, p, p
		end
	end
	model.PrimaryPart, model.Parent = base, parent
	return model
end

local function rider(parent: Instance, origin: Vector3): any
	local model = Instance.new("Model")
	model.Name = "TransitResident"
	local human = Instance.new("Humanoid")
	human.DisplayName, human.RequiresNeck, human.WalkSpeed =
		L10n.source("Text.7add52daea44"), false, 9
	human.Parent = model
	local root: Part?
	for _, d in
		{
			{
				"HumanoidRootPart",
				Vector3.new(2, 2, 1),
				Vector3.zero,
				Color3.fromRGB(113, 104, 89),
			},
			{ "Torso", Vector3.new(2, 2, 1), Vector3.zero, Color3.fromRGB(113, 104, 89) },
			{
				"Head",
				Vector3.new(1.35, 1.35, 1.35),
				Vector3.new(0, 1.6, 0),
				Color3.fromRGB(216, 184, 154),
			},
			{
				"Left Arm",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(-1.4, 0, 0),
				Color3.fromRGB(113, 104, 89),
			},
			{
				"Right Arm",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(1.4, 0, 0),
				Color3.fromRGB(113, 104, 89),
			},
			{
				"Left Leg",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(-0.55, -2, 0),
				Color3.fromRGB(64, 72, 80),
			},
			{
				"Right Leg",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(0.55, -2, 0),
				Color3.fromRGB(64, 72, 80),
			},
		}
	do
		local p = part(model, d[1], d[2], CFrame.new(origin + Vector3.new(0, 3, 0) + d[3]), d[4])
		if p.Name == "HumanoidRootPart" then
			root, p.Transparency = p, 1
		end
	end
	assert(root, "Transit NPC root missing")
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p ~= root then
			local motor = Instance.new("Motor6D")
			motor.Part0, motor.Part1, motor.C0, motor.Parent =
				root, p, root.CFrame:ToObjectSpace(p.CFrame), root
		end
	end
	root.Massless = false
	model.Torso.CanCollide = true
	model.PrimaryPart, model.Parent = root, parent
	return { model = model, human = human, root = root }
end

local function walking(resident: any, value: boolean)
	resident.root.Massless = not value
	local torso = resident.model:FindFirstChild("Torso")
	if torso and torso:IsA("BasePart") then
		torso.CanCollide = value
	end
end

function Service.prioritizeLivePassengers(current: any, hasPlayer: boolean, now: number)
	if not hasPlayer then
		return
	end
	current.boarded, current.spawnBoarding = true, false
	if current.boarding then
		remove(current.boarding.model)
		current.boarding = nil
	end
	-- A decorative rider can get caught against the cabin after leaving its
	-- seat. Allow its normal exit first, then retire only that NPC while the
	-- bus is stopped with open doors. Never cancel a live passenger's fare
	-- because this optional animation did not reach the curb.
	if current.exiting and now - current.boardStarted >= 5 then
		remove(current.exiting.model)
		current.exiting = nil
	end
end

-- The normal end button must preserve everyone else's seat. A resident created
-- by this very shift may still be sitting in the coach after a player alights.
function Service.onlyJobResidentAboard(current: any, record: any): boolean
	if not current or not record or current.record ~= record or record.car.seat.Occupant then
		return false
	end
	local found = false
	for _, seat in record.car.passengerSeats do
		local human = seat.Occupant
		if human then
			if human.Parent and game.Players:GetPlayerFromCharacter(human.Parent) then
				return false
			end
			local owned = false
			for _, phase in { "onboard", "boarding", "exiting" } do
				local resident = current[phase]
				if resident and resident.human == human and resident.model == human.Parent then
					owned = true
					break
				end
			end
			if not owned then
				return false
			end
			found = true
		end
	end
	return found
end

function Service.new(context: any): any
	local city, profiles, vehicles, near =
		context.city, context.profiles, context.vehicles, context.near
	assert(
		city and profiles and vehicles and type(near) == "function",
		"Transport work needs server dependencies"
	)
	local clock = context.clock or os.clock
	local notify = context.notify or function(_player: Player, _message: string) end
	local api = {}
	local serial = 0
	local function row(kind: any): any
		for _, definition in registry do
			if definition.Id == kind then
				return definition
			end
		end
		return nil
	end
	function api.isScheduled(kind: string?): boolean
		local definition = row(kind)
		return definition ~= nil and definition.Transit == true
	end
	local function eligible(data: any, definition: any): boolean
		return data ~= nil
			and definition ~= nil
			and data.LicenseB == true
			and Career.level(data.Career.XP) >= definition.Level
	end
	local lines = city.registry and city.registry.Transit and city.registry.Transit.Lines or {}
	local byKind: any = {}
	for _, line in lines do
		byKind[line.Kind] = byKind[line.Kind] or {}
		table.insert(
			byKind[line.Kind],
			{ Id = line.Id, Number = line.Number, From = line.From, To = line.To }
		)
	end
	for _, choices in byKind do
		table.sort(choices, function(a, b)
			return tonumber(a.Number) < tonumber(b.Number)
		end)
	end
	local function plan(kind: string, lineId: string?): any
		local definition = row(kind)
		local raw = city.transportWork and city.transportWork[kind]
		if not definition or type(raw) ~= "table" or not point(raw.Hub) then
			return nil
		end
		local line = lineId and lines[lineId]
		if lineId and (not line or line.Kind ~= kind) then
			return nil
		end
		local result: any =
			{ Hub = point(raw.Hub), Parent = raw.RiderParent or city.model, LineId = lineId }
		if typeof(result.Parent) ~= "Instance" then
			return nil
		end
		if definition.Transit then
			local ok, route = pcall(function()
				return if line
					then Routes.get(line.Id)
					else raw.Route or Routes.get(raw.RouteId or kind)
			end)
			if
				not ok
				or type(route) ~= "table"
				or not route.Segments
				or typeof(result.Parent) ~= "Instance"
			then
				return nil
			end
			result.Route, result.Stops = route, {}
			local source = if line then line.Stops else raw.Stops or Layout.Stops
			for _, stop in source do
				if line or raw.Stops or stop.Route == (raw.RouteId or kind) then
					local stopPoint = point(stop.RoutePosition)
					local curb = point(stop.Position)
					local safe, projection =
						pcall(Routes.project, route, stopPoint or Vector3.new(0, -10000, 0))
					if
						not stopPoint
						or not curb
						or not safe
						or not projection
						or projection.Distance > 8
					then
						return nil
					end
					table.insert(result.Stops, {
						Id = stop.Id,
						Title = stop.Title or stop.Name or L10n.source("Text.065a18f569bf"),
						Position = curb,
						PublicPlatform = if line then stop else nil,
						Parking = stopPoint,
						Along = projection.Direction,
						BoardingLength = if city.manual and kind == "Tram"
							then stop.BoardingLength
							else nil,
						Progress = projection.Progress,
						Dwell = math.clamp(stop.DwellSeconds or 8, 4, 12),
					})
				end
			end
			if #result.Stops < 2 or #result.Stops > 16 then
				return nil
			end
		else
			result.Depot, result.Loading = point(raw.Depot), point(raw.Loading or raw.Depot)
			result.Route = raw.Route or Routes.drivingPath
			if not result.Depot or not result.Loading or type(result.Route) ~= "function" then
				return nil
			end
			local source = if kind == "CarCourier" then raw.Deliveries else raw.Bins
			if type(source) ~= "table" or #source < 3 then
				return nil
			end
			result.Stops = {}
			for i = 1, 3 do
				if type(source[i]) ~= "table" then
					return nil
				end
				local p, parking = point(source[i]), point(source[i].Parking or source[i])
				if not p or not parking or (p - parking).Magnitude > 45 then
					return nil
				end
				for _, existing in result.Stops do
					if (p - existing.Position).Magnitude < 24 then
						return nil
					end
				end
				table.insert(result.Stops, {
					Position = p,
					Parking = parking,
					Title = source[i].Title or (if kind == "CarCourier"
						then L10n.source("Text.3ab73abee3c7")
						else L10n.source("Text.b0cedecc718e")) .. " " .. i,
					Parcel = ({
						L10n.source("Text.ea8f0abef48d"),
						L10n.source("Text.9dd8c5a1e9a9"),
						L10n.source("Text.e14ee5296e47"),
					})[i],
				})
			end
		end
		return result
	end
	local function conflict(session: any, kind: string?): boolean
		return session.job == true
			or session.factoryJob == true
			or session.occupation ~= nil
			or session.taxiShift == true
			or session.taxiRequestId ~= nil
			or session.transitRide ~= nil
			or (session.transportJob ~= nil and session.transportJob ~= kind)
	end
	local function clear(current: any)
		remove(current.lift)
		remove(current.carry)
		remove(current.props)
		if current.onboard then
			remove(current.onboard.model)
		end
		if current.boarding then
			remove(current.boarding.model)
		end
		if current.exiting then
			remove(current.exiting.model)
		end
	end
	local function stage(current: any, name: string)
		current.stage, current.index, current.dwellPaid = name, current.index + 1, 0
		FreightDwell.interrupt(current)
		-- The motion baseline must have one timestamp. An external action can
		-- arrive just before Heartbeat; reusing older positions with a new clock
		-- turns ordinary drift into a false speed violation.
		local root = current.character and current.character:FindFirstChild("HumanoidRootPart")
		current.lastTick, current.lastPosition, current.lastRoot =
			clock(),
			current.record.car.chassis.Position,
			if root and root:IsA("BasePart") then root.Position else current.lastRoot
	end
	local function recordFor(player: Player, current: any): any
		local record = vehicles.get(player, current.kind)
		return if record == current.record
				and record
				and not record.recovering
				and record.lastReset == current.resetVersion
				and record.car.model.Parent
			then record
			else nil
	end
	local function reassertServerOwnership(player: Player, session: any, current: any): boolean
		local record, car = current.record, current.record.car
		local body = car.chassis
		local function live(): boolean
			local work = session.transportWork
			return work ~= nil
				and work.current == current
				and not work.cancelPending
				and not current.cancelled
				and recordFor(player, current) == record
				and body.Parent ~= nil
				and body:IsDescendantOf(car.model)
		end
		local function anchored(): boolean
			local root = body.AssemblyRootPart
			return body.Anchored or (root ~= nil and root.Anchored)
		end
		local function apply(): (boolean, string?)
			if not live() or anchored() then
				return true, nil
			end
			local checked, allowed, reason = pcall(body.CanSetNetworkOwnership, body)
			if not checked or not allowed then
				if not live() or anchored() then
					return true, nil
				end
				return false, tostring(if checked then reason else allowed)
			end
			local applied, failure = pcall(body.SetNetworkOwner, body, nil)
			if not applied and live() and not anchored() then
				return false, tostring(failure)
			end
			return true, nil
		end
		local function abort(reason: string?)
			if not live() then
				return
			end
			current.cancelled = true
			current.ownershipFailure = reason or "OwnershipUnavailable"
			-- Existing cancellation blocks Drive/actions and retries failed cleanup.
			api.cleanup(player, session)
			pcall(notify, player, L10n.source("Text.9e01361e8943"))
		end
		local ok, reason = apply()
		if not ok then
			abort(reason)
			return false
		end
		-- Assembly reconstruction may finish after the weld/detach operation.
		-- This one deferred attempt belongs only to the captured live record/task.
		task.defer(function()
			local restored, failure = apply()
			if not restored then
				abort(failure)
			end
		end)
		return true
	end
	local function roadLeg(current: any, target: Vector3, arrival: string): boolean
		local parking = if current.stage == "Load"
			then current.plan.Loading
			else current.plan.Stops[current.stop].Parking
		local ok, path = pcall(
			Service.findParkedRoute,
			current.plan.Route,
			current.record.car.chassis.Position,
			parking,
			target
		)
		if not ok or type(path) ~= "table" or #path < 2 or #path > 96 then
			return false
		end
		local points = {}
		for _, value in path do
			local p = point(value)
			if not p then
				return false
			end
			table.insert(points, p)
		end
		if
			(points[1] - current.record.car.chassis.Position).Magnitude > 90
			or (points[#points] - target).Magnitude > 25
		then
			return false
		end
		local length = 0
		for i = 2, #points do
			length += (points[i] - points[i - 1]).Magnitude
		end
		Gate.addRoute(current.economy, length)
		current.path, current.pathIndex, current.arrival, current.target =
			points, 1, arrival, target
		current.segmentStart = current.record.car.chassis.Position
		stage(current, "Drive")
		return true
	end
	local function transitLeg(current: any)
		current.legStartSeconds = current.activeSeconds
		current.weeklyLegStart = clock()
		current.weeklyArrival = nil
		current.weeklyLiveRiders = 0
		current.weeklyCarriedNPC = if current.onboard ~= nil then 1 else 0
		local projection = Routes.project(current.plan.Route, current.record.car.chassis.Position)
		assert(projection, "Transit route projection unavailable")
		local stop = current.stops[current.stop]
		current.progress, current.travelled, current.required =
			projection.Progress,
			0,
			Routes.ahead(current.plan.Route, projection.Progress, stop.Progress)
		Gate.addRoute(current.economy, current.required)
		current.target, current.lastPosition = stop.Parking, current.record.car.chassis.Position
		stage(current, "Drive")
	end
	local function newTask(player: Player, kind: string, configuration: any, record: any): any
		serial += 1
		local model = Instance.new("Model")
		model.Name = "TransportTask_" .. tostring(player.UserId)
		model.Parent = configuration.Parent
		local root = actor(player)
		local current: any = {
			id = HttpService:GenerateGUID(false),
			kind = kind,
			lineId = configuration.LineId,
			economy = Gate.begin(kind, record.car.chassis.Position, clock()),
			index = 1,
			stage = "Load",
			dwell = 0,
			activeSeconds = 0,
			stop = 1,
			loaded = 0,
			delivered = 0,
			record = record,
			resetVersion = record.lastReset,
			character = player.Character,
			plan = configuration,
			props = model,
			lastTick = clock(),
			lastPosition = record.car.chassis.Position,
			lastRoot = if root then root.Position else Vector3.zero,
			created = clock(),
			boxes = {},
			bins = {},
		}
		current.economy.Hold = Economy.Operations[kind].MinimumSeconds
		if row(kind).Transit then
			current.economy.Hold = 0
			for _, stop in configuration.Stops do
				current.economy.Hold += stop.Dwell
			end
			local projection = Routes.project(configuration.Route, record.car.chassis.Position)
			if
				not projection
				or projection.Distance > (if kind == "Tram" then 8 else 35)
				or not record.car.passengerSeats
				or #record.car.passengerSeats < 1
			then
				clear(current)
				return nil
			end
			current.stops = Service.orderedTransitStops(
				kind,
				configuration.Stops,
				configuration.Route,
				projection.Progress
			)
			if configuration.LineId or (city.manual and kind == "Tram") then
				-- The author orders the stops along the rails. A depot beside stop 1
				-- starts with boarding there, without paying for a stationary restart.
				current.stops = table.clone(configuration.Stops)
			end
			if not record.setDoorsOpen or not record.setDoorsOpen(false) then
				clear(current)
				return nil
			end
			transitLeg(current)
		elseif kind == "Sanitation" then
			for i, stop in configuration.Stops do
				local bin = decoration(
					model,
					CFrame.new(stop.Position + Vector3.new(0, 0.7, 0)),
					"CollectionBin" .. i,
					Color3.fromRGB(87, 116, 91)
				)
				bin.PrimaryPart.Anchored = true
				current.bins[i] = bin
			end
			if
				not record.car.chassis:FindFirstChild("ContainerLift")
				or not record.car.chassis:FindFirstChild("DumpPoint")
				or not roadLeg(current, configuration.Stops[1].Parking, "Attach")
			then
				clear(current)
				return nil
			end
		else
			current.target = configuration.Loading
		end
		return current
	end
	local function controls(current: any): (string, { string }, string?, number)
		return readControls(current, L10n)
	end
	local function workTarget(current: any): Vector3
		if current.stage == "Load" then
			return current.plan.Loading
		end
		if current.stage == "Carry" or current.stage == "Attach" or current.stage == "Drop" then
			return current.plan.Stops[current.stop].Position
		end
		if current.stage == "Take" then
			return (current.record.car.chassis.CFrame * CFrame.new(0, 0, 5)).Position
		end
		if current.stage == "Lift" then
			return current.record.car.chassis.ContainerLift.WorldPosition
		end
		if current.stage == "Unload" or current.stage == "Return" then
			return current.plan.Depot
		end
		return current.target
	end
	local function settle(player: Player, session: any, current: any): string
		if current.paying then
			return "ProfileBusy"
		end
		if not Gate.ready(current.economy, clock(), player.UserId) then
			return L10n.source("Text.26aeb14cc0fd")
		end
		current.finalizedSeconds = current.finalizedSeconds or math.floor(current.activeSeconds)
		if current.finalizedSeconds < 1 then
			return L10n.source("Text.becf29e990a8")
		end
		current.paying = true
		local paid = 0
		local safe, ok, reason = pcall(function()
			return profiles:apply(player.UserId, "transport-work:" .. current.id, function(data)
				paid = 0
				paid = Career.applyOperation(data, current.kind)
				if current.weeklyStops then
					Weekly.driver(
						data,
						os.time(),
						current.weeklyPassengers,
						current.weeklyStops,
						current.weeklyOntime
					)
				end
				if current.boardingCount or current.kind == "Tram" then
					Today.transit(
						data,
						math.floor(os.time() / 86400),
						current.boardingCount or 0,
						current.lineId
					)
				end
				Civic.event(data, row(current.kind).Event)
				return true, "TransportWorkPaid"
			end)
		end)
		current.paying = false
		if not safe or not ok then
			return if safe then reason else "OutcomeUnknown"
		end
		api.cleanup(player, session)
		return L10n.source("Text.e73def2e507d") .. paid .. L10n.source("Text.b1df99c1ce63")
	end
	local function cargoBox(current: any, index: number)
		local frame = current.record.car.chassis.CFrame * CFrame.new((index - 2) * 1.5, 0.8, 3.7)
		local model = decoration(
			current.props,
			frame,
			"Parcel" .. index,
			({
				Color3.fromRGB(191, 145, 88),
				Color3.fromRGB(98, 132, 160),
				Color3.fromRGB(157, 174, 159),
			})[index]
		)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent =
			current.record.car.chassis, model.PrimaryPart, model.PrimaryPart
		current.boxes[index] = model
	end
	local function transitStop(current: any)
		current.weeklyArrival = current.weeklyArrival or clock()
		local stop = current.stops[current.stop]
		current.target = stop.Parking
		if current.onboard then
			local exiting = current.onboard
			current.onboard, current.exiting = nil, exiting
			exiting.human.Sit = false
			local seat = current.record.car.passengerSeats[1]
			if typeof(seat) == "Instance" then
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
			end
			walking(exiting, true)
			exiting.phase = "Door"
		end
		local publicTram = city.manual and current.kind == "Tram" and not current.lineId
		current.spawnBoarding = not publicTram and current.stop < #current.stops
		current.boarded = publicTram or current.stop == #current.stops
		current.boardStarted = clock()
		current.secondsBeforeBoarding = current.activeSeconds
		stage(current, "Board")
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if
			action ~= "TransportStart"
			and action ~= "TransportNext"
			and action ~= "TransportAct"
			and action ~= "TransportEnd"
		then
			return nil
		end
		if payload ~= nil and (type(payload) ~= "string" or #payload > 320) then
			return "InvalidRequest"
		end
		local root, human = actor(player)
		local data = profiles:get(player.UserId)
		if not root or not human or not data then
			return "ProfileBusy"
		end
		if action == "TransportEnd" then
			local work = session.transportWork
			if not work then
				return L10n.source("Text.0ca137cf5419")
			end
			if human.SeatPart then
				return L10n.source("Text.1392c4328982")
			end
			local ok, reason = vehicles.remove(player, work.kind)
			if not ok then
				if
					reason ~= "OccupantsMustExit"
					or not vehicles.cancelService
					or not Service.onlyJobResidentAboard(
						work.current,
						vehicles.get(player, work.kind)
					)
				then
					return reason
				end
			end
			api.cleanup(player, session)
			if session.transportWork then
				return "ProfileBusy"
			end
			return L10n.source("Text.a5daf6a8f812")
		end
		if action == "TransportStart" or action == "TransportNext" then
			local kind = if action == "TransportStart"
				then payload
				else session.transportWork and session.transportWork.kind
			local lineId = if action == "TransportStart"
					and type(kind) == "string"
					and lines[kind]
				then kind
				else session.transportWork and session.transportWork.lineId
			if lineId then
				kind = lines[lineId].Kind
			end
			local definition = row(kind)
			if not eligible(data, definition) then
				return L10n.source("Text.bd53128145f7")
			end
			if
				conflict(session, kind)
				or (
					session.transportWork
					and (action == "TransportStart" or session.transportWork.current)
				)
			then
				return L10n.source("Text.01d8c7599b3a")
			end
			if action == "TransportStart" and byKind[kind] and not lineId then
				return "InvalidRequest"
			end
			local configuration = plan(kind, lineId)
			if not configuration then
				return L10n.source("Text.c66fe6a03c84")
			end
			if
				action == "TransportStart"
				and (human.SeatPart or not near(player, configuration.Hub, 10))
			then
				return L10n.source("Text.9464e092faff")
			end
			local record = vehicles.get(player, kind)
			if action == "TransportStart" then
				local ok, reason = vehicles.spawn(
					player,
					kind,
					nil,
					if lineId then { TransitLineId = lineId } else nil
				)
				if not ok then
					return reason
				end
				record = vehicles.get(player, kind)
			end
			if
				not record
				or not record.car
				or not record.car.chassis
				or not record.car.model.Parent
			then
				return L10n.source("Text.246276ade090")
			end
			if
				action == "TransportNext"
				and not definition.Transit
				and (human.SeatPart or not near(player, configuration.Loading, 10))
			then
				return L10n.source("Text.cab0f8adbdb0")
			end
			local safe, current = pcall(newTask, player, kind, configuration, record)
			if not safe or not current then
				if action == "TransportStart" then
					vehicles.remove(player, kind)
				end
				return L10n.source("Text.07b075ee73d1")
			end
			session.transportWork, session.transportJob =
				{ kind = kind, lineId = lineId, current = current }, kind
			return L10n.source("Text.ad78bf75b406")
		end
		local current = session.transportWork and session.transportWork.current
		if not current or current.paying then
			return L10n.source("Text.6482b2c8c099")
		end
		if current.cancelled then
			return L10n.source("Text.792135e398c8")
		end
		local id, index, choice = string.match(payload or "", "^([^|]+)|(%d+)|([^|]+)$")
		if id ~= current.id or tonumber(index) ~= current.index then
			return "WrongOrder"
		end
		if current.finalizedSeconds then
			local legacy = L10n.source("Text.2748b74f56bd"):sub(2)
			if
				current.stage ~= "Payment" or not WorkChoice.resolve(choice, "Payment", { legacy })
			then
				return "WrongChoice"
			end
			return settle(player, session, current)
		end
		local record = recordFor(player, current)
		if not record or not eligible(data, row(current.kind)) then
			return L10n.source("Text.a4648a38b67a")
		end
		local _, options, expected, required = controls(current)
		choice = WorkChoice.resolve(choice, current.stage, options)
		if not choice or choice ~= expected then
			return "WrongChoice"
		end
		local transit = row(current.kind).Transit
		if speed(record.car.chassis) > 1.2 then
			return L10n.source("Text.b96cd8e4fa32")
		end
		if transit then
			if
				record.car.seat.Occupant ~= human
				or not atPlatform(current.stops[current.stop], record.car.chassis.Position)
			then
				return L10n.source("Text.94bafaa0d145")
			end
		else
			if
				human.SeatPart
				or not near(player, workTarget(current), 8)
				or human.MoveDirection.Magnitude >= 0.1
				or (root.Position - current.lastRoot).Magnitude > 0.08
				or current.dwell + 1e-5 < required
			then
				return L10n.source("Text.574417f1cc87")
			end
			local parking = if current.stage == "Load"
				then current.plan.Loading
				elseif
					current.stage == "Unload" or current.stage == "Return"
				then current.plan.Depot
				else current.plan.Stops[current.stop].Parking
			if (record.car.chassis.Position - parking).Magnitude > PARKING_RADIUS then
				return L10n.source("Text.73c767cd27dc")
			end
		end
		local cargoTopology = current.stage == "Load" or current.stage == "Take"
		if current.stage == "Load" then
			if
				(root.Position - (record.car.chassis.CFrame * CFrame.new(0, 0, 5)).Position).Magnitude
				> 12
			then
				return L10n.source("Text.66c5a0a91cbe")
			end
			if
				current.loaded == 2 and not roadLeg(current, current.plan.Stops[1].Parking, "Take")
			then
				return "WorkRouteUnavailable"
			end
			current.loaded += 1
			cargoBox(current, current.loaded)
			if current.loaded < 3 then
				stage(current, "Load")
			end
		elseif current.stage == "Take" then
			remove(current.boxes[current.stop])
			current.boxes[current.stop] = nil
			local model = decoration(
				player.Character,
				root.CFrame * CFrame.new(0, -0.1, -1.4),
				"CarriedParcel",
				Color3.fromRGB(190, 148, 91)
			)
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = root, model.PrimaryPart, model.PrimaryPart
			current.carry = model
			stage(current, "Carry")
		elseif current.stage == "Carry" then
			if not current.carry or current.carry.Parent ~= player.Character then
				return "ParcelMissing"
			end
			local nextStop = current.stop + 1
			if current.stop < 3 then
				if not roadLeg(current, current.plan.Stops[nextStop].Parking, "Take") then
					return "WorkRouteUnavailable"
				end
			elseif not roadLeg(current, current.plan.Depot, "Return") then
				return "WorkRouteUnavailable"
			end
			remove(current.carry)
			current.carry = nil
			current.delivered += 1
			if nextStop <= 3 then
				current.stop = nextStop
			end
		elseif current.stage == "Attach" then
			local bin = current.bins[current.stop]
			local lift = record.car.chassis.ContainerLift
			if (lift.WorldPosition - current.plan.Stops[current.stop].Position).Magnitude > 12 then
				return L10n.source("Text.b5e0a336b1cd")
			end
			bin:PivotTo(lift.WorldCFrame)
			bin.PrimaryPart.Anchored = false
			local motor = Instance.new("Motor6D")
			motor.Name, motor.Part0, motor.Part1, motor.C0, motor.Parent =
				"ServiceContainerLift",
				record.car.chassis,
				bin.PrimaryPart,
				lift.CFrame,
				record.car.chassis
			current.lift = motor
			stage(current, "Lift")
		elseif current.stage == "Lift" then
			stage(current, "Drop")
		elseif current.stage == "Drop" then
			local completedStop = current.stop
			if completedStop < 3 then
				if
					not roadLeg(current, current.plan.Stops[completedStop + 1].Parking, "Attach")
				then
					return "WorkRouteUnavailable"
				end
			elseif not roadLeg(current, current.plan.Depot, "Unload") then
				return "WorkRouteUnavailable"
			end
			remove(current.lift)
			current.lift = nil
			local bin = current.bins[completedStop]
			bin.PrimaryPart.Anchored = true
			bin:PivotTo(
				CFrame.new(current.plan.Stops[completedStop].Position + Vector3.new(0, 0.7, 0))
			)
			record.car.model:SetAttribute("WasteLoads", completedStop)
			if completedStop < 3 then
				current.stop = completedStop + 1
			end
		elseif current.stage == "Unload" then
			record.car.model:SetAttribute("WasteLoads", 0)
			stage(current, "Payment")
			return settle(player, session, current)
		elseif current.stage == "Return" then
			stage(current, "Payment")
			return settle(player, session, current)
		elseif current.stage == "StopReady" then
			local stop = current.stops[current.stop]
			current.riderCurb = stop.Position
			local roadEdge = current.kind == "Minibus" and stop.PublicPlatform ~= nil
			if current.lineId and (roadEdge or stop.BoardingLength) then
				local cityRoot = workspace:FindFirstChild("City")
				local door = (record.car.chassis.CFrame * CFrame.new(6, 0, -6)).Position
				local curb = if cityRoot
					then BoardingBay.find(cityRoot, stop, door, roadEdge)
					else nil
				if not curb then
					if roadEdge then
						return L10n.source("Polish.AlignMinibus")
					end
					return require(ReplicatedStorage.Shared.localization.MarkerLabels).TramAlignDoors
				end
				current.riderCurb = curb
			end
			if not record.setDoorsOpen or not record.setDoorsOpen(true) then
				return "DoorsUnavailable"
			end
			transitStop(current)
		elseif current.stage == "Board" then
			if current.dwell + 1e-5 < required or not current.boarded or current.exiting then
				return L10n.source("Text.166cb0ba9029")
			end
			if context.canDepart and not context.canDepart(record) then
				return L10n.source("Text.4d23c8644692")
			end
			if not record.setDoorsOpen(false) then
				return "StopBeforeClosingDoors"
			end
			local served = current.travelled >= 4
				and current.weeklyLegStart ~= nil
				and current.weeklyArrival ~= nil
			local punctual = if served
					and Weekly.onTime(
						current.kind,
						current.required,
						current.weeklyArrival - current.weeklyLegStart
					)
				then 1
				else 0
			local riders = (current.weeklyCarriedNPC or 0) + (current.weeklyLiveRiders or 0)
			if city.manual and current.kind == "Tram" then
				local final = current.stop == #current.stops
				local paid = 0
				if current.travelled >= 4 then
					local seconds = math.floor(current.activeSeconds - current.legStartSeconds)
					current.paying = true
					local safe, ok, reason = pcall(function()
						return profiles:apply(
							player.UserId,
							"tram-stop:" .. current.id .. ":" .. current.stop,
							function(candidate)
								paid =
									Career.applyTramStop(candidate, seconds, #current.stops, final)
								if served then
									Weekly.driver(candidate, os.time(), riders, 1, punctual)
								end
								if final then
									Today.transit(
										candidate,
										math.floor(os.time() / 86400),
										current.boardingCount or 0,
										current.lineId
									)
									Civic.event(candidate, "TramPaid")
								end
								return true, "TramStopPaid"
							end
						)
					end)
					current.paying = false
					if not safe or not ok then
						record.setDoorsOpen(true)
						return if safe then reason else "OutcomeUnknown"
					end
				end
				if final then
					api.cleanup(player, session)
				else
					current.stop += 1
					transitLeg(current)
				end
				local labels = require(ReplicatedStorage.Shared.localization.MarkerLabels)
				return string.format(if final then labels.TramFinal else labels.TramStop, paid)
			end
			if served and current.weeklyCollectedStop ~= current.stop then
				current.weeklyCollectedStop = current.stop
				current.weeklyStops = (current.weeklyStops or 0) + 1
				current.weeklyOntime = (current.weeklyOntime or 0) + punctual
				current.weeklyPassengers = (current.weeklyPassengers or 0) + riders
			end
			if current.stop == #current.stops then
				stage(current, "Payment")
				return settle(player, session, current)
			end
			current.stop += 1
			transitLeg(current)
		else
			return "WrongOrder"
		end
		if cargoTopology and not reassertServerOwnership(player, session, current) then
			return L10n.source("Text.1158ea76d9ad")
		end
		if current.lineId then
			local nextInstruction = controls(current)
			return nextInstruction
		end
		return L10n.source("Text.2d891da5142f")
	end
	function api.canDrive(player: Player, session: any, kind: string): boolean
		local work = session and session.transportWork
		if
			not work
			or work.kind ~= kind
			or conflict(session, kind)
			or not eligible(profiles:get(player.UserId), row(kind))
		then
			return false
		end
		local current = work.current
		return not work.cancelPending
			and (
				current == nil
				or (
					not current.finalizedSeconds
					and not current.cancelled
					and (
						current.stage == "Drive"
						or current.stage == "StopReady"
						or current.stage == "Load"
						or current.stage == "Take"
						or current.stage == "Attach"
					)
				)
			)
	end
	-- Read-only parking permission. It grants no input/seat/payout capability.
	function api.canPark(player: Player, session: any, kind: string): boolean
		if api.canDrive(player, session, kind) then
			return true
		end
		local work = session and session.transportWork
		local current = work and work.current
		return kind == "CarCourier"
			and work ~= nil
			and work.kind == kind
			and not work.cancelPending
			and not conflict(session, kind)
			and eligible(profiles:get(player.UserId), row(kind))
			and current ~= nil
			and current.kind == kind
			and current.stage == "Return"
			and not current.cancelled
			and not current.finalizedSeconds
			and recordFor(player, current) ~= nil
	end
	function api.tick(player: Player, session: any, _dt: number)
		local current = session.transportWork and session.transportWork.current
		if not current or current.finalizedSeconds then
			return
		end
		if current.cancelled then
			api.cleanup(player, session)
			return
		end
		-- B-006: the 1800 s limit used to count wall time from the start of the
		-- shift, so a slow but honest run (refuse truck, bus) was aborted. It now
		-- measures time without progress (new stage or confirmed active seconds).
		local progressKey =
			`{current.stage}:{current.pathIndex}:{current.index}:{current.stop}:{current.loaded}:{current.delivered}`
		if current.seenActive ~= current.activeSeconds or current.seenKey ~= progressKey then
			current.seenActive, current.seenKey, current.lastProgress =
				current.activeSeconds, progressKey, clock()
		end
		local root, human = actor(player)
		local record = recordFor(player, current)
		if
			not root
			or not human
			or not record
			or player.Character ~= current.character
			or clock() - (current.lastProgress or current.created) > 1800
		then
			api.cleanup(player, session)
			notify(player, L10n.source("Text.7d1a80a5fd59"))
			return
		end
		local now = clock()
		local elapsed = now - current.lastTick
		local previous, previousRoot = current.lastPosition, current.lastRoot
		local p = record.car.chassis.Position
		current.lastTick, current.lastPosition, current.lastRoot = now, p, root.Position
		if elapsed <= 0 or elapsed > 0.75 then
			if not row(current.kind).Transit then
				FreightDwell.interrupt(current)
			end
			return
		end
		local moved = (p - previous).Magnitude
		if
			not point(p)
			or speed(record.car.chassis) > 110
			or moved / elapsed > 110
			or (root.Position - previousRoot).Magnitude / elapsed > 110
		then
			api.cleanup(player, session)
			notify(player, L10n.source("Text.e7bc2f8fbe4e"))
			return
		end
		local transit = row(current.kind).Transit
		if current.stage == "Drive" then
			if record.car.seat.Occupant ~= human then
				return
			end
			if transit then
				local projection = Routes.project(current.plan.Route, p, current.progress, 80)
				if
					not projection
					or projection.Distance > (if current.kind == "Tram" then 8 else 35)
				then
					current.offRoute = (current.offRoute or 0) + elapsed
					if current.offRoute > 3 then
						api.cleanup(player, session)
						notify(player, L10n.source("Text.69c97be01948"))
					end
					return
				end
				current.offRoute = 0
				local delta =
					Routes.delta(current.plan.Route, current.progress, projection.Progress)
				current.progress = projection.Progress
				if math.abs(delta) / elapsed > 110 then
					api.cleanup(player, session)
					notify(player, L10n.source("Text.a4a4509ac445"))
					return
				end
				if
					current.onboard
					and record.car.passengerSeats[1].Occupant ~= current.onboard.human
				then
					api.cleanup(player, session)
					return
				end
				current.travelled += delta
				if
					delta / elapsed >= 1
					and (
						not current.onboard
						or record.car.passengerSeats[1].Occupant == current.onboard.human
					)
				then
					current.activeSeconds = math.min(900, current.activeSeconds + elapsed)
				end
				local stop = current.stops[current.stop]
				local alongTolerance = if stop.BoardingLength then stop.BoardingLength / 2 else 20
				if
					current.travelled + alongTolerance >= current.required
					and math.abs(Routes.delta(current.plan.Route, current.progress, stop.Progress)) <= alongTolerance
					and atPlatform(stop, p)
				then
					stage(current, "StopReady")
				end
			else
				local target = current.path[current.pathIndex]
				if not target then
					if (p - current.target).Magnitude <= 25 then
						stage(current, current.arrival)
					end
					return
				end
				local progress = (previous - target).Magnitude - (p - target).Magnitude
				local a = if current.pathIndex > 1
					then current.path[current.pathIndex - 1]
					else current.segmentStart
				local direction = target - a
				local alpha = if direction:Dot(direction) > 0
					then math.clamp((p - a):Dot(direction) / direction:Dot(direction), 0, 1)
					else 0
				if
					moved / elapsed >= 1
					and progress >= moved * 0.35
					and (p - (a + direction * alpha)).Magnitude <= 35
				then
					current.activeSeconds = math.min(900, current.activeSeconds + elapsed)
				end
				if
					(p - target).Magnitude <= (if current.pathIndex == #current.path then 7 else 18)
				then
					current.pathIndex += 1
				end
			end
			return
		end
		if current.stage == "Board" then
			if
				speed(record.car.chassis) > 1.2
				or not atPlatform(current.stops[current.stop], p)
				or record.car.seat.Occupant ~= human
				or not record.car.model:GetAttribute("DoorsOpen")
			then
				return
			end
			local hasPlayer = false
			for _, seat in record.car.passengerSeats do
				local occupant = seat.Occupant
				if occupant and game.Players:GetPlayerFromCharacter(occupant.Parent) then
					hasPlayer = true
				end
			end
			Service.prioritizeLivePassengers(current, hasPlayer, now)
			local stop = current.stops[current.stop]
			local door = (record.car.chassis.CFrame * CFrame.new(6, 0, -6)).Position
			if current.exiting then
				local resident = current.exiting
				local target = if resident.phase == "Door"
					then door
					else current.riderCurb or stop.Position
				resident.human:MoveTo(target)
				local distance = (resident.root.Position - target).Magnitude
				if distance < 4 then
					if resident.phase == "Door" then
						resident.phase = "Curb"
					else
						remove(resident.model)
						current.exiting = nil
					end
				elseif
					current.kind == "Minibus"
					and BoardingBay.stalled(resident, resident.phase, distance, now)
				then
					-- This NPC has already left its seat. A blocked exit must not
					-- prevent the next passenger from even starting to walk.
					remove(resident.model)
					current.exiting = nil
				end
			elseif current.spawnBoarding and not current.boarding then
				current.boarding = rider(current.plan.Parent, current.riderCurb or stop.Position)
				current.spawnBoarding = false
			end
			if current.boarding then
				local resident = current.boarding
				local seat = record.car.passengerSeats[1]
				if seat.Occupant == resident.human then
					current.onboard, current.boarding, current.boarded = resident, nil, true
					current.boardingCount = (current.boardingCount or 0) + 1
				elseif resident.root and resident.root.Parent then
					local target = if resident.phase == "Seat" then seat.Position else door
					resident.human:MoveTo(target)
					local distance = (resident.root.Position - target).Magnitude
					if
						current.kind == "Minibus"
						and BoardingBay.stalled(resident, resident.phase or "Door", distance, now)
						and record.setDoorsOpen(false)
					then
						remove(resident.model)
						current.boarding = nil
						current.activeSeconds = current.secondsBeforeBoarding
						stage(current, "StopReady")
						notify(player, L10n.source("Polish.AlignMinibus"))
						return
					end
					if distance <= 4 then
						resident.phase = "Seat"
					end
					if
						resident.phase == "Seat"
						and (resident.root.Position - seat.Position).Magnitude <= 10
						and not seat.Occupant
					then
						walking(resident, false)
						local boarded = record.boardPassenger(resident.human, 1)
						if not boarded then
							walking(resident, true)
						end
					end
				end
			end
			if
				current.kind ~= "Minibus"
				and now - current.boardStarted > 45
				and (not current.boarded or current.exiting or current.boarding)
			then
				api.cleanup(player, session)
				notify(player, L10n.source("Text.e14c1c2bb331"))
				return
			end
			local required = stop.Dwell
			local credit = math.min(elapsed, math.max(0, required - current.dwell))
			current.dwell += credit
			current.activeSeconds = math.min(900, current.activeSeconds + credit)
			return
		end
		local _, _, expected, required = controls(current)
		if not expected then
			return
		end
		if human.SeatPart or speed(record.car.chassis) > 1.2 then
			FreightDwell.interrupt(current)
			return
		end
		local target = workTarget(current)
		local walkingDistance = (root.Position - previousRoot).Magnitude
		local approachProgress = (previousRoot - target).Magnitude
			- (root.Position - target).Magnitude
		if
			walkingDistance / elapsed >= 0.75
			and walkingDistance / elapsed <= 25
			and approachProgress >= walkingDistance * 0.35
		then
			FreightDwell.interrupt(current)
			current.activeSeconds = math.min(900, current.activeSeconds + elapsed)
		else
			local atRest = speed(root) < 1
			local allowed = near(player, target, 8)
				and human.MoveDirection.Magnitude < 0.1
				and (atRest or hasWorkSurface(current, root.Position))
			local credit =
				FreightDwell.sample(current, elapsed, walkingDistance, allowed, atRest, required)
			current.activeSeconds = math.min(900, current.activeSeconds + credit)
			if current.stage == "Lift" and current.lift then
				local alpha = current.dwell / required
				current.lift.C0 = record.car.chassis.ContainerLift.CFrame
					* CFrame.new(0, alpha * 2, -alpha * 0.8)
					* CFrame.Angles(math.rad(-100) * alpha, 0, 0)
			end
		end
	end
	local function payText(data: any, kind: string): string
		local xp = if data then data.Career.XP else 0
		if city.manual and kind == "Tram" then
			return tostring(Career.rate(Career.level(xp), kind, data and data.Career.Operations))
				.. require(ReplicatedStorage.Shared.localization.MarkerLabels).TramRate
		end
		return Career.payText(xp, kind, data and data.Career.Operations)
	end
	function api.snapshot(session: any, data: any): any
		local jobs = {}
		for _, definition in registry do
			table.insert(jobs, {
				Id = definition.Id,
				Lines = byKind[definition.Id],
				Name = definition.Name,
				Level = definition.Level,
				Unlocked = eligible(data, definition),
				Available = plan(
					definition.Id,
					if byKind[definition.Id] then byKind[definition.Id][1].Id else nil
				) ~= nil,
				PayText = payText(data, definition.Id),
			})
		end
		local work = session.transportWork
		local current = work and work.current
		local taskData: any = nil
		if current then
			local title, choices, _, required = controls(current)
			taskData = {
				Id = current.id,
				Kind = current.kind,
				Index = current.index,
				Stage = current.stage,
				Stop = current.stop,
				Count = if current.stops then #current.stops else 3,
				Title = title,
				Choices = choices,
				Target = if current.stage == "Drive"
					then (current.path and current.path[current.pathIndex]) or current.target
					else workTarget(current),
				Progress = if required > 0 then math.clamp(current.dwell / required, 0, 1) else nil,
				PayText = payText(data, current.kind),
			}
		end
		return {
			TransportJobs = jobs,
			TransportWork = if work then { Kind = work.kind, Task = taskData } else nil,
		}
	end
	function api.cleanup(player: Player, session: any)
		local work = session.transportWork
		if not work then
			return
		end
		work.cancelPending = true
		if work.current then
			work.current.cancelled = true
		end
		local safe, ok = pcall(function()
			return if vehicles.cancelService
				then vehicles.cancelService(player, work.kind)
				else vehicles.remove(player, work.kind)
		end)
		if not safe or not ok then
			return
		end
		if work.current then
			clear(work.current)
		end
		session.transportWork = nil
		if session.transportJob == work.kind then
			session.transportJob = nil
		end
	end
	return api
end

return Service
