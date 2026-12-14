--!strict

-- Nine bounded atmospheric residents: walking, bus waiting and shop frontage.
-- No traffic AI, economy,
-- player interaction, pathfinding or unlimited population growth.
local PhysicsService = game:GetService("PhysicsService")
local Meshes = require(script.Parent.MeshLibrary)
local Service = {}
local ROUTES = {
	{
		Vector3.new(-32, 4.5, 340),
		Vector3.new(-32, 4.5, 354),
		Vector3.new(-40, 4.5, 354),
		Vector3.new(-40, 4.5, 340),
	},
	{
		Vector3.new(-18, 4.5, 350),
		Vector3.new(-18, 4.5, 351),
	},
	{
		Vector3.new(306, 4.5, 100),
		Vector3.new(338, 4.5, 100),
		Vector3.new(338, 4.5, 96),
		Vector3.new(306, 4.5, 96),
	},
	{ Vector3.new(-447, 4.5, 158), Vector3.new(-412, 4.5, 158) },
	{ Vector3.new(-29, 4.5, 139), Vector3.new(-29, 4.5, 143) },
	{ Vector3.new(-16, 4.5, 382), Vector3.new(-16, 4.5, 387) },
	{ Vector3.new(87, 4.5, 315), Vector3.new(91, 4.5, 315) },
	{ Vector3.new(-21, 4.5, 347), Vector3.new(-21, 4.5, 348) },
	{ Vector3.new(419, 4.5, 380), Vector3.new(425, 4.5, 380) },
}
local function equip(model: Model, asset: string, limb: string, offset: CFrame)
	local anchor = model:FindFirstChild(limb)
	if not anchor or not anchor:IsA("BasePart") then
		return
	end
	local prop = Meshes.place(asset, model, anchor.CFrame * offset)
	for _, p in prop:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored, p.Massless, p.CanCollide, p.CanTouch, p.CanQuery =
				false, true, false, false, false
			p.CollisionGroup = "RPAtmosphere"
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = anchor, p, p
		end
	end
end
function Service.start(parent: Model, authoredRoutes: { { Vector3 } }?)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "AtmospherePedestrians", parent
	if not PhysicsService:IsCollisionGroupRegistered("RPAtmosphere") then
		PhysicsService:RegisterCollisionGroup("RPAtmosphere")
	end
	for _, group in { "RPCharacter", "RPVehicle", "RPAtmosphere" } do
		PhysicsService:CollisionGroupSetCollidable("RPAtmosphere", group, false)
	end
	task.spawn(function()
		Meshes.prepareAll({ "CitizenCap", "CitizenBag" })
		-- Audited engine-generated R15 rigs, baked in Edit: no runtime avatar web calls.
		local templates =
			game.ServerStorage:WaitForChild("CreatorStoreTemplates"):WaitForChild("CitizenAvatars")
		local walk = Instance.new("Animation")
		-- Standard Roblox R15 locomotion, observed in the engine's Animate defaults.
		walk.AnimationId = "rbxassetid://507777826"
		local idle = Instance.new("Animation")
		-- Also observed in this engine's default R15 Animate idle/Animation1.
		idle.AnimationId = "rbxassetid://507766388"
		for index, route in authoredRoutes or ROUTES do
			if not folder.Parent then
				break
			end
			local template = templates:FindFirstChild(string.format("Citizen%02d", index)) :: Model
			local model = template:Clone()
			model.Name, model.ModelStreamingMode =
				"Resident" .. index, Enum.ModelStreamingMode.Atomic
			model:SetAttribute("AtmosphereOnly", true)
			local human = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			human.DisplayDistanceType, human.WalkSpeed, human.AutoJumpEnabled =
				Enum.HumanoidDisplayDistanceType.None, 5 + index % 3, false
			human:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
			for _, object in model:GetDescendants() do
				if object:IsA("BasePart") then
					object.CollisionGroup, object.CanTouch, object.CanQuery =
						"RPAtmosphere", false, false
					object.Anchored = false
					object.CanCollide = object:GetAttribute("NpcCanCollide") == true
					object.Massless = object:FindFirstAncestorOfClass("Accessory") ~= nil
				end
			end
			model.Parent = folder
			model:PivotTo(CFrame.new(route[1]))
			if index == 3 or index == 8 or index == 9 then
				equip(model, "CitizenBag", "RightHand", CFrame.new(0, -0.45, 0))
			end
			-- Reuse two of the existing nine residents as the welcome host/operator.
			-- Their old decorative blocks have no gameplay authority.
			if not authoredRoutes and (index == 2 or index == 5) then
				local civic = parent:WaitForChild("CivicScenes", 15)
				local previous = civic
					and civic:FindFirstChild(
						if index == 2 then "WelcomeGuide" else "BankOperatorNPC"
					)
				if previous then
					for _, p in previous:GetDescendants() do
						if p:IsA("BasePart") then
							if p.Name == "Greeting" then
								p.Color = Color3.fromRGB(32, 58, 77)
							else
								p.Transparency = 1
							end
						end
					end
				end
				local position = if index == 2
					then Vector3.new(-10, 3.7, 347)
					else Vector3.new(-32, 3.7, 133)
				model:PivotTo(
					CFrame.lookAt(
						position,
						position
							+ (if index == 2 then Vector3.new(0, 0, -1) else Vector3.new(-1, 0, 0))
					)
				)
				root.Anchored = true
			else
				root:SetNetworkOwner(nil)
			end
			local animator = human:FindFirstChildOfClass("Animator")
			if not animator then
				animator = Instance.new("Animator")
				animator.Parent = human
			end
			local track = animator:LoadAnimation(walk)
			track.Looped, track.Priority = true, Enum.AnimationPriority.Movement
			local idleTrack = animator:LoadAnimation(idle)
			idleTrack.Looped, idleTrack.Priority = true, Enum.AnimationPriority.Idle
			idleTrack:Play(0.3)
			human.Running:Connect(function(speed)
				if speed > 0.2 then
					if not track.IsPlaying then
						track:Play(0.2)
					end
					track:AdjustSpeed(speed / 6)
				else
					-- A zero-weight track can stop evaluating. Explicitly restart it
					-- on the next movement instead of walking in the idle pose.
					track:Stop(0.2)
				end
			end)
			if not authoredRoutes and (index == 2 or index == 5) then
				continue
			end
			task.spawn(function()
				local target = 2
				while model.Parent and folder.Parent do
					human:MoveTo(route[target])
					local reached = human.MoveToFinished:Wait()
					if reached then
						model:SetAttribute(
							"CompletedLegs",
							(model:GetAttribute("CompletedLegs") or 0) + 1
						)
						target = target % #route + 1
					else
						model:SetAttribute(
							"BlockedLegs",
							(model:GetAttribute("BlockedLegs") or 0) + 1
						)
						model:SetAttribute("LastBlockedTarget", route[target])
						model:SetAttribute("LastBlockedPosition", root.Position)
						-- Re-evaluate the same bounded segment; never teleport through a wall.
					end
					task.wait(if index >= 7 then 8 + index % 4 else 1 + index % 4)
				end
			end)
		end
		walk:Destroy()
		idle:Destroy()
		folder:SetAttribute("PopulationLimit", #(authoredRoutes or ROUTES))
	end)
end
return Service
