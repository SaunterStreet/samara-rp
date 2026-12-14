--!strict
local Service = {}
function Service.start(registry: any, parent: Instance): () -> ()
	local Pathfinding = game:GetService("PathfindingService")
	local templates = game.ServerStorage.CreatorStoreTemplates.CitizenAvatars
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "ClusterPedestrians", parent
	local alive = true
	local models: { Model } = {}
	local tracks: { AnimationTrack } = {}
	local connections: { RBXScriptConnection } = {}
	for i = 1, math.min(4, registry.NPCCount) do
		local model = templates[string.format("Citizen%02d", i)]:Clone() :: Model
		model.Name, model.ModelStreamingMode = "Resident" .. i, Enum.ModelStreamingMode.Atomic
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanTouch, p.CanQuery = false, false, false
				p.CanCollide = p:GetAttribute("NpcCanCollide") == true
			end
		end
		humanoid.DisplayDistanceType, humanoid.WalkSpeed, humanoid.AutoJumpEnabled =
			Enum.HumanoidDisplayDistanceType.None, 5, false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
		model:PivotTo(CFrame.new(registry.NPCWaypoints[i] + Vector3.new(0, 3, 0)))
		model.Parent = folder
		root:SetNetworkOwner(nil)
		table.insert(models, model)
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = humanoid
		end
		local walk = Instance.new("Animation")
		walk.AnimationId = "rbxassetid://507777826"
		local idle = Instance.new("Animation")
		idle.AnimationId = "rbxassetid://507766388"
		local walking, resting = animator:LoadAnimation(walk), animator:LoadAnimation(idle)
		walk:Destroy()
		idle:Destroy()
		walking.Looped, resting.Looped = true, true
		resting:Play(0.2)
		table.insert(tracks, walking)
		table.insert(tracks, resting)
		table.insert(
			connections,
			humanoid.Running:Connect(function(speed)
				if speed > 0.2 then
					if not walking.IsPlaying then
						walking:Play(0.2)
					end
					walking:AdjustSpeed(speed / 6)
				else
					walking:Stop(0.2)
				end
			end)
		)
		task.spawn(function()
			local index = i % #registry.NPCWaypoints + 1
			while alive and model.Parent do
				local path = Pathfinding:CreatePath({
					AgentRadius = 2,
					AgentHeight = 5,
					AgentCanJump = false,
					WaypointSpacing = 6,
				})
				local ok = pcall(function()
					path:ComputeAsync(root.Position, registry.NPCWaypoints[index])
				end)
				local completed = ok and path.Status == Enum.PathStatus.Success
				if completed then
					for _, waypoint in path:GetWaypoints() do
						if not alive or not model.Parent then
							break
						end
						local finished, reached = false, false
						local move = humanoid.MoveToFinished:Connect(function(arrived: boolean)
							finished, reached = true, arrived
						end)
						humanoid:MoveTo(waypoint.Position)
						local deadline = os.clock() + 8
						while alive and model.Parent and not finished and os.clock() < deadline do
							task.wait(0.1)
						end
						move:Disconnect()
						if not reached then
							completed = false
							break
						end
					end
				end
				path:Destroy()
				if completed then
					index = index % #registry.NPCWaypoints + 1
					model:SetAttribute(
						"CompletedPaths",
						(model:GetAttribute("CompletedPaths") or 0) + 1
					)
				end
				task.wait(2 + i * 0.4)
			end
		end)
	end
	-- Two seated/standing operators reuse the audited R15 citizens; no extra walkers.
	for _, row in
		{
			{
				id = "Bank",
				citizen = "Citizen05",
				at = Vector3.new(13, 3, 14),
				look = Vector3.new(6, 3, 14),
			},
			{
				id = "Passport",
				citizen = "Citizen06",
				at = Vector3.new(-10, 3.2, 2),
				look = Vector3.new(-10, 3.2, -6),
			},
		}
	do
		local clerk = templates[row.citizen]:Clone() :: Model
		clerk.Name = row.id .. "Operator"
		local site = registry.Sites[row.id]
		clerk:PivotTo(
			CFrame.lookAt(
				site.Desk + site.Frame:VectorToWorldSpace(row.at),
				site.Desk + site.Frame:VectorToWorldSpace(row.look)
			)
		)
		for _, p in clerk:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = false, false, false, false
			end
		end
		local human = clerk:FindFirstChildOfClass("Humanoid") :: Humanoid
		human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		local clerkRoot = clerk:FindFirstChild("HumanoidRootPart") :: BasePart
		clerkRoot.Anchored = true
		clerk.Parent = folder
		table.insert(models, clerk)
		local animator = human:FindFirstChildOfClass("Animator") or Instance.new("Animator")
		animator.Parent = human
		local idle = Instance.new("Animation")
		idle.AnimationId = "rbxassetid://507766388"
		local resting = animator:LoadAnimation(idle)
		resting.Looped = true
		resting:Play(0.2)
		table.insert(tracks, resting)
		idle:Destroy()
	end
	return function()
		alive = false
		for _, c in connections do
			c:Disconnect()
		end
		for _, track in tracks do
			track:Stop()
			track:Destroy()
		end
		for _, model in models do
			model:Destroy()
		end
		folder:Destroy()
	end
end
return Service
