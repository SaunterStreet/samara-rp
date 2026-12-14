--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Physical server trip evidence is separate from the durable money saga.
-- Client actions choose only existing IDs; never position, fare, time or XP.
local HttpService = game:GetService("HttpService")
local Economy = require(script.Parent.EconomyConfig)
local TaxiFare = require(script.Parent.TaxiFare)
local Career = require(script.Parent.CareerRules)
local Gate = require(script.Parent.OperationGate)
local Civic = require(script.Parent.CivicProgression)
local Service = {}
-- The authored taxi depot bay is 94 studs from its first road-lane point.
-- Permit the parking access, while keeping both road endpoints bounded.
function Service.routeEndpointsValid(
	pickup: Vector3,
	target: Vector3,
	first: Vector3,
	last: Vector3
): boolean
	local startGap, endGap = (first - pickup).Magnitude, (last - target).Magnitude
	return startGap == startGap and endGap == endGap and startGap <= 128 and endGap <= 25
end

function Service.playerWindow(created: number, now: number): boolean
	return created == created
		and now == now
		and math.abs(created) < 1e12
		and math.abs(now) < 1e12
		and now >= created
		and now - created < Economy.TimedRide.PlayerOfferSeconds
end

local function point(value: any): Vector3?
	local result = if typeof(value) == "Vector3"
		then value
		elseif type(value) == "table" then value.Position
		else nil
	if typeof(result) ~= "Vector3" then
		return nil
	end
	for _, component in { result.X, result.Y, result.Z } do
		if component ~= component or math.abs(component) > 10000 then
			return nil
		end
	end
	return result
end

