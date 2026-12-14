--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- One-profile city fare, not a player transfer. Client IDs select only an
-- existing NPC vehicle; receipts/decisions/evidence are server-owned.
local HttpService = game:GetService("HttpService")
local Civic = require(script.Parent.CivicProgression)
local Social = require(script.Parent.TransportSocialRules)
local NightTram = require(script.Parent.Parent.world.NightTram)
local NightRules = require(script.Parent.NightTramRules)
local Service = {}
local fares = require(script.Parent.EconomyConfig).LiveFares
local MAX_BALANCE = 1000000000
function Service.fare(kind: string): number
	return if kind == "Minibus" then fares.Minibus else fares.Transit
end

-- Private mutation used inside one ProfileStore.apply: fare closure and the
-- durable driver bonus must commit together, including after a lost response.
function Service.closeFare(
	data: any,
	id: string,
	kind: string,
	mode: string,
	evidence: boolean,
	driverId: number?,
	riderId: number?,
	nightEarned: number?
): (boolean, string)
	local receipt = data.TransitReceipts and data.TransitReceipts[id]
	if not receipt then
		return true, "ReceiptAlreadyClosed"
	end
	if receipt.Amount ~= Service.fare(kind) or receipt.Kind ~= kind then
		return false, "TransitReceiptMismatch"
	end
	if mode == "Refund" then
		if data.Balance + receipt.Amount > MAX_BALANCE then
			return false, "RefundBalanceLimit"
		end
		data.Balance += receipt.Amount
	elseif mode == "Complete" then
		if receipt.State ~= "Boarded" or not evidence then
			return false, "MissingRideEvidence"
		end
		if driverId then
			local staged, why = Social.finish(
				data,
				id,
				driverId,
				require(script.Parent.EconomyConfig).LivePassengerBonus
			)
			if staged and riderId then
				local daily = require(script.Parent.DailyQuestRules)
				daily.event(data, "PlayerRide", daily.day(os.time()), riderId, driverId)
			end
			if not staged then
				return false, why
			end
		end
		Civic.event(data, "TransitRide")
		if kind == "Tram" then
			Civic.event(data, "TramRide")
		elseif kind == "Trolley" then
			Civic.event(data, "TrolleyRide")
		end
	elseif mode ~= "Consume" then
		return false, "InvalidClosingDecision"
	end
	return NightRules.closeReceipt(data, id, mode, nightEarned)
end

function Service.platformHeightMatches(access: any, height: number): boolean
	local expected = if access.SurfaceHeight == nil then 0.22 else access.SurfaceHeight
	return type(expected) == "number"
		and expected == expected
		and math.abs(expected) < 1e8
		and math.abs(height - expected) <= 0.001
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

local function speed(record: any): number
	local value = record.car.chassis.AssemblyLinearVelocity.Magnitude
	return if value == value then value else math.huge
end

local function count(value: any): number
	local result = 0
	for _ in value or {} do
		result += 1
	end
	return result
end

local function conflict(session: any): boolean
	return session.job == true
		or session.factoryJob == true
		or session.occupation ~= nil
		or session.transportJob ~= nil
		or session.transportWork ~= nil
		or session.taxiShift == true
		or session.taxiRequestId ~= nil
		or session.taxiTrip ~= nil
		or session.transitRide ~= nil
end

