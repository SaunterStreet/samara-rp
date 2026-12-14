--!strict

-- Local skeletal presentation on every client. Never changes SeatWeld, chassis,
-- character root, server pose, collision properties or physical ownership.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Pose = { Version = "SeatTargetStreamV2" }
local DROP = 0.9

type Entry = {
	character: Model,
	seat: BasePart,
	joint: any,
	offset: CFrame,
	applied: CFrame?,
	base: CFrame?,
	controls: { IKControl },
	hidden: { [BasePart]: number },
}

function Pose.start()
	local active: { [Humanoid]: Entry } = {}
	local function remove(human: Humanoid)
		local entry = active[human]
		if not entry then
			return
		end
		if entry.joint.Parent and entry.applied and entry.joint.Transform == entry.applied then
			entry.joint.Transform = entry.base or CFrame.identity
		end
		for _, control in entry.controls do
			control:Destroy()
		end
		for part, previous in entry.hidden do
			if part.Parent then
				part.LocalTransparencyModifier = previous
			end
		end
		active[human] = nil
	end
	local function observe(character: Model)
		local human = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if not human then
			return
		end
		character:WaitForChild("HumanoidRootPart", 10)
		local seatConnections: { RBXScriptConnection } = {}
		local seatEpoch, queuedEpoch = 0, nil
		local function clearSeatConnections()
			for _, connection in seatConnections do
				connection:Disconnect()
			end
			table.clear(seatConnections)
		end
		local function seated()
			remove(human)
			if human.Parent ~= character or not character.Parent or human.Health <= 0 then
				return
			end
			local seat = human.SeatPart
			local car = if seat then seat:FindFirstAncestorOfClass("Model") else nil
			if not car or car:GetAttribute("VehicleKernel") ~= "ArcadeRaycastV1" then
				return
			end
			local root = character:FindFirstChild("HumanoidRootPart")
			if not root then
				return
			end
			local joint: any = nil
			for _, candidate in character:GetDescendants() do
				if
					(candidate:IsA("AnimationConstraint") or candidate:IsA("Motor6D"))
					and (candidate :: any).Part0 == root
				then
					joint = candidate
					break
				end
			end
			if not joint or (joint:IsA("AnimationConstraint") and not joint.IsKinematic) then
				return
			end
			local entry: Entry = {
				character = character,
				seat = seat :: BasePart,
				joint = joint,
				offset = CFrame.new(joint.C0:VectorToObjectSpace(Vector3.new(0, -DROP, 0))),
				controls = {},
				hidden = {},
			}
			active[human] = entry
			-- Tall headwear cannot fit a compact cabin. Hide it locally for the ride;
			-- restore the exact prior modifier on exit. Ordinary hair remains visible.
			for _, accessory in character:GetChildren() do
				if accessory:IsA("Accessory") then
					local handle = accessory:FindFirstChild("Handle")
					if
						handle
						and handle:IsA("BasePart")
						and (accessory.AccessoryType == Enum.AccessoryType.Hair or accessory.AccessoryType == Enum.AccessoryType.Hat)
						and handle.Size.Y > 1.2
					then
						entry.hidden[handle] = handle.LocalTransparencyModifier
						handle.LocalTransparencyModifier = 1
					end
				end
			end
			local chassis = car:FindFirstChild("Chassis")
			for _, side in { "Left", "Right" } do
				local arm = character:FindFirstChild(side .. "UpperArm")
				local hand = character:FindFirstChild(side .. "Hand")
				local target = chassis and chassis:FindFirstChild("CabinHand" .. side)
				if
					arm
					and arm:IsA("BasePart")
					and hand
					and hand:IsA("BasePart")
					and target
					and target:IsA("Attachment")
				then
					local control = Instance.new("IKControl")
					control.Name = "Cabin" .. side .. "Hand"
					control.Type = Enum.IKControlType.Position
					control.ChainRoot, control.EndEffector, control.Target = arm, hand, target
					control.SmoothTime, control.Weight, control.Priority = 0.08, 1, 2
					control.Parent = human
					table.insert(entry.controls, control)
				end
			end
		end
		local function queueSeated()
			local epoch, seat = seatEpoch, human.SeatPart
			if not seat or queuedEpoch == epoch then
				return
			end
			queuedEpoch = epoch
			task.defer(function()
				if queuedEpoch == epoch then
					queuedEpoch = nil
				end
				if
					seatEpoch == epoch
					and human.Parent == character
					and character.Parent
					and human.SeatPart == seat
				then
					seated()
				end
			end)
		end
		local function carTargetChanged(object: Instance)
			if
				object.Name == "Chassis"
				or object.Name == "CabinHandLeft"
				or object.Name == "CabinHandRight"
			then
				queueSeated()
			end
		end
		local function seatChanged()
			seatEpoch += 1
			queuedEpoch = nil
			clearSeatConnections()
			local seat = human.SeatPart
			if seat and human.Health > 0 and human.Parent == character and character.Parent then
				-- Install watchers before testing kernel/joint/targets: those can all
				-- arrive after SeatPart. One coalesced deferred refresh per seat epoch.
				table.insert(seatConnections, seat.AncestryChanged:Connect(seatChanged))
				local car = seat:FindFirstAncestorOfClass("Model")
				if car then
					table.insert(seatConnections, car.DescendantAdded:Connect(carTargetChanged))
					table.insert(seatConnections, car.DescendantRemoving:Connect(carTargetChanged))
					table.insert(
						seatConnections,
						car:GetAttributeChangedSignal("VehicleKernel"):Connect(queueSeated)
					)
				end
			end
			seated()
		end
		human:GetPropertyChangedSignal("SeatPart"):Connect(seatChanged)
		character.DescendantAdded:Connect(function(object)
			-- Streamed observers may receive the root joint or headwear after SeatPart.
			if
				human.SeatPart
				and (
					object:IsA("Accessory")
					or (object.Name == "Handle" and object.Parent and object.Parent:IsA("Accessory"))
					or object.Name == "HumanoidRootPart"
					or object.Name == "LeftUpperArm"
					or object.Name == "RightUpperArm"
					or object.Name == "LeftHand"
					or object.Name == "RightHand"
					or object:IsA("AnimationConstraint")
					or object:IsA("Motor6D")
				)
			then
				queueSeated()
			end
		end)
		local function ended()
			seatEpoch += 1
			queuedEpoch = nil
			clearSeatConnections()
			remove(human)
		end
		human.Died:Connect(ended)
		character.Destroying:Connect(ended)
		character.AncestryChanged:Connect(function()
			if character.Parent then
				seatChanged()
			else
				ended()
			end
		end)
		seatChanged()
	end
	local function playerAdded(player: Player)
		player.CharacterAdded:Connect(function(character)
			task.spawn(observe, character)
		end)
		if player.Character then
			task.spawn(observe, player.Character)
		end
	end
	Players.PlayerAdded:Connect(playerAdded)
	for _, player in Players:GetPlayers() do
		playerAdded(player)
	end
	-- Strip our previous layer before Animator evaluation. This also prevents
	-- accumulation when a streamed observer temporarily has no playing track.
	RunService.PreAnimation:Connect(function()
		for _, entry in active do
			if entry.applied and entry.joint.Transform == entry.applied then
				entry.joint.Transform = entry.base or CFrame.identity
			end
			entry.applied = nil
		end
	end)
	RunService.PreSimulation:Connect(function()
		for human, entry in active do
			if
				human.Parent ~= entry.character
				or not entry.character.Parent
				or human.Health <= 0
				or human.SeatPart ~= entry.seat
				or not entry.joint.Parent
			then
				remove(human)
			else
				local base: CFrame = entry.joint.Transform
				local applied = entry.offset * base
				entry.base, entry.applied = base, applied
				entry.joint.Transform = applied
			end
		end
	end)
	-- Camera transparency also writes accessory modifiers. Apply this cabin-only
	-- layer after Camera; otherwise the local driver's tall hair reappears.
	RunService:BindToRenderStep("CarCabinHeadwear", Enum.RenderPriority.Camera.Value + 1, function()
		for _, entry in active do
			for part in entry.hidden do
				if part.Parent then
					part.LocalTransparencyModifier = 1
				end
			end
		end
	end)
end

return Pose