local function actor(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
		return nil, nil
	end
	return root, human
end

local function lineDistance(p: Vector3, a: Vector3, b: Vector3): number
	local direction = b - a
	local squared = direction:Dot(direction)
	local alpha = if squared > 0 then math.clamp((p - a):Dot(direction) / squared, 0, 1) else 0
	return (p - (a + direction * alpha)).Magnitude
end

local function speed(part: BasePart): number
	local value = part.AssemblyLinearVelocity.Magnitude
	return if value == value then value else math.huge
end

local function npc(parent: Instance, id: string, pickup: Vector3): (Model, Humanoid)
	local model = Instance.new("Model")
	model.Name = "TaxiRider_" .. id
	local human = Instance.new("Humanoid")
	human.DisplayName, human.RequiresNeck, human.WalkSpeed =
		L10n.source("Text.7add52daea44"), false, 0
	human.Parent = model
	local root: Part?
	local torso: Part?
	for _, definition in
		{
			{ "HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.zero, Color3.fromRGB(72, 97, 113) },
			{ "Torso", Vector3.new(2, 2, 1), Vector3.zero, Color3.fromRGB(72, 97, 113) },
			{
				"Head",
				Vector3.new(1.35, 1.35, 1.35),
				Vector3.new(0, 1.6, 0),
				Color3.fromRGB(212, 178, 146),
			},
			{
				"Left Arm",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(-1.4, 0, 0),
				Color3.fromRGB(72, 97, 113),
			},
			{
				"Right Arm",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(1.4, 0, 0),
				Color3.fromRGB(72, 97, 113),
			},
			{
				"Left Leg",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(-0.55, -2, 0),
				Color3.fromRGB(54, 61, 71),
			},
			{
				"Right Leg",
				Vector3.new(0.8, 2, 0.8),
				Vector3.new(0.55, -2, 0),
				Color3.fromRGB(54, 61, 71),
			},
		}
	do
		local part = Instance.new("Part")
		part.Name, part.Size, part.Color = definition[1], definition[2], definition[4]
		part.CFrame = CFrame.new(pickup + Vector3.new(0, 3, 0) + definition[3])
		part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, true
		part.Parent = model
		if part.Name == "HumanoidRootPart" then
			root, part.Transparency = part, 1
		elseif part.Name == "Torso" then
			torso = part
		end
	end
	assert(root and torso, "Taxi rider body creation failed")
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part ~= root then
			local joint = Instance.new("Motor6D")
			joint.Name, joint.Part0, joint.Part1 = part.Name .. "Joint", root, part
			joint.C0, joint.Parent = root.CFrame:ToObjectSpace(part.CFrame), root
		end
	end
	root.Anchored = true
	model.PrimaryPart, model.Parent = root, parent
	return model, human
end

function Service.new(context: any): any
	local city, profiles, settlement, vehicles, near =
		context.city, context.profiles, context.settlement, context.vehicles, context.near
	assert(
		city and profiles and settlement and vehicles and type(near) == "function",
		"Taxi needs server dependencies"
	)
	local clock = context.clock or os.clock
	local notify = context.notify or function(_player: Player, _message: string) end
	local api = {}
	local sessions: { [number]: any } = {}
	local players: { [number]: Player } = {}
	local requests: { [string]: any } = {}
	local serial = 0
	local function plan(): any
		local raw = city.taxi
		if
			type(raw) ~= "table"
			or not point(raw.Hub)
			or type(raw.Route) ~= "function"
			or type(raw.Destinations) ~= "table"
			or #raw.Destinations < 2
		then
			return nil
		end
		local result: any = {
			Hub = point(raw.Hub),
			Destinations = {},
			NpcPickups = {},
			Route = raw.Route,
			RiderParent = raw.RiderParent or city.model,
		}
		local seen = {}
		for i, row in raw.Destinations do
			if
				i > 24
				or type(row.Id) ~= "string"
				or #row.Id > 40
				or not string.match(row.Id, "^[%w_-]+$")
				or seen[row.Id]
				or type(row.Title) ~= "string"
				or #row.Title > 160
				or not point(row.Position)
			then
				return nil
			end
			seen[row.Id] = true
			table.insert(
				result.Destinations,
				{ Id = row.Id, Title = row.Title, Position = point(row.Position) }
			)
		end
		for i, value in raw.NpcPickups or {} do
			local p = point(value)
			if i > 16 or not p then
				return nil
			end
			table.insert(result.NpcPickups, p)
		end
		return result
	end
	local function register(player: Player, session: any)
		players[player.UserId], sessions[player.UserId] = player, session
	end
	local function eligible(data: any): boolean
		return data ~= nil
			and Career.level(data.Career.XP) >= 3
			and data.LicenseB == true
			and data.Civic.Bank == true
	end
	local function conflict(session: any): boolean
		return session.job == true
			or session.factoryJob == true
			or session.occupation ~= nil
			or session.timedRide ~= nil
			or session.taxiRequestId ~= nil
			or session.transitRide ~= nil
			or (session.transportJob ~= nil and session.transportJob ~= "taxi")
	end
	local function destination(configuration: any, id: string): any
		for _, row in configuration.Destinations do
			if row.Id == id then
				return row
			end
		end
		return nil
	end
	local function route(
		configuration: any,
		pickup: Vector3,
		target: Vector3,
		friendRoadside: boolean?
	): ({ Vector3 }?, string?)
		local ok, raw, reason = pcall(configuration.Route, pickup, target)
		if not ok or type(raw) ~= "table" or #raw < 2 or #raw > 96 then
			return nil, reason or "RouteUnavailable"
		end
		local result = {}
		for _, value in raw do
			local p = point(value)
			if not p then
				return nil, "RouteInvalid"
			end
			if #result == 0 or (p - result[#result]).Magnitude > 1 then
				table.insert(result, p)
			end
		end
		if
			#result < 2
			or not Service.routeEndpointsValid(
				pickup,
				if friendRoadside then result[#result] else target,
				result[1],
				result[#result]
			)
			or (friendRoadside and (target - result[#result]).Magnitude > 150)
		then
			return nil, "RouteUnavailable"
		end
		return result, nil
	end
	local function recordFor(trip: any): any
		local record = vehicles.get(trip.driver, "Taxi")
		if
			record ~= trip.record
			or not record
			or record.recovering
			or record.lastReset ~= trip.resetVersion
			or not record.car
			or not record.car.model.Parent
		then
			return nil
		end
		return record
	end
	local function passenger(trip: any): Humanoid?
		if trip.npc then
			return if trip.npc.Parent and trip.npcHuman.Health > 0 then trip.npcHuman else nil
		end
		local _, human = actor(trip.rider)
		return if trip.rider.Character == trip.riderCharacter then human else nil
	end
	local function unseat(trip: any)
		local human = passenger(trip)
		local seat = trip.record and trip.record.car.passengerSeat
		if human and seat and seat.Occupant == human then
			human.Sit = false
			if typeof(seat) == "Instance" then
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
			end
			local character = if trip.rider then trip.rider.Character else nil
			local car = trip.record.car
			if character and speed(car.chassis) < 2 then
				task.defer(function()
					if
						trip.rider.Character == character
						and character.Parent
						and car.model.Parent
						and human.Parent == character
						and not human.SeatPart
						and speed(car.chassis) < 2
					then
						character:PivotTo(car.chassis.CFrame * CFrame.new(7, 2, 0))
					end
				end)
			end
		end
		if trip.npc then
			trip.npc:Destroy()
			trip.npc = nil
		end
	end
	local function detach(trip: any, message: string?, riderMessage: string?)
		requests[trip.id] = nil
		local driverSession = trip.driver and sessions[trip.driver.UserId]
		local riderSession = trip.rider and sessions[trip.rider.UserId]
		if driverSession and driverSession.taxiTrip == trip then
			driverSession.taxiTrip = nil
		end
		if riderSession and riderSession.taxiRequestId == trip.id then
			riderSession.taxiRequestId = nil
		end
		unseat(trip)
		if trip.driver and message then
			notify(trip.driver, message)
		end
		if trip.rider then
			notify(trip.rider, riderMessage or message)
		end
	end
	local function cancelled(trip: any, message: string): string
		if trip.cancelling then
			return L10n.source("Text.fd0b931700f2")
		end
		trip.cancelRequested, trip.cancelMessage = true, message
		if trip.kind == "Player" and trip.driver then
			-- Once work completion was submitted, only reconcile that exact
			-- completion; never let a disconnect race a possible credit/refund.
			trip.state, trip.cancelling, trip.lastAttempt =
				if trip.finalizedSeconds then "Payment" else "Cancel", true, clock()
			local ok, outcome = pcall(function()
				return if trip.finalizedSeconds
					then settlement.freezeWorkSeconds(trip.id, trip.finalizedSeconds)
					else settlement.cancelTrip({
						Id = trip.id,
						RiderId = trip.rider.UserId,
						DriverId = trip.driver.UserId,
						Fare = trip.fare,
					})
			end)
			trip.cancelling = false
			if
				not ok
				or (
					outcome.State ~= "Cancelled"
					and outcome.State ~= "Declined"
					and outcome.State ~= "Complete"
				)
			then
				unseat(trip)
				return L10n.source("Text.3ffe100dc3a5")
			end
		end
		detach(trip, message)
		return message
	end
	local function finishPayment(trip: any): string
		if trip.paying then
			return L10n.source("Text.9a520bcf4408")
		end
		trip.paying = true
		local ok, outcome = pcall(function()
			if trip.kind == "Player" then
				return settlement.freezeWorkSeconds(trip.id, trip.finalizedSeconds)
			end
			local paid = 0
			local accepted, reason = profiles:apply(
				trip.driver.UserId,
				"taxi-npc:" .. trip.id,
				function(data)
					paid = Career.applyOperation(data, "Taxi")
					Civic.event(data, "TaxiPaid")
					return true, "TaxiNpcPaid"
				end
			)
			return {
				State = if accepted then "Complete" else "Pending",
				DriverWage = paid,
				Reason = reason,
			}
		end)
		trip.paying, trip.lastAttempt = false, clock()
		if ok and outcome.State == "Complete" then
			local message = L10n.source("Text.392a33b08a64")
				.. tostring(outcome.DriverWage or 0)
				.. L10n.source("Text.1d3a81a595f2")
			detach(
				trip,
				message,
				L10n.source("Text.aea3e13cbefe") .. trip.fare .. L10n.source("Text.f8eada1b16ec")
			)
			return message
		end
		return L10n.source("Text.3899be8d1611")
	end
	local function startEscrow(trip: any): string
		local ok, outcome = pcall(settlement.reserveTrip, {
			Id = trip.id,
			RiderId = trip.rider.UserId,
			DriverId = trip.driver.UserId,
			Fare = trip.fare,
		})
		trip.lastAttempt = clock()
		if trip.cancelRequested then
			return cancelled(trip, trip.cancelMessage)
		end
		if not ok then
			return L10n.source("Text.48aad715d277")
		end
		if outcome.State == "Held" and outcome.WorkFrozen == false then
			trip.state = "Pickup"
			trip.lastTick, trip.lastPosition = clock(), trip.record.car.chassis.Position
			return L10n.source("Text.4fa5b735d1ca")
		elseif outcome.State == "Declined" or outcome.State == "Cancelled" then
			detach(trip, L10n.source("Text.30ede1b16760"))
			return L10n.source("Text.b685c9f2da22")
		end
		return L10n.source("Text.48aad715d277")
	end
	local function approach(configuration: any, record: any, pickup: Vector3): { Vector3 }?
		if (record.car.chassis.Position - pickup).Magnitude <= 22 then
			return {}
		end
		return route(configuration, record.car.chassis.Position, pickup)
	end
	local function attachDriver(
		trip: any,
		player: Player,
		session: any,
		record: any,
		path: { Vector3 }
	)
		trip.driver, trip.record, trip.resetVersion, trip.driverCharacter =
			player, record, record.lastReset, player.Character
		trip.economy = Gate.begin("Taxi", record.car.chassis.Position, clock())
		trip.economy.Hold = 6
		for _, points in { path, trip.path } do
			local length = 0
			for i = 2, #points do
				length += (points[i] - points[i - 1]).Magnitude
			end
			Gate.addRoute(trip.economy, length)
		end
		trip.activeSeconds, trip.index, trip.state =
			0, 1, if trip.kind == "Player" then "Escrow" else "Pickup"
		trip.approachPath, trip.approachIndex, trip.approachStart =
			path, 1, record.car.chassis.Position
		trip.lastTick, trip.lastPosition = clock(), record.car.chassis.Position
		session.taxiTrip = trip
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if string.sub(action, 1, 4) ~= "Taxi" then
			return nil
		end
		if context.participantReady and not context.participantReady(player, session) then
			return "TaxiRecoveryPending"
		end
		register(player, session)
		if payload ~= nil and (type(payload) ~= "string" or #payload > 80) then
			return "InvalidRequest"
		end
		local configuration, data = plan(), profiles:get(player.UserId)
		if not configuration then
			return L10n.source("Text.46dd18eeecc5")
		end
		if not data then
			return "ProfileBusy"
		end
		local root, human = actor(player)
		if not root or not human then
			return "CharacterUnavailable"
		end
		if action == "TaxiStart" then
			if not eligible(data) then
				return L10n.source("Text.58f75dd7c471")
			end
			if conflict(session) or session.taxiShift then
				return L10n.source("Text.099d0675beb3")
			end
			if human.SeatPart or not near(player, configuration.Hub, 10) then
				return L10n.source("Text.c6d225a8582f")
			end
			local ok, reason = vehicles.spawn(player, "Taxi")
			if not ok then
				return reason
			end
			local record = vehicles.get(player, "Taxi")
			if not record or not record.car or not record.car.passengerSeat then
				vehicles.remove(player, "Taxi")
				return L10n.source("Text.e5372c06eaea")
			end
			session.taxiShift, session.transportJob = true, "taxi"
			return L10n.source("Text.d3d727b646d4")
		elseif action == "TaxiRequest" or action == "TaxiFriend" then
			if
				require(script.Parent.RoadOrderRules).travelBlocked(data, os.time())
				or player:GetAttribute("InteriorId")
				or (session.rideCooldown or 0) > os.clock()
			then
				return "Unavailable"
			end
			if data.Civic.Bank ~= true then
				return L10n.source("Text.950dc1a9c9f9")
			end
			if conflict(session) or session.taxiShift or human.SeatPart then
				return L10n.source("Text.d841bee805bd")
			end
			local target = destination(configuration, payload)
			local path: { Vector3 }? = nil
			local reason: string? = nil
			if action == "TaxiFriend" then
				local id = tonumber(payload)
				local peer = id and id % 1 == 0 and game:GetService("Players"):GetPlayerByUserId(id)
				local peerRoot = if peer then actor(peer) else nil
				if not peerRoot or peer == player or peer:GetAttribute("InteriorId") then
					return L10n.source("PX.TaxiFriendGone")
				end
				path = route(configuration, root.Position, peerRoot.Position, true)
				if not path then
					return L10n.source("PX.TaxiFriendGone")
				end
				target = {
					Id = "FriendRoadside",
					Title = L10n.source("PX.TaxiFriendStop"),
					Position = path[#path],
				}
			end
			if not target or (target.Position - root.Position).Magnitude < 80 then
				return L10n.source("Text.574d458806e1")
			end
			if not path then
				path, reason = route(configuration, root.Position, target.Position)
			end
			if not path then
				return reason
			end
			local count = 0
			for _ in requests do
				count += 1
			end
			if count >= 64 then
				return L10n.source("Text.b57df7889bcb")
			end
			local id = HttpService:GenerateGUID(false)
			local trip: any = {
				id = id,
				kind = "Player",
				rider = player,
				riderCharacter = player.Character,
				pickup = root.Position,
				destination = target,
				path = path,
				fare = TaxiFare.quote(
					(root.Position - target.Position).Magnitude,
					Economy.LiveFares.Taxi
				),
				state = "Requested",
				created = clock(),
			}
			requests[id], session.taxiRequestId = trip, id
			for userId, driverSession in sessions do
				if
					driverSession.taxiShift
					and not driverSession.taxiTrip
					and players[userId]
					and players[userId] ~= player
				then
					notify(players[userId], L10n.source("Text.f0eb2a0360ff"), nil)
				end
			end
			return L10n.source("Text.83c523cf3ef8")
				.. " "
				.. trip.fare
				.. L10n.source("Text.67d71d2c029b")
		elseif action == "TaxiStopRequest" then
			local current = session.taxiRequestId and requests[session.taxiRequestId]
			if
				not current
				or current.id ~= payload
				or current.rider ~= player
				or current.state ~= "Driving"
			then
				return "WrongOrder"
			end
			current.stopRequested = true
			if current.driver then
				notify(current.driver, L10n.source("Text.0588f49f2886"), nil)
			end
			return L10n.source("Text.e3d95ca79dbf")
		elseif action == "TaxiCancel" then
			local trip = session.taxiTrip
				or (session.taxiRequestId and requests[session.taxiRequestId])
			if not trip or payload ~= trip.id then
				return "WrongOrder"
			end
			if trip.finalizedSeconds then
				return finishPayment(trip)
			end
			return cancelled(trip, L10n.source("Text.7e569ebbcbe7"))
		elseif action == "TaxiEnd" then
			if session.taxiTrip then
				return L10n.source("Text.b345a06b84be")
			end
			if not session.taxiShift then
				return L10n.source("Text.b25bba0a81cc")
			end
			local ok, reason = vehicles.remove(player, "Taxi")
			if not ok then
				return reason
			end
			session.taxiShift, session.transportJob = nil, nil
			return L10n.source("Text.e80a5ca4cb6e")
		end
		local trip = session.taxiTrip
		if action == "TaxiBoard" and session.taxiRequestId then
			trip = requests[session.taxiRequestId]
		end
		if action == "TaxiBoard" then
			if not trip or payload ~= trip.id or trip.state ~= "Pickup" then
				return "WrongOrder"
			end
			if trip.kind == "Player" and player ~= trip.rider then
				return L10n.source("Text.6fc99340ac29")
			end
			local record = recordFor(trip)
			local rider = passenger(trip)
			if
				not record
				or not rider
				or speed(record.car.chassis) > 1.2
				or (record.car.chassis.Position - trip.pickup).Magnitude > 22
			then
				return L10n.source("Text.76e7c4481f86")
			end
			if trip.approachIndex <= #trip.approachPath then
				return L10n.source("Text.c73117779e5b")
			end
			local sampleTime = clock() - trip.lastTick
			if
				sampleTime > 0
				and sampleTime <= 0.75
				and (record.car.chassis.Position - trip.lastPosition).Magnitude / sampleTime
					> 110
			then
				return cancelled(trip, L10n.source("Text.c0f47f08dfb8"))
			end
			local riderRoot = rider.Parent and rider.Parent:FindFirstChild("HumanoidRootPart")
			if
				not riderRoot
				or not riderRoot:IsA("BasePart")
				or (riderRoot.Position - record.car.passengerSeat.Position).Magnitude > 12
			then
				return L10n.source("Text.754e54e0a490")
			end
			if record.car.passengerSeat.Occupant and record.car.passengerSeat.Occupant ~= rider then
				return L10n.source("Text.8b18b04677d3")
			end
			if record.setDoorsOpen and not record.setDoorsOpen(true) then
				return L10n.source("Text.9e61051fc6b3")
			end
			if trip.npc then
				riderRoot.Anchored = false
			end
			local boarded = if record.boardPassenger then record.boardPassenger(rider, 1) else false
			if not boarded then
				if trip.npc then
					riderRoot.Anchored = true
				end
				return L10n.source("Text.8b5471b2a762")
			end
			trip.state, trip.lastTick, trip.lastPosition =
				"Boarding", clock(), record.car.chassis.Position
			return L10n.source("Text.c822ac04a840")
		end
		if not session.taxiShift or not eligible(data) or conflict(session) then
			return L10n.source("Text.5b7e2172c84e")
		end
		local record = vehicles.get(player, "Taxi")
		if not record then
			return L10n.source("Text.15bec2dbc631")
		end
		if action == "TaxiAccept" then
			if trip then
				return L10n.source("Text.3c72e279a4ef")
			end
			local request = requests[payload]
			if
				not request
				or request.state ~= "Requested"
				or not Service.playerWindow(request.created, clock())
				or request.rider == player
			then
				return "WrongOrder"
			end
			local riderSession = sessions[request.rider.UserId]
			if
				not riderSession
				or riderSession.taxiRequestId ~= request.id
				or (
					context.participantReady
					and not context.participantReady(request.rider, riderSession)
				)
			then
				return L10n.source("Text.dcb4a2204f1c")
			end
			local riderRoot, riderHuman = actor(request.rider)
			if
				not riderRoot
				or not riderHuman
				or riderHuman.SeatPart
				or (riderRoot.Position - request.pickup).Magnitude > 16
			then
				return L10n.source("Text.a9832e3dca48")
			end
			-- Claim in memory before the first durable/yielding operation.
			local approachPath = approach(configuration, record, request.pickup)
			if not approachPath then
				return L10n.source("Text.5050cf2195ef")
			end
			attachDriver(request, player, session, record, approachPath)
			return startEscrow(request)
		elseif action == "TaxiNpc" then
			if
				trip
				or #configuration.NpcPickups == 0
				or typeof(configuration.RiderParent) ~= "Instance"
			then
				return L10n.source("Text.4dbebfcd383e")
			end
			serial += 1
			local pickup = configuration.NpcPickups[(serial - 1) % #configuration.NpcPickups + 1]
			local target =
				configuration.Destinations[(serial - 1) % #configuration.Destinations + 1]
			if (pickup - target.Position).Magnitude < 80 then
				target = configuration.Destinations[serial % #configuration.Destinations + 1]
			end
			local path, reason = route(configuration, pickup, target.Position)
			if not path then
				return reason
			end
			local approachPath = approach(configuration, record, pickup)
			if not approachPath then
				return L10n.source("Text.5050cf2195ef")
			end
			local id = HttpService:GenerateGUID(false)
			local model, rider = npc(configuration.RiderParent, id, pickup)
			trip = {
				id = id,
				kind = "Npc",
				pickup = pickup,
				destination = target,
				path = path,
				fare = 0,
				npc = model,
				npcHuman = rider,
				created = clock(),
			}
			requests[id] = trip
			attachDriver(trip, player, session, record, approachPath)
			return L10n.source("Text.4e860e4b64d0")
		elseif action == "TaxiFinish" then
			if not trip or payload ~= trip.id then
				return "WrongOrder"
			end
			if trip.finalizedSeconds then
				return finishPayment(trip)
			end
			local current, rider = recordFor(trip), passenger(trip)
			if
				not current
				or trip.state ~= "Driving"
				or current.car.seat.Occupant ~= human
				or current.car.passengerSeat.Occupant ~= rider
				or not rider
				or trip.index <= #trip.path
				or (current.car.chassis.Position - trip.destination.Position).Magnitude > 25
				or speed(current.car.chassis) >= 2
			then
				return L10n.source("Text.55e949db70d6")
			end
			if not Gate.ready(trip.economy, clock(), player.UserId) then
				return L10n.source("Text.64d09367d6a0")
			end
			local seconds = math.floor(trip.activeSeconds)
			if seconds < 1 then
				return L10n.source("Text.2f8f1eefeeee")
			end
			trip.finalizedSeconds, trip.state = math.min(900, seconds), "Payment"
			return finishPayment(trip)
		end
		return "InvalidRequest"
	end
	function api.tick(player: Player, session: any, _dt: number)
		register(player, session)
		local now = clock()
		-- A disconnected participant may no longer own a session to tick. Keep
		-- unsettled cancellations discoverable here until journal proof, and
		-- ultimately through durable per-user indexes on the next login.
		for _, pending in requests do
			if
				pending.cancelRequested
				and not pending.cancelling
				and now - (pending.lastAttempt or 0) >= 2
			then
				cancelled(pending, pending.cancelMessage)
			end
		end
		local request = session.taxiRequestId and requests[session.taxiRequestId]
		local availableDriver = false
		if request and request.state == "Requested" then
			for userId, shifted in sessions do
				if
					shifted.taxiShift
					and not shifted.taxiTrip
					and players[userId]
					and players[userId] ~= player
				then
					availableDriver = true
					break
				end
			end
		end
		if request and request.fallback and not session.taxiFallback then
			detach(
				request,
				if context.fallback.timed then nil else L10n.source("Text.8594216526fb")
			)
		elseif
			request
			and request.state == "Requested"
			and not request.driver
			and (not availableDriver or not Service.playerWindow(request.created, now))
			and context.fallback
		then
			request.state, request.fallback = "Fallback", true
			if not context.fallback.start(player, session, request, plan()) then
				detach(request, L10n.source("Text.177cde3d49e7"))
			end
		end
		if
			request
			and not request.driver
			and not request.fallback
			and now - request.created > 180
		then
			detach(request, L10n.source("Text.fc8213ca2ab2"))
		end
		local trip = session.taxiTrip
		if not trip then
			return
		end
		if trip.cancelRequested then
			return
		end
		if trip.finalizedSeconds then
			if not trip.paying and now - (trip.lastAttempt or 0) >= 2 then
				finishPayment(trip)
			end
			return
		end
		local record = recordFor(trip)
		local _, human = actor(player)
		if
			not record
			or not human
			or player.Character ~= trip.driverCharacter
			or now - trip.created > 1200
		then
			cancelled(trip, L10n.source("Text.0f0e1c46d4b6"))
			return
		end
		if trip.state == "Escrow" then
			if now - (trip.lastAttempt or 0) >= 2 then
				startEscrow(trip)
			end
			return
		end
		if trip.stopRequested and speed(record.car.chassis) < 1.2 then
			cancelled(trip, L10n.source("Text.809dc5e019f7"))
			return
		end
		local rider = passenger(trip)
		if not rider then
			cancelled(trip, L10n.source("Text.b24322a2226f"))
			return
		end
		if trip.state == "Boarding" then
			if record.car.passengerSeat.Occupant == rider then
				if record.setDoorsOpen then
					record.setDoorsOpen(false)
				end
				trip.state, trip.index, trip.lastTick, trip.lastPosition =
					"Driving", 1, now, record.car.chassis.Position
			elseif now - trip.lastTick > 3 then
				trip.state = "Pickup"
			end
			return
		end
		if trip.state ~= "Driving" and trip.state ~= "Pickup" then
			return
		end
		if trip.state == "Driving" and record.car.passengerSeat.Occupant ~= rider then
			cancelled(trip, L10n.source("Text.b55f00d16682"))
			return
		end
		local elapsed, previous = now - trip.lastTick, trip.lastPosition
		local position = record.car.chassis.Position
		trip.lastTick, trip.lastPosition = now, position
		if elapsed <= 0 or elapsed > 0.75 then
			return
		end
		local moved = (position - previous).Magnitude
		if not point(position) or moved / elapsed > 110 or speed(record.car.chassis) > 110 then
			cancelled(trip, L10n.source("Text.87b1e923f2e6"))
			return
		end
		local pickupPhase = trip.state == "Pickup"
		local path = if pickupPhase then trip.approachPath else trip.path
		local index = if pickupPhase then trip.approachIndex else trip.index
		local target = path[index]
		if not target then
			return
		end
		local segmentStart = if index > 1
			then path[index - 1]
			elseif pickupPhase then trip.approachStart
			else trip.pickup
		local progress = (previous - target).Magnitude - (position - target).Magnitude
		if
			record.car.seat.Occupant == human
			and moved / elapsed >= 1
			and progress >= moved * 0.35
			and lineDistance(position, segmentStart, target) <= 35
		then
			trip.activeSeconds = math.min(900, trip.activeSeconds + elapsed)
		end
		-- Crossing a point also requires sane sampled travel. Sitting at a future
		-- endpoint, a reset or client-supplied destination cannot skip the route.
		if record.car.seat.Occupant == human and (position - target).Magnitude <= 18 then
			if pickupPhase then
				trip.approachIndex += 1
			else
				trip.index += 1
			end
		end
	end
	function api.snapshot(session: any, data: any): any
		local configuration = plan()
		local destinations, queue = {}, {}
		if configuration then
			for _, row in configuration.Destinations do
				table.insert(destinations, row)
			end
		end
		if session.taxiShift then
			for id, request in requests do
				if
					request.state == "Requested"
					and Service.playerWindow(request.created, clock())
					and #queue < 20
				then
					table.insert(queue, {
						Id = id,
						Pickup = request.pickup,
						Destination = request.destination.Title,
						Fare = request.fare,
						AcceptSeconds = math.max(
							0,
							math.ceil(
								Economy.TimedRide.PlayerOfferSeconds - (clock() - request.created)
							)
						),
					})
				end
			end
			table.sort(queue, function(a, b)
				return a.Id < b.Id
			end)
		end
		local trip = session.taxiTrip or (session.taxiRequestId and requests[session.taxiRequestId])
		return {
			Taxi = {
				Available = configuration ~= nil,
				MinimumFare = Economy.LiveFares.Taxi.Base,
				MaximumFare = Economy.LiveFares.Taxi.Maximum,
				Unlocked = eligible(data),
				Level = 3,
				Shift = session.taxiShift == true,
				Destinations = destinations,
				Requests = queue,
				Trip = if trip
					then {
						Id = trip.id,
						Kind = trip.kind,
						State = trip.state,
						Pickup = trip.pickup,
						Destination = trip.destination.Title,
						Fare = trip.fare,
						Target = if trip.state == "Pickup" or trip.state == "Boarding"
							then trip.pickup
							else trip.path[trip.index or 1] or trip.destination.Position,
						Index = trip.index or 0,
						Count = #trip.path,
						PayText = Career.payText(
							if data then data.Career.XP else 0,
							"Taxi",
							data and data.Career.Operations
						),
					}
					else nil,
			},
		}
	end
	function api.canDrive(player: Player, session: any): boolean
		if
			not session
			or not session.taxiShift
			or conflict(session)
			or not eligible(profiles:get(player.UserId))
		then
			return false
		end
		local trip = session.taxiTrip
		return trip == nil
			or (not trip.cancelRequested and (trip.state == "Pickup" or trip.state == "Driving"))
	end
	function api.cleanup(player: Player, session: any)
		local trip = session.taxiTrip or (session.taxiRequestId and requests[session.taxiRequestId])
		if trip then
			cancelled(trip, L10n.source("Text.72037f109814"))
		end
		if session.taxiShift then
			vehicles.remove(player, "Taxi")
		end
		session.taxiShift, session.taxiTrip, session.taxiRequestId = nil, nil, nil
		if session.transportJob == "taxi" then
			session.transportJob = nil
		end
		players[player.UserId], sessions[player.UserId] = nil, nil
	end
	return api
end

return Service