-- Track all rigs, including NPCs whose parts have CanQuery disabled. A large
-- city's scenery never participates in the per-exit occupancy check.
function Service.trackPeople(scene: Instance): ((Vector3, Model, Model) -> boolean, () -> ())
	local people: { [Humanoid]: boolean } = {}
	local function added(object: Instance)
		if object:IsA("Humanoid") and object:IsDescendantOf(scene) then
			people[object] = true
		end
	end
	local newlyAdded = scene.DescendantAdded:Connect(added)
	local removing = scene.DescendantRemoving:Connect(function(object)
		if object:IsA("Humanoid") then
			people[object] = nil
		end
	end)
	for _, object in scene:QueryDescendants("Humanoid") do
		added(object)
	end
	local function clear(point: Vector3, character: Model, vehicle: Model): boolean
		-- Player.Character can already be assigned before a deferred
		-- DescendantAdded callback has run for a newly spawned avatar.
		for _, player in game:GetService("Players"):GetPlayers() do
			local rig = player.Character
			local human = rig and rig:FindFirstChildOfClass("Humanoid")
			if human and not people[human] then
				added(human)
			end
		end
		local humanCount = 0
		for object in people do
			if not object:IsDescendantOf(scene) then
				people[object] = nil
				continue
			end
			if object.Parent ~= character and not object:IsDescendantOf(vehicle) then
				humanCount += 1
				if humanCount > 128 then
					return false
				end
				local model = object.Parent
				if not model or not model:IsA("Model") then
					return false
				end
				local ok, frame, size = pcall(function()
					return model:GetBoundingBox()
				end)
				if
					not ok
					or size.Magnitude ~= size.Magnitude
					or size.Magnitude <= 0
					or size.Magnitude > 100
					or frame.Position.Magnitude ~= frame.Position.Magnitude
				then
					return false
				end
				for _, component in { frame:GetComponents() } do
					if component ~= component or math.abs(component) >= 1e8 then
						return false
					end
				end
				-- Conservative world AABB of the rig's oriented model bounds.
				local half = frame.RightVector:Abs() * size.X / 2
					+ frame.UpVector:Abs() * size.Y / 2
					+ frame.LookVector:Abs() * size.Z / 2
				local delta = frame.Position - point
				if
					math.abs(delta.X) <= half.X + 1.4
					and math.abs(delta.Y) <= half.Y + 2.25
					and math.abs(delta.Z) <= half.Z + 1.4
				then
					return false
				end
			end
		end
		return true
	end
	return clear,
		function()
			newlyAdded:Disconnect()
			removing:Disconnect()
			table.clear(people)
		end
end

local worldPeople: ((Vector3, Model, Model) -> boolean)? = nil
function Service.peopleClear(point: Vector3, character: Model, vehicle: Model): boolean
	local clear = worldPeople
	if not clear then
		clear = Service.trackPeople(workspace)
		worldPeople = clear
	end
	return clear(point, character, vehicle)
end

-- Server observations only. Losing this continuity is terminal for automatic
-- relocation; reaching a validated platform independently needs no PivotTo.
function Service.exitContinuity(
	lost: boolean?,
	ownOccupied: boolean,
	onFoot: boolean,
	inCabin: boolean,
	distance: number,
	releasingOwnSeat: boolean?
): boolean
	if lost or distance ~= distance or math.abs(distance) >= 1e8 then
		return false
	end
	return ownOccupied or ((onFoot or releasingOwnSeat == true) and inCabin and distance <= 12)
end

function Service.releaseWindow(started: number?, now: number): boolean
	return started ~= nil
		and started == started
		and now == now
		and now >= started
		and now - started <= 1
end

function Service.pendingExitAction(
	lost: boolean,
	ownOccupied: boolean,
	seatPart: any,
	ownSeat: any
): string
	if not lost then
		return "Normal"
	end
	if seatPart ~= nil and seatPart ~= ownSeat then
		return "WaitForeignSeat"
	end
	if ownOccupied or seatPart == ownSeat then
		return "DetachOwnSeat"
	end
	return "AlreadyOnFoot"
end

