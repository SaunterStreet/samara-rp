--!strict

-- CarCourier-only exit policy. The accepted solver/controller is not modified.
-- The validator is a trusted, read-only, non-yielding server capability; no
-- client receives this handle. Optional clocks/signals support isolated tests.
local Lifecycle = {}
local VERSION = "CarCourierExitRestV1"
local REST_SECONDS, MAX_GAP = 2, 0.1

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function finiteVector(value: any): boolean
	return typeof(value) == "Vector3"
		and finite(value.X)
		and finite(value.Y)
		and finite(value.Z)
		and finite(value.Magnitude)
end

local function finiteFrame(value: any): boolean
	if typeof(value) ~= "CFrame" then
		return false
	end
	for _, number in { value:GetComponents() } do
		if not finite(number) then
			return false
		end
	end
	return true
end

-- An accidentally yielding permission callback must not suspend the exit
-- transaction. The canonical validator only reads records and session state.
local function authorized(callback: any, record: any): boolean
	local thread = coroutine.create(callback)
	local ok, result = coroutine.resume(thread, record)
	local completed = coroutine.status(thread) == "dead"
	if not completed then
		coroutine.close(thread)
	end
	return ok and completed and result == true
end

function Lifecycle.bind(record: any, context: any): any
	assert(
		type(context) == "table" and type(context.validateRecordNow) == "function",
		"A current-record permission validator is required"
	)
	local existing = record.parkingLifecycle
	if existing and existing.Version == VERSION and not existing.isClosed() then
		return existing
	end
	assert(existing == nil, "A different parking lifecycle already owns this record")
	local car, owner, physics = record.car, record.owner, record.physics
	assert(
		car and owner and physics and type(physics.clear) == "function",
		"Actual car record required"
	)
	local model, chassis, seat, wheels = car.model, car.chassis, car.seat, car.wheels
	assert(model:GetAttribute("VehicleKind") == "CarCourier", "CarCourier only")
	assert(type(wheels) == "table" and #wheels == 4, "Four actual raw supports required")
	local supportIdentities = {}
	for index = 1, 4 do
		local wheel = wheels[index]
		table.insert(supportIdentities, {
			Wheel = wheel,
			Force = wheel.force,
			Attachment = wheel.attachment,
			Mount = wheel.mount,
		})
	end
	local clearPhysics = physics.clear
	local clock = context.clock or os.clock
	assert(type(clock) == "function", "A non-yielding clock is required")
	local postSimulation = context.postSimulation or game:GetService("RunService").PostSimulation
	local connections: { any } = {}
	local closed = false
	local lastPostAt: number? = nil
	local previousOccupant = seat.Occupant
	local window: any = nil
	local state: any = {
		Version = VERSION,
		Closed = false,
		Eligible = false,
		RestSeconds = 0,
		ParkCount = 0,
		ExitCount = 0,
		Observations = 0,
		LastReason = "NotObserved",
	}
	local handle: any = { Version = VERSION }

	local function invalidate(reason: string)
		window = nil
		state.Eligible, state.RestSeconds, state.LastReason = false, 0, reason
	end

	function handle.isClosed(): boolean
		return closed
	end
	function handle.inspect(): any
		return table.clone(state)
	end
	function handle.invalidate(reason: string)
		if not closed then
			invalidate(reason)
		end
	end
	function handle.close(reason: string?)
		if closed then
			return
		end
		closed, state.Closed = true, true
		invalidate(reason or "Closed")
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if record.parkingLifecycle == handle then
			record.parkingLifecycle = nil
		end
	end

	local function validNow(driver: any, exiting: boolean): (boolean, string)
		if
			closed
			or record.car ~= car
			or record.owner ~= owner
			or record.physics ~= physics
			or physics.clear ~= clearPhysics
			or car.model ~= model
			or car.chassis ~= chassis
			or car.seat ~= seat
			or car.wheels ~= wheels
		then
			return false, "RecordIdentityChanged"
		end
		if
			not model:IsDescendantOf(workspace)
			or not chassis:IsDescendantOf(model)
			or not seat:IsDescendantOf(model)
			or model:GetAttribute("VehicleKind") ~= "CarCourier"
			or model:GetAttribute("VehicleKernel") ~= "ArcadeRaycastV1"
			or not finite(owner.UserId)
			or model:GetAttribute("OwnerUserId") ~= owner.UserId
			or record.key ~= tostring(owner.UserId) .. ":CarCourier"
		then
			return false, "CarIdentityChanged"
		end
		if not authorized(context.validateRecordNow, record) then
			return false, "RecordOrPermissionInvalid"
		end
		if
			record.recovering ~= false
			or record.reserved ~= nil
			or not finite(record.lastReset)
			or not record.fleet
			or record.fleet.destroyed ~= false
			or record.fleet.car ~= car
			or record.fleet.physics ~= physics
			or record.fleet.kind ~= "CarCourier"
		then
			return false, "RecoveringOrReset"
		end
		local character = owner.Character
		if
			not driver
			or not character
			or not character:IsDescendantOf(workspace)
			or driver.Parent ~= character
			or character:FindFirstChildOfClass("Humanoid") ~= driver
			or not finite(driver.Health)
			or driver.Health <= 0
		then
			return false, "OwnerDriverInvalid"
		end
		if exiting then
			if seat.Occupant ~= nil or (driver.SeatPart ~= nil and driver.SeatPart ~= seat) then
				return false, "ExitOrCarSwitchInvalid"
			end
		elseif seat.Occupant ~= driver or driver.SeatPart ~= seat then
			return false, "OwnerNotDriving"
		end
		if
			not finite(record.throttle)
			or not finite(record.steer)
			or not finite(record.lastInput)
		then
			return false, "NonFiniteIntent"
		end
		if record.throttle ~= 0 or record.steer ~= 0 then
			return false, "NonNeutralIntent"
		end
		if chassis.Anchored then
			return false, "AlreadyAnchored"
		end
		if
			not finiteFrame(chassis.CFrame)
			or not finiteVector(chassis.Position)
			or not finiteVector(chassis.AssemblyLinearVelocity)
			or not finiteVector(chassis.AssemblyAngularVelocity)
		then
			return false, "NonFiniteMotion"
		end
		if chassis.AssemblyLinearVelocity.Magnitude > 0.1 then
			return false, "Moving"
		end
		if chassis.AssemblyAngularVelocity.Magnitude > 0.05 then
			return false, "Rotating"
		end
		if chassis.CFrame.UpVector.Y <= 0.98 then
			return false, "NotUpright"
		end
		local ownershipOk, automatic, networkOwner = pcall(function()
			return chassis:GetNetworkOwnershipAuto(), chassis:GetNetworkOwner()
		end)
		if not ownershipOk or automatic ~= false or networkOwner ~= nil then
			return false, "NotManualServerOwned"
		end
		if #wheels ~= 4 then
			return false, "RawSupportsChanged"
		end
		for index = 1, 4 do
			local wheel = wheels[index]
			local support = supportIdentities[index]
			if
				wheel ~= support.Wheel
				or wheel.force == nil
				or wheel.force ~= support.Force
				or wheel.attachment == nil
				or wheel.attachment ~= support.Attachment
				or wheel.force.Parent ~= chassis
				or wheel.attachment.Parent ~= chassis
				or wheel.force.Attachment0 ~= wheel.attachment
				or not finiteVector(wheel.force.Force)
				or not finiteVector(wheel.attachment.Position)
				or wheel.mount ~= support.Mount
				or not finiteVector(wheel.mount)
				or wheel.grounded ~= true
				or not finite(wheel.length)
				or wheel.length < 0
				or not finite(wheel.spin)
				or not finite(wheel.steering)
				or math.abs(wheel.steering) > 1
			then
				return false, "RawSupportInvalid"
			end
		end
		return true, "RestValid"
	end

	table.insert(
		connections,
		postSimulation:Connect(function(dt: number)
			if closed then
				return
			end
			local now = clock()
			state.Observations += 1
			local previousPost = lastPostAt
			lastPostAt = if finite(now) then now else nil
			state.LastPostAt = lastPostAt
			if
				not finite(now)
				or not finite(dt)
				or dt <= 0
				or dt > MAX_GAP
				or (previousPost ~= nil and (now < previousPost or now - previousPost > MAX_GAP))
			then
				invalidate("ObservationGap")
				return
			end
			local driver = seat.Occupant
			local ok, reason = validNow(driver, false)
			if not ok then
				invalidate(reason)
				return
			end
			if
				not window
				or window.Driver ~= driver
				or window.Character ~= owner.Character
				or window.ResetVersion ~= record.lastReset
			then
				window = {
					Driver = driver,
					Character = owner.Character,
					ResetVersion = record.lastReset,
					Since = now,
					Origin = chassis.Position,
				}
			end
			if (chassis.Position - window.Origin).Magnitude > 0.05 then
				invalidate("RestExcursion")
				return
			end
			window.LastObservedAt = now
			state.RestSeconds = now - window.Since
			state.Eligible = state.RestSeconds >= REST_SECONDS
			state.LastReason = if state.Eligible then "ExitEligible" else "ObservingRest"
		end)
	)
	table.insert(
		connections,
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			if closed then
				return
			end
			local before, current = previousOccupant, seat.Occupant
			previousOccupant = current
			if not before or current ~= nil then
				invalidate("OccupantChanged")
				return
			end
			state.ExitCount += 1
			local now = clock()
			local eligible = window
			local reason = "RestNotObserved"
			if eligible and eligible.Driver == before and eligible.Character == owner.Character then
				if
					not finite(now)
					or now < eligible.LastObservedAt
					or now - eligible.LastObservedAt > MAX_GAP
				then
					reason = "StaleObservation"
				elseif eligible.LastObservedAt - eligible.Since < REST_SECONDS then
					reason = "RestTooShort"
				elseif eligible.ResetVersion ~= record.lastReset then
					reason = "ResetChanged"
				elseif (chassis.Position - eligible.Origin).Magnitude > 0.05 then
					reason = "RestExcursion"
				else
					local ok
					ok, reason = validNow(before, true)
					if ok then
						-- No yield between current-state validation and anchoring.
						-- Existing wake/reset remains the only unpark/ownership path.
						clearPhysics()
						chassis.Anchored = true
						model:SetAttribute("Parked", true)
						state.ParkCount += 1
						state.ParkedAt = now
						reason = "ParkedAfterObservedRest"
					end
				end
			end
			state.LastExitReason = reason
			invalidate(reason)
		end)
	)
	local function ancestryChanged()
		if
			not model:IsDescendantOf(workspace)
			or not chassis:IsDescendantOf(model)
			or not seat:IsDescendantOf(model)
		then
			handle.close("CarRemoved")
		end
	end
	for _, object in { model, chassis, seat } do
		table.insert(connections, object.AncestryChanged:Connect(ancestryChanged))
	end
	table.insert(
		connections,
		model.Destroying:Connect(function()
			handle.close("CarDestroyed")
		end)
	)
	record.parkingLifecycle = handle
	ancestryChanged()
	return handle
end

return Lifecycle
