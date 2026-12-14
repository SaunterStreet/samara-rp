--!strict
-- A late seated frame can undo VehicleService's immediate side exit. Reapply
-- that exit only if the same stationary owner's character is still inside.
-- Observed occupied rest also permits an empty-car parking transition, before
-- the server's zero-speed tyre jitter can defeat the old empty-only timer.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Policy = require(script.Parent.VehicleExitPolicy)
local characterConnections: { [Player]: RBXScriptConnection } = {}
local seatConnections: { [Player]: RBXScriptConnection } = {}
local restConnections: { [Player]: RBXScriptConnection } = {}
local live = true
local function stopRest(player: Player)
	if restConnections[player] then
		restConnections[player]:Disconnect()
		restConnections[player] = nil
	end
end
local function bindCharacter(player: Player, character: Model)
	stopRest(player)
	if seatConnections[player] then
		seatConnections[player]:Disconnect()
	end
	local human = character:WaitForChild("Humanoid", 10)
	if
		not live
		or player.Parent ~= Players
		or not human
		or not human:IsA("Humanoid")
		or player.Character ~= character
	then
		return
	end
	local previous = human.SeatPart
	local transition = 0
	local since: number? = nil
	local origin: Vector3? = nil
	local lastAt, restReset = 0, nil :: any
	local function observeRest(seat: BasePart?)
		stopRest(player)
		since, origin, lastAt = nil, nil, 0
		local model = seat and seat.Parent
		if not seat or seat.Name ~= "DriverSeat" or not model or not model:IsA("Model") then
			return
		end
		local chassis = model:FindFirstChild("Chassis")
		if
			model:GetAttribute("VehicleKind") ~= "Personal"
			or model:GetAttribute("VehicleKernel") ~= "ArcadeRaycastV1"
			or not chassis
			or not chassis:IsA("BasePart")
		then
			return
		end
		restConnections[player] = RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local reset = model:GetAttribute("ResetSerial")
			local valid = player.Character == character
				and human.Health > 0
				and human.SeatPart == seat
				and model:GetAttribute("OwnerUserId") == player.UserId
				and chassis.AssemblyLinearVelocity.Magnitude < 0.8
				and chassis.CFrame.UpVector.Y >= 0.95
				and (model:GetAttribute("GroundedWheels") or 0) >= 2
			if
				not valid
				or now < lastAt
				or now - lastAt > 0.3
				or reset ~= restReset
				or (origin and (chassis.Position - origin).Magnitude > 0.05)
			then
				since, origin = nil, nil
			end
			if valid and not since then
				since, origin = now, chassis.Position
			end
			lastAt, restReset = now, reset
		end)
	end
	if previous then
		observeRest(previous)
	end
	seatConnections[player] = human.Seated:Connect(function(active: boolean, seat: BasePart?)
		transition += 1
		if active then
			previous = seat
			observeRest(seat)
			return
		end
		local parkEligible = since ~= nil and lastAt - since >= 0.75 and os.clock() - lastAt <= 0.3
		stopRest(player)
		local old = previous
		previous = nil
		local model = old and old.Parent
		if not old or old.Name ~= "DriverSeat" or not model or not model:IsA("Model") then
			return
		end
		if model:GetAttribute("VehicleKind") ~= "Personal" then
			return
		end
		local chassis = model:FindFirstChild("Chassis")
		if not chassis or not chassis:IsA("BasePart") then
			return
		end
		local atExit = chassis.Position
		local reset = model:GetAttribute("ResetSerial")
		parkEligible = parkEligible and reset == restReset
		local serial = transition
		local rest = chassis.AssemblyLinearVelocity.Magnitude < 0.8
			and (model:GetAttribute("GroundedWheels") or 0) >= 2
		task.delay(0.3, function()
			local root = character:FindFirstChild("HumanoidRootPart")
			if
				not live
				or not root
				or not root:IsA("BasePart")
				or not model:IsDescendantOf(workspace)
			then
				return
			end
			local assembly = root.AssemblyRootPart
			if assembly and assembly:IsDescendantOf(model) then
				return
			end
			local width = model:GetAttribute("VisualEnvelopeWidth") or 8.86
			local snapshot = {
				Kind = model:GetAttribute("VehicleKind"),
				Kernel = model:GetAttribute("VehicleKernel"),
				OwnerId = model:GetAttribute("OwnerUserId"),
				PlayerId = player.UserId,
				SameCharacter = player.Character == character,
				Alive = human.Health > 0,
				Unseated = human.SeatPart == nil,
				SeatFree = (old:IsA("Seat") and old.Occupant == nil)
					or (old:IsA("VehicleSeat") and old.Occupant == nil),
				SameTransition = serial == transition,
				RestAtExit = rest,
				Reset = model:GetAttribute("ResetSerial"),
				ExitReset = reset,
				Speed = chassis.AssemblyLinearVelocity.Magnitude,
				Moved = (chassis.Position - atExit).Magnitude,
				Upright = chassis.CFrame.UpVector.Y,
				Width = width,
				Length = model:GetAttribute("VisualEnvelopeLength") or 14.58,
				LocalPosition = chassis.CFrame:PointToObjectSpace(root.Position),
				ParkEligible = parkEligible,
				ServerOwned = chassis.Anchored or chassis:GetNetworkOwner() == nil,
				Grounded = model:GetAttribute("GroundedWheels") or 0,
			}
			if Policy.shouldSettle(snapshot) then
				root.AssemblyLinearVelocity, root.AssemblyAngularVelocity =
					Vector3.zero, Vector3.zero
				character:PivotTo(Policy.exitFrame(chassis.CFrame, width))
			end
			snapshot.LocalPosition = chassis.CFrame:PointToObjectSpace(root.Position)
			if Policy.shouldPark(snapshot) then
				for _, force in chassis:GetChildren() do
					if force:IsA("VectorForce") then
						force.Force = Vector3.zero
					end
				end
				chassis.AssemblyLinearVelocity, chassis.AssemblyAngularVelocity =
					Vector3.zero, Vector3.zero
				chassis.Anchored = true
				model:SetAttribute("Parked", true)
			end
		end)
	end)
end
local function bindPlayer(player: Player)
	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		task.defer(bindCharacter, player, character)
	end)
	if player.Character then
		task.defer(bindCharacter, player, player.Character)
	end
end
local added = Players.PlayerAdded:Connect(bindPlayer)
local removed = Players.PlayerRemoving:Connect(function(player)
	stopRest(player)
	for _, connections in { characterConnections, seatConnections } do
		if connections[player] then
			connections[player]:Disconnect()
			connections[player] = nil
		end
	end
end)
for _, player in Players:GetPlayers() do
	bindPlayer(player)
end
script.Destroying:Connect(function()
	live = false
	added:Disconnect()
	removed:Disconnect()
	for _, connections in { characterConnections, seatConnections, restConnections } do
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end)