function Service.new(context: any): any
	assert(
		context.profiles
			and context.fleet
			and type(context.sessionFor) == "function"
			and type(context.near) == "function",
		"Transit passengers require server dependencies"
	)
	local profiles, fleet = context.profiles, context.fleet
	local clock, notify = context.clock or os.clock, context.notify or function() end
	local api, rides, reserved = {}, {}, {}
	local function find(id: any): any
		if type(id) ~= "string" or #id > 40 then
			return nil
		end
		for _, record in fleet.vehicles() do
			if
				record.Id == id
				and (record.NPC == true or record.PlayerDriver ~= nil)
				and (
					record.kind == "Bus"
					or record.kind == "Minibus"
					or record.kind == "Tram"
					or record.kind == "Trolley"
				)
			then
				return record
			end
		end
		return nil
	end
	local function live(record: any): boolean
		return record
			and fleet.get(record.FleetKey or record.kind) == record
			and record.car.model.Parent ~= nil
			and record.car.chassis.Parent ~= nil
			and record.status ~= "Aborted"
	end
	local function free(ride: any)
		local seats = reserved[ride.record]
		if seats and seats[ride.seatIndex] == ride then
			seats[ride.seatIndex] = nil
			if next(seats) == nil then
				reserved[ride.record] = nil
			end
		end
	end
	local function clear(ride: any)
		if type(fleet.releaseExit) == "function" then
			fleet.releaseExit(ride.record, ride.closeId)
		end
		free(ride)
		if rides[ride.player.UserId] == ride then
			rides[ride.player.UserId] = nil
		end
		if ride.session.transitRide == ride then
			ride.session.transitRide = nil
		end
	end
	local function platform(record: any, stopId: string?, sequence: number?): any?
		return if type(fleet.platformContext) == "function"
			then fleet.platformContext(record, stopId, sequence)
			else nil
	end
	local function seatAccess(record: any, human: Humanoid, seat: any, index: number): boolean
		if type(fleet.canBoardPassenger) == "function" then
			return fleet.canBoardPassenger(record, human, index) == true
		end
		local character = human.Parent
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return root ~= nil and (root.Position - seat.Position).Magnitude <= 12
	end
	local function landingClear(ride: any, character: Model, point: Vector3, access: any?): boolean
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		ray.FilterDescendantsInstances = { ride.record.car.model, character }
		local hit = workspace:Raycast(point + Vector3.yAxis * 2, -Vector3.yAxis * 10, ray)
		if
			not hit
			or hit.Normal.Y < 0.65
			or not hit.Instance.CanCollide
			or not hit.Instance.Anchored
		then
			return false
		end
		if access then
			local currentAccess = platform(ride.record, access.StopId, access.Sequence)
			local p = access.Frame:PointToObjectSpace(point)
			if
				not currentAccess
				or currentAccess.Platform ~= access.Platform
				or not (if currentAccess.Supports
					then currentAccess.Supports[hit.Instance]
					else hit.Instance == access.Platform)
				or hit.Normal.Y < 0.98
				or not Service.platformHeightMatches(currentAccess, hit.Position.Y)
				or math.abs(p.X) > access.Size.X / 2 - 1.4
				or math.abs(p.Z) > access.Size.Z / 2 - 1.4
			then
				return false
			end
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if
			model
			and (model:FindFirstChildOfClass("Humanoid") or model:GetAttribute("VehicleKernel"))
		then
			return false
		end
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances, overlap.MaxParts =
			if access then { character } else ray.FilterDescendantsInstances, 128
		if access then
			overlap.RespectCanCollide = true
		end
		local parts =
			workspace:GetPartBoundsInBox(CFrame.new(point), Vector3.new(2.8, 4.5, 2.8), overlap)
		if #parts >= 128 then
			return false
		end
		for _, part in parts do
			if part.CanCollide then
				return false
			end
		end
		return Service.peopleClear(point, character, ride.record.car.model)
	end
	local function exitConnected(ride: any): boolean
		local root, human = actor(ride.player)
		local character, seat, chassis = ride.character, ride.seat, ride.record.car.chassis
		local valid = root
			and human == ride.human
			and ride.player.Character == character
			and root.Position.Magnitude == root.Position.Magnitude
			and root.Position.Magnitude < 1e8
		local connected = false
		if valid then
			local envelope = ride.record.config and ride.record.config.Envelope
			local p = chassis.CFrame:PointToObjectSpace(root.Position)
			local inCabin = envelope
				and math.abs(p.X) <= envelope.X / 2
				and math.abs(p.Z) <= envelope.Z / 2
				and p.Y >= 0
				and p.Y <= envelope.Y
			local ownOccupied = seat.Occupant == human
				and (not human.SeatPart or human.SeatPart == seat)
			-- Seat.Occupant can clear before Humanoid.SeatPart. Keep the exact
			-- old seat lease during this bounded, server-started detach only.
			local releasingOwnSeat = Service.releaseWindow(ride.releaseStarted, clock())
				and seat.Occupant == nil
				and human.SeatPart == seat
			connected = Service.exitContinuity(
				ride.exitContinuityLost,
				ownOccupied,
				human.SeatPart == nil,
				inCabin == true,
				(root.Position - seat.Position).Magnitude,
				releasingOwnSeat
			)
		end
		if not connected then
			ride.exitContinuityLost = true
			ride.lastReason = L10n.source("Text.a7e40e739640")
		end
		return connected
	end
	local function standingOnPlatform(ride: any, access: any): Vector3?
		local root, human = actor(ride.player)
		if
			not root
			or human ~= ride.human
			or ride.player.Character ~= ride.character
			or human.SeatPart
			or ride.seat.Occupant == human
			or root.Position.Magnitude ~= root.Position.Magnitude
			or root.Position.Magnitude >= 1e8
		then
			return nil
		end
		local p = access.Frame:PointToObjectSpace(root.Position)
		if p.Y < 2.2 or p.Y > 4.2 then
			return nil
		end
		return if landingClear(ride, ride.character, root.Position, access)
			then root.Position
			else nil
	end
	local function platformLanding(ride: any): (Vector3?, any?, boolean?)
		local access = platform(ride.record)
		local character = ride.character
		if not access or not character or ride.player.Character ~= character then
			return nil, nil
		end
		if not exitConnected(ride) then
			local alreadyHere = standingOnPlatform(ride, access)
			return alreadyHere, access, alreadyHere ~= nil
		end
		for _, offset in { 0, 4, -4, 8, -8, 12, -12 } do
			local point = access.Frame:PointToWorldSpace(Vector3.new(offset, 3.28, 0))
			if landingClear(ride, character, point, access) then
				return point, access
			end
		end
		return nil, access
	end
	local function unseat(ride: any, force: boolean?): boolean
		if ride.exitPending then
			return false
		end
		if ride.exitComplete then
			return true
		end
		if ride.seat.Occupant ~= ride.human and not ride.exitNeedsLanding then
			return true
		end
		if not force and speed(ride.record) > 1.2 then
			return false
		end
		local character = ride.human.Parent
		local chassis = ride.record.car.chassis
		local destination: Vector3? = nil
		local access: any = nil
		local alreadyHere: boolean? = nil
		local needsLanding = character
			and character:IsA("Model")
			and chassis:IsDescendantOf(workspace)
		if ride.scheduledExit and (force or ride.record.status == "Aborted") then
			local connected = exitConnected(ride)
			local action = Service.pendingExitAction(
				not connected,
				ride.seat.Occupant == ride.human,
				ride.human.SeatPart,
				ride.seat
			)
			if action == "WaitForeignSeat" then
				ride.lastReason = L10n.source("Text.a4c80bac081d")
				return false
			elseif action == "AlreadyOnFoot" then
				ride.exitNeedsLanding, ride.exitComplete, ride.exitMethod =
					false, true, "EmergencyAlreadyOnFoot"
				return true
			elseif action == "DetachOwnSeat" then
				ride.human.Sit = false
				local weld = ride.seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
				ride.exitNeedsLanding, ride.exitMethod = true, "EmergencyDetachOnly"
				return false
			end
		end
		local scheduled = not force
			and ride.record.status ~= "Aborted"
			and (
				ride.scheduledExit
				or (
					needsLanding
					and (ride.record.NPC or ride.record.PlayerDriver)
					and ride.record.status == "Dwell"
				)
			)
		if scheduled then
			ride.scheduledExit = true
			destination, access, alreadyHere = platformLanding(ride)
			if alreadyHere then
				ride.exitNeedsLanding, ride.exitComplete, ride.exitMethod =
					false, true, "AlreadyOnPlatform"
				return true
			end
			if
				not destination
				or not access
				or type(fleet.holdExit) ~= "function"
				or not fleet.holdExit(ride.record, access, ride.closeId)
			then
				ride.lastReason = if ride.exitContinuityLost
					then L10n.source("Text.a3144ffb702a")
					else L10n.source("Text.4024528b39dd")
				return false
			end
		elseif needsLanding then
			local frame = chassis.CFrame
			local seatPoint = frame:PointToObjectSpace(ride.seat.Position)
			local envelope = ride.record.config and ride.record.config.Envelope
			local halfWidth = if envelope then envelope.X / 2 else 5
			local ray = RaycastParams.new()
			ray.FilterType = Enum.RaycastFilterType.Exclude
			ray.FilterDescendantsInstances = { ride.record.car.model, character }
			for _, side in { 1, -1 } do
				for _, offset in { 0, 4, -4 } do
					local point = frame:PointToWorldSpace(
						Vector3.new(side * (halfWidth + 3), 0, seatPoint.Z + offset)
					)
					local hit =
						workspace:Raycast(point + Vector3.yAxis * 6, -Vector3.yAxis * 20, ray)
					if hit then
						local standing = hit.Position + Vector3.yAxis * 3.2
						if landingClear(ride, character, standing) then
							destination = standing
							break
						end
					end
				end
				if destination then
					break
				end
			end
			-- Keep the seated avatar and the closing ride until a supported exit
			-- exists. Financial settlement is independent and remains idempotent.
			if not destination and not force then
				return false
			end
		end
		ride.releaseStarted = clock()
		ride.human.Sit = false
		local weld = ride.seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		if destination and character and character:IsA("Model") then
			local point = destination
			ride.exitPending, ride.exitNeedsLanding = true, true
			task.defer(function()
				local ok = pcall(function()
					for _ = 1, 6 do
						if
							(access and ride.detached)
							or not character.Parent
							or ride.human.Health <= 0
							or ride.human.Parent ~= character
							or ride.player.Character ~= character
						then
							if access then
								ride.exitContinuityLost, ride.exitNeedsLanding = true, true
							else
								ride.exitNeedsLanding, ride.exitComplete = false, true
							end
							return
						end
						if not ride.human.SeatPart and ride.seat.Occupant ~= ride.human then
							local connected = not ride.scheduledExit or exitConnected(ride)
							if not connected then
								if not access then
									ride.exitNeedsLanding, ride.exitComplete, ride.exitMethod =
										false, true, "EmergencyAlreadyOnFoot"
								elseif standingOnPlatform(ride, access) then
									ride.exitNeedsLanding, ride.exitComplete, ride.exitMethod =
										false, true, "AlreadyOnPlatform"
								end
							elseif landingClear(ride, character, point, access) then
								character:PivotTo(CFrame.new(point))
								ride.exitNeedsLanding, ride.exitComplete, ride.exitMethod =
									false,
									true,
									if access
										then "ValidatedPlatformExit"
										else "EmergencySupportedExit"
							elseif access then
								pcall(
									fleet.boardPassenger,
									ride.record.FleetKey or ride.kind,
									ride.human,
									ride.seatIndex
								)
								ride.lastReason = L10n.source("Text.a0afbeb3979f")
							end
							break
						end
						task.wait()
					end
				end)
				if not ok and access then
					ride.lastReason = L10n.source("Text.4d7a1c9ad391")
				end
				if access and type(fleet.releaseExit) == "function" then
					pcall(fleet.releaseExit, ride.record, ride.closeId)
				end
				ride.exitPending = false
			end)
			return false
		end
		return ride.seat.Occupant ~= ride.human
	end
	local function tryClose(ride: any): (boolean, string)
		if not ride.closingMode then
			return false, "MissingClosingDecision"
		end
		-- A frozen profile must not trap its avatar in a departing vehicle.
		-- Safe physical exit is independent from eventual financial reconciliation.
		local physicallyClosed = unseat(ride)
		if
			ride.scheduledExit
			and ride.record.status ~= "Aborted"
			and not physicallyClosed
			and not ride.detached
		then
			ride.lastAttempt = clock()
			return false, ride.lastReason or L10n.source("Text.adbb359d5da5")
		end
		if not ride.financialClosed then
			ride.lastAttempt = clock()
			local ok, accepted, reason = pcall(function()
				return profiles:apply(ride.player.UserId, ride.closeId, function(data)
					return Service.closeFare(
						data,
						ride.id,
						ride.kind,
						ride.closingMode,
						ride.completeEvidence == true,
						if context.social and ride.record.PlayerDriver
							then ride.record.PlayerDriver.UserId
							else nil,
						ride.player.UserId,
						ride.nightEarned
					)
				end)
			end)
			if not ok or not accepted then
				ride.lastReason = if ok then reason else "OutcomeUnknown"
				return false, ride.lastReason
			end
			ride.financialClosed = true
			if reason == "NightTramBonus" then
				NightTram.settled(ride, reason)
			end
		end
		if unseat(ride) or ride.detached then
			clear(ride)
			if not ride.detached then
				notify(ride.player, ride.message)
			end
			return true, ride.message
		end
		return false, L10n.source("Text.1eaf69229baa")
	end
	local function closing(ride: any, mode: string, message: string): (boolean, string)
		-- This decision and operation ID never change after an unknown write.
		if not ride.closingMode then
			ride.closingMode, ride.phase, ride.message = mode, "Closing", message
		end
		return tryClose(ride)
	end
	local function complete(ride: any): boolean
		local record = ride.record
		return live(record)
			and record.status == "Dwell"
			and record.currentStop ~= nil
			and record.currentStop ~= ride.boardStop
			and record.stopSequence > ride.boardSequence
			and ride.departed == true
			and ride.traveled >= 40
			and speed(record) <= 1.2
			and ride.seat.Occupant == ride.human
			and ride.human.Health > 0
	end
	local function selectSeat(record: any, player: Player, preferred: number?): (any?, number?)
		local root, human = actor(player)
		if not root or not human then
			return nil, nil
		end
		local nearest, index, distance = nil, nil, math.huge
		for i, seat in record.passengerSeats do
			if not seat.Occupant and not (reserved[record] and reserved[record][i]) then
				local d = (root.Position - seat.Position).Magnitude
				if seatAccess(record, human, seat, i) and (d < distance or i == preferred) then
					nearest, index, distance = seat, i, d
					if i == preferred then
						break
					end
				end
			end
		end
		return nearest, index
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if string.sub(action, 1, 7) ~= "Transit" then
			return nil
		end
		if not session or context.sessionFor(player) ~= session then
			return "ProfileBusy"
		end
		if action == "TransitExit" then
			local ride = rides[player.UserId]
			if not ride or session.transitRide ~= ride then
				return L10n.source("Text.84ad112bb4f1")
			end
			if ride.closingMode then
				local _, reason = tryClose(ride)
				return reason
			end
			if speed(ride.record) > 1.2 then
				return L10n.source("Text.c22d50dee066")
			end
			if
				ride.record.status == "Dwell" and ride.record.car.chassis:IsDescendantOf(workspace)
			then
				local destination = platformLanding(ride)
				if not destination then
					return L10n.source("Text.4bbac81e2e3e")
				end
				ride.scheduledExit = true
			end
			ride.completeEvidence = complete(ride)
			if ride.completeEvidence and ride.nightLeg then
				NightTram.observe(ride)
			end
			local mode = if ride.completeEvidence
				then "Complete"
				elseif ride.departed then "Consume"
				else "Refund"
			local _, reason = closing(
				ride,
				mode,
				if ride.completeEvidence
					then L10n.source("Text.824e645de37e")
					elseif mode == "Refund" then L10n.source("Text.a3f336904320")
					else L10n.source("Text.5a126fc067e8")
			)
			return reason
		end
		local record = find(payload)
		if not record or not live(record) then
			return L10n.source("Text.b92b0af72371")
		end
		local root, human = actor(player)
		if not root or not human then
			return "CharacterUnavailable"
		end
		local seat, index = selectSeat(record, player, session.transitSeat)
		if action == "TransitInspect" then
			local access = type(fleet.platformAccess) == "function"
				and fleet.platformAccess(record, human)
			if
				not seat
				and not access
				and not context.near(player, record.car.chassis.Position, 22)
			then
				return L10n.source("Text.1b0e57f0f16f")
			end
			session.transitVehicle = record.Id
			notify(player, nil, "Transit")
			return "Opened"
		end
		if action ~= "TransitBoard" then
			return "InvalidRequest"
		end
		if conflict(session) or rides[player.UserId] then
			return L10n.source("Text.6254ad95ffbc")
		end
		if human.SeatPart then
			return L10n.source("Text.0b94cfa0231f")
		end
		if record.status ~= "Dwell" or not record.currentStop or speed(record) > 1.2 then
			return L10n.source("Text.1b2c9ce5c9cb")
		end
		if not seat or not index then
			return L10n.source("Text.e036ed953422")
		end
		local data = profiles:get(player.UserId)
		if not data then
			return "ProfileBusy"
		end
		if record.PlayerDriver and data.TransportSocial and data.TransportSocial.Outbox then
			return L10n.source("Text.be6448074564")
		end
		if data.Balance < Service.fare(record.kind) then
			return L10n.source("Text.4c7ae9b1ee49")
				.. Service.fare(record.kind)
				.. L10n.source("Text.68ebe0c77222")
		end
		if count(data.TransitReceipts) >= 16 then
			return L10n.source("Text.d431f380e78b")
		end
		local id = HttpService:GenerateGUID(false)
		local ride: any = {
			id = id,
			closeId = "transit-close:" .. id,
			player = player,
			session = session,
			record = record,
			kind = record.kind,
			seat = seat,
			seatIndex = index,
			human = human,
			character = player.Character,
			boardStop = record.currentStop,
			boardSequence = record.stopSequence,
			phase = "Charging",
			traveled = 0,
			departed = false,
			lastAttempt = -100,
		}
		reserved[record] = reserved[record] or {}
		reserved[record][index], rides[player.UserId], session.transitRide = ride, ride, ride
		local ok, accepted, reason = pcall(function()
			return profiles:apply(player.UserId, "transit-charge:" .. id, function(candidate)
				candidate.TransitReceipts = candidate.TransitReceipts or {}
				if candidate.TransitReceipts[id] then
					return true, "FareAlreadyHeld"
				end
				if candidate.Balance < Service.fare(record.kind) then
					return false, "NotEnoughMoney"
				end
				if count(candidate.TransitReceipts) >= 16 then
					return false, "TransitReceiptLimit"
				end
				candidate.Balance -= Service.fare(record.kind)
				candidate.TransitReceipts[id] =
					{ Amount = Service.fare(record.kind), Kind = record.kind, State = "Pending" }
				return true, "FareHeld"
			end)
		end)
		if ride.detached then
			return L10n.source("Text.69dc145d0436")
		end
		if not ok or not accepted then
			if ok and (reason == "NotEnoughMoney" or reason == "TransitReceiptLimit") then
				clear(ride)
				return reason
			end
			closing(ride, "Refund", L10n.source("Text.d0b17ca5c78e"))
			return L10n.source("Text.82e3549b660b")
		end
		if
			ride.closingMode
			or not live(record)
			or record.status ~= "Dwell"
			or record.currentStop ~= ride.boardStop
			or record.stopSequence ~= ride.boardSequence
			or player.Character ~= ride.character
			or human.Health <= 0
			or human.SeatPart
			or not seatAccess(record, human, seat, index)
		then
			closing(ride, "Refund", L10n.source("Text.3cef27abce49"))
			return L10n.source("Text.d22fb18575a9")
		end
		ride.phase = "Boarding"
		local requested, boarded =
			pcall(fleet.boardPassenger, record.FleetKey or record.kind, human, index)
		local deadline = os.clock() + 1
		while
			requested
			and boarded
			and seat.Occupant ~= human
			and os.clock() < deadline
			and not ride.detached
		do
			task.wait(0.05)
		end
		if ride.detached then
			return L10n.source("Text.554308bed4f7")
		end
		if not requested or not boarded or seat.Occupant ~= human then
			closing(ride, "Refund", L10n.source("Text.df1729b792d8"))
			return L10n.source("Text.1106f51f0884")
		end
		ride.phase, ride.lastPosition, ride.lastTime =
			"MarkingBoarded", record.car.chassis.Position, clock()
		local marked, written = pcall(function()
			return profiles:apply(player.UserId, "transit-boarded:" .. id, function(candidate)
				local receipt = candidate.TransitReceipts and candidate.TransitReceipts[id]
				if
					not receipt
					or receipt.Amount ~= Service.fare(record.kind)
					or receipt.Kind ~= record.kind
				then
					return false, "TransitReceiptMissing"
				end
				receipt.State = "Boarded"
				return true, "PassengerBoarded"
			end)
		end)
		if ride.detached then
			return L10n.source("Text.554308bed4f7")
		end
		if not marked or not written or ride.closingMode or not live(record) then
			closing(ride, "Refund", L10n.source("Text.502450f7e815"))
			return L10n.source("Text.b9106c6dc524")
		end
		ride.phase = "Riding"
		ride.departed = ride.departed
			or record.status ~= "Dwell"
			or record.stopSequence ~= ride.boardSequence
		notify(player, L10n.source("Text.5bbf99164f27"))
		return "PassengerBoarded"
	end
	function api.tick(player: Player, session: any, _dt: number)
		local ride = rides[player.UserId]
		if not ride or session.transitRide ~= ride then
			return
		end
		if ride.closingMode then
			if ride.scheduledExit and not ride.exitComplete then
				exitConnected(ride)
			end
			if ride.financialClosed or clock() - ride.lastAttempt >= 2 then
				tryClose(ride)
			end
			return
		end
		if ride.nightLeg and complete(ride) then
			NightTram.observe(ride)
		end
		if ride.nightEarned then
			NightTram.payPending(ride)
		end
		if ride.phase ~= "Riding" and ride.phase ~= "MarkingBoarded" then
			return
		end
		if not live(ride.record) or not profiles:get(player.UserId) then
			closing(ride, "Refund", L10n.source("Text.cc7c3b1f6b14"))
			return
		end
		if
			ride.character ~= player.Character
			or ride.human.Health <= 0
			or ride.seat.Occupant ~= ride.human
		then
			closing(
				ride,
				if ride.departed then "Consume" else "Refund",
				if ride.departed
					then L10n.source("Text.d033d6082f7a")
					else L10n.source("Text.d94adc5e34d9")
			)
			return
		end
		local now, position = clock(), ride.record.car.chassis.Position
		local elapsed = now - ride.lastTime
		local delta = position - ride.lastPosition
		ride.lastTime, ride.lastPosition = now, position
		if elapsed <= 0 or elapsed > 0.75 then
			return
		end
		if delta.Magnitude > 100 * elapsed + 3 or speed(ride.record) > 100 then
			closing(ride, "Refund", L10n.source("Text.5deb7d5fa1ee"))
			return
		end
		if ride.record.status == "Running" then
			local traveled = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if traveled > 0.05 then
				ride.traveled += traveled
			end
			if
				ride.phase == "Riding"
				and ride.traveled >= 4
				and not ride.weeklyCounted
				and ride.record.Work
				and ride.record.PlayerDriver ~= player
			then
				ride.weeklyCounted = true
				ride.record.Work.weeklyLiveRiders = (ride.record.Work.weeklyLiveRiders or 0) + 1
			end
			if ride.traveled >= 1 then
				ride.departed = true
			end
		end
	end
	function api.snapshot(session: any, _data: any): any
		local rows = {}
		for _, record in fleet.vehicles() do
			local stop = record.stops[record.stopIndex]
			table.insert(rows, {
				Id = record.Id,
				Kind = record.kind,
				LineNumber = record.LineNumber,
				Status = record.status,
				Stop = record.currentStop,
				NextStop = stop and stop.Name,
				Position = record.car.chassis.Position,
				Target = stop and stop.Position,
				Fare = Service.fare(record.kind),
			})
		end
		local ride = session and session.transitRide
		local record = ride and ride.record
		local stop = record and record.stops[record.stopIndex]
		return {
			Transit = {
				Fare = fares.Transit,
				Vehicles = rows,
				Vehicle = session and session.transitVehicle,
				Ride = if ride
					then {
						Kind = ride.kind,
						LineNumber = record.LineNumber,
						Vehicle = record.Id,
						State = ride.phase,
						Stop = record.currentStop,
						NextStop = stop and stop.Name,
						Target = stop and stop.Position,
						Traveled = math.floor(ride.traveled),
						CanExit = speed(record) <= 1.2,
						CanComplete = not ride.closingMode and complete(ride),
						ClosingMode = ride.closingMode,
						Notice = ride.lastReason,
					}
					else nil,
			},
		}
	end
	function api.cleanup(player: Player, session: any)
		local ride = rides[player.UserId]
		if not ride then
			return
		end
		closing(
			ride,
			if ride.departed then "Consume" else "Refund",
			L10n.source("Text.a9466543c750")
		)
		ride.detached = true
		unseat(ride, true)
		clear(ride)
		if session.transitRide == ride then
			session.transitRide = nil
		end
	end
	function api.recover(userId: number): (boolean, string)
		if rides[userId] then
			return false, "ActiveRideRecoveryForbidden"
		end
		local data = profiles:get(userId)
		if not data then
			return false, "ProfileBusy"
		end
		local ids = {}
		for id, receipt in data.TransitReceipts or {} do
			if receipt.State ~= "Arriving" then
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		for _, id in ids do
			local ok, accepted, reason = pcall(function()
				return profiles:apply(userId, "transit-recover:" .. id, function(candidate)
					local receipt = candidate.TransitReceipts and candidate.TransitReceipts[id]
					if not receipt or receipt.State == "Arriving" then
						return true, "ReceiptAlreadyRecovered"
					end
					if candidate.Balance + receipt.Amount > MAX_BALANCE then
						return false, "RefundBalanceLimit"
					end
					candidate.Balance += receipt.Amount
					candidate.TransitReceipts[id] = nil
					return true, "TransitFareRecovered"
				end)
			end)
			if not ok or not accepted then
				return false, if ok then reason else "OutcomeUnknown"
			end
		end
		return true, "TransitFaresRecovered"
	end
	api.hooks = {
		-- Pure query: do not resume an aborted empty vehicle while a linked fare
		-- still awaits closure. No DataStore/network calls from this callback.
		canResume = function(record: any): boolean
			for _, ride in rides do
				if ride.record == record then
					return false
				end
			end
			return true
		end,
		onBoardDenied = function(player: Player, _record: any)
			notify(player, L10n.source("Text.3830e0f25aa0"), nil)
		end,
		onBoardRequest = function(player: Player, record: any, index: number)
			local session = context.sessionFor(player)
			if session then
				session.transitSeat = index
				api.handle(player, session, "TransitInspect", record.Id)
			end
		end,
		onDepart = function(record: any, _stop: any)
			for _, ride in rides do
				if
					ride.record == record
					and ride.seat.Occupant == ride.human
					and not ride.closingMode
				then
					ride.departed = true
					NightTram.depart(ride)
					notify(ride.player)
				end
			end
		end,
		onStop = function(record: any, _stop: any)
			for _, ride in rides do
				if ride.record == record then
					if ride.kind == "Tram" then
						ride.nightStop = record.currentStop
					end
					if ride.nightLeg and complete(ride) then
						NightTram.observe(ride)
						NightTram.payPending(ride)
					end
					notify(ride.player)
				end
			end
		end,
		onAbort = function(record: any, _reason: string)
			for _, ride in rides do
				if ride.record == record then
					closing(ride, "Refund", L10n.source("Text.cc7c3b1f6b14"))
				end
			end
		end,
	}
	return api
end

return Service
