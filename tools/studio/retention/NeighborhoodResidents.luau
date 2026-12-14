--!strict
-- Edit-time posed, grounded R15 display figures. The existing audited avatar clothes are reused.
local Collection = game:GetService("CollectionService")
local Residents = {}
local cloth = Color3.fromRGB(54, 98, 102)
local timber = Color3.fromRGB(119, 83, 54)
local function tool(
	limb: BasePart,
	parent: Model,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3
): BasePart
	local part = Instance.new("Part")
	part.Name, part.Size, part.Material, part.Color = name, size, Enum.Material.SmoothPlastic, color
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.Massless =
		false, false, false, false, true
	part.CFrame, part.Parent = limb.CFrame * cf, parent
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = limb, part, part
	return part
end
local tops = {
	Color3.fromRGB(61, 108, 125),
	Color3.fromRGB(133, 80, 71),
	Color3.fromRGB(92, 113, 79),
	Color3.fromRGB(183, 138, 81),
	Color3.fromRGB(91, 82, 119),
	Color3.fromRGB(68, 126, 115),
}
local slacks =
	{ Color3.fromRGB(52, 63, 77), Color3.fromRGB(76, 70, 62), Color3.fromRGB(50, 70, 80) }
function Residents.face(m: Model)
	if m:GetAttribute("SceneFace") == 1 then
		return
	end
	local head = m:FindFirstChild("Head")
	if head and head:IsA("MeshPart") then
		-- The dynamic avatar albedo is white without its humanoid compositor.
		-- The built-in generic Roblox face is a single decal on the actual skin color.
		head.TextureID = ""
		local face = Instance.new("Decal")
		face.Name, face.Face, face.Texture =
			"SceneFace", Enum.NormalId.Front, "rbxasset://textures/face.png"
		face.Parent = head
	end
	m:SetAttribute("SceneFace", 1)
end
function Residents.dress(m: Model, id: number, role: string)
	if m:GetAttribute("SceneWardrobe") == 1 then
		return
	end
	local colors = m:FindFirstChildOfClass("BodyColors")
	local upper = assert(m:FindFirstChild("UpperTorso")) :: BasePart
	local skin = if colors then colors.HeadColor3 else upper.Color
	local jacket = if role == "Worker"
		then Color3.fromRGB(175, 116, 66)
		elseif role == "Vendor" then Color3.fromRGB(63, 128, 119)
		else tops[1 + id % #tops]
	local pants = slacks[1 + id % #slacks]
	for _, v in m:GetChildren() do
		if v:IsA("Shirt") then
			v.ShirtTemplate = ""
		elseif v:IsA("Pants") then
			v.PantsTemplate = ""
		elseif v:IsA("ShirtGraphic") then
			v.Graphic = ""
		end
	end
	if colors then
		colors.TorsoColor3, colors.LeftArmColor3, colors.RightArmColor3 = jacket, jacket, jacket
		colors.LeftLegColor3, colors.RightLegColor3 = pants, pants
	end
	for _, v in m:GetChildren() do
		if not v:IsA("BasePart") then
			continue
		end
		if v.Name:find("Torso") or v.Name:find("Arm") then
			v.Color = jacket
		elseif v.Name:find("Leg") then
			v.Color = pants
		elseif v.Name:find("Foot") then
			v.Color = Color3.fromRGB(58, 55, 52)
		elseif v.Name:find("Hand") then
			v.Color = skin
		end
	end
	local depth = upper.Size.Z * 0.52
	local collar = Color3.fromRGB(218, 211, 183)
	for _, side in { -1, 1 } do
		tool(
			upper,
			m,
			"ClothCollar",
			CFrame.new(side * 0.12, upper.Size.Y * 0.32, -depth) * CFrame.Angles(0, 0, side * 0.39),
			Vector3.new(0.11, 0.23, 0.045),
			collar
		)
	end
	if role == "Worker" or role == "Sweeper" then
		tool(
			upper,
			m,
			"ReflectiveBand",
			CFrame.new(0, -upper.Size.Y * 0.14, -depth),
			Vector3.new(upper.Size.X * 0.69, 0.075, 0.044),
			Color3.fromRGB(209, 195, 135)
		)
	end
	m:SetAttribute("SceneWardrobe", 1)
end
local function pitch(x: number, y: number?, z: number?): CFrame
	return CFrame.fromOrientation(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end
function Residents.place(
	folder: Folder,
	pose: CFrame,
	role: string,
	id: number,
	template: Model
): Model
	local m = template:Clone()
	m.Name, m.ModelStreamingMode =
		string.format("%02d_%s", id, role), Enum.ModelStreamingMode.Atomic
	m:SetAttribute("SceneRole", role)
	m:SetAttribute("IdlePhase", (id * 2.391) % (math.pi * 2))
	local h = assert(m:FindFirstChildOfClass("Humanoid"))
	local hipHeight = h.HipHeight
	-- Scenic models need no state machine, pathfinder, animator or simulated ball sockets.
	h:Destroy()
	local root = assert(m:FindFirstChild("HumanoidRootPart")) :: BasePart
	local joints: { [BasePart]: { Motor6D } } = {}
	local changed: { [string]: CFrame } = {}
	if role == "Bench" then
		changed.LeftHip, changed.RightHip, changed.LeftKnee, changed.RightKnee =
			pitch(83, 0, -5), pitch(84, 0, 6), pitch(-82), pitch(-85)
		changed.LeftShoulder, changed.RightShoulder = pitch(20), pitch(23)
	elseif role == "Sweeper" or role == "Fishing" then
		changed.RightShoulder, changed.LeftShoulder = pitch(37, -7, 10), pitch(27, 7, -10)
		changed.RightElbow, changed.LeftElbow = pitch(34), pitch(42)
	elseif role == "Reader" or role == "Vendor" or role == "Worker" then
		changed.RightShoulder, changed.RightElbow = pitch(24, 0, 7), pitch(66)
	elseif role == "Resting" or role == "Friend" then
		changed.LeftShoulder, changed.LeftElbow = pitch(18), pitch(38)
	end
	changed.Neck = pitch(0, (id % 5 - 2) * 4)
	-- Current Studio bakes R15 as AnimationConstraint + ball sockets; older rigs contain motors.
	-- Convert attachment pairs (including rigid hair attachments) into a single anchored rig.
	for _, v in m:GetDescendants() do
		if v:IsA("AnimationConstraint") or v:IsA("RigidConstraint") then
			local a0, a1 = v.Attachment0, v.Attachment1
			if
				a0
				and a1
				and a0.Parent
				and a1.Parent
				and a0.Parent:IsA("BasePart")
				and a1.Parent:IsA("BasePart")
			then
				local new = Instance.new("Motor6D")
				new.Name = v.Name
				local parentPart, childPart = a0.Parent, a1.Parent
				if parentPart:FindFirstAncestorOfClass("Accessory") then
					parentPart, childPart = childPart, parentPart
					a0, a1 = a1, a0
				end
				new.Part0, new.Part1, new.C0, new.C1 = parentPart, childPart, a0.CFrame, a1.CFrame
				new.Parent = childPart
			end
			v:Destroy()
		elseif v:IsA("BallSocketConstraint") or v:IsA("NoCollisionConstraint") then
			v:Destroy()
		end
	end
	-- Solve the baked pose before the model enters the world; the anchored root holds the entire assembly.
	for _, item in m:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored, item.CanCollide, item.CanTouch, item.CanQuery, item.CastShadow, item.Massless =
				item == root, false, false, false, false, true
		elseif item:IsA("Motor6D") and item.Part0 and item.Part1 then
			local links = joints[item.Part0] or {}
			table.insert(links, item)
			joints[item.Part0] = links
			item.C0 *= changed[item.Name] or CFrame.identity
		end
	end
	local base = if role == "Bench" then 2.40 else hipHeight + root.Size.Y / 2
	root.CFrame = pose * CFrame.new(0, base, 0)
	local function join(part: BasePart)
		for _, j in joints[part] or {} do
			local child = j.Part1
			if child then
				child.CFrame = part.CFrame * j.C0 * j.C1:Inverse()
				join(child)
			end
		end
	end
	join(root)
	assert(
		m:FindFirstChild("Neck", true) and m:FindFirstChild("RightShoulder", true),
		"Incomplete static R15 rig"
	)
	m:SetAttribute("ScenePose", 2)
	m.PrimaryPart = root
	local hand = m:FindFirstChild("RightHand") :: BasePart?
	if hand then
		if role == "Sweeper" then
			local grip = CFrame.new(0, -0.48, -0.25) * pitch(20, 0, -10)
			tool(hand, m, "Broomstick", grip, Vector3.new(0.075, 3.25, 0.075), timber)
			tool(
				hand,
				m,
				"Bristles",
				grip * CFrame.new(0, -1.63, 0),
				Vector3.new(0.76, 0.4, 0.3),
				Color3.fromRGB(168, 138, 91)
			)
		elseif role == "Fishing" then
			local grip = CFrame.new(0, 0.70, -1.1) * pitch(-47)
			tool(hand, m, "Rod", grip, Vector3.new(0.055, 4.9, 0.055), timber)
			tool(
				hand,
				m,
				"Reel",
				grip * CFrame.new(0.1, -1.35, 0),
				Vector3.new(0.21, 0.18, 0.15),
				cloth
			)
		elseif role == "Reader" then
			tool(
				hand,
				m,
				"Book",
				CFrame.new(0, -0.03, -0.17) * pitch(15),
				Vector3.new(0.52, 0.7, 0.085),
				cloth
			)
		elseif role == "Worker" then
			tool(
				hand,
				m,
				"Clipboard",
				CFrame.new(0, -0.06, -0.19) * pitch(22),
				Vector3.new(0.55, 0.76, 0.065),
				timber
			)
		elseif role == "Shopper" then
			tool(hand, m, "ShopBag", CFrame.new(0, -0.52, 0), Vector3.new(0.65, 0.9, 0.40), cloth)
		end
	end
	Residents.dress(m, id, role)
	Residents.face(m)
	m.Parent = folder
	Collection:AddTag(m, "SamaraScenicResident")
	return m
end
-- Two neighbors on the public Volga promenade share one bench and face each other.
function Residents.benchNeighbors(actors: Folder)
	local left = actors:FindFirstChild("38_Bench")
	local right = actors:FindFirstChild("39_Bench")
	if not left or not left:IsA("Model") or not right or not right:IsA("Model") then
		return
	end
	if left:GetAttribute("SeatedNeighbor") and right:GetAttribute("SeatedNeighbor") then
		return
	end
	local anchor = left:GetAttribute("OriginalBenchSeat") or left:GetPivot()
	for i, model in { left, right } do
		if model:GetAttribute("SeatedNeighbor") then
			continue
		end
		model:SetAttribute("OriginalBenchSeat", model:GetPivot())
		local side = if i == 1 then -1 else 1
		model:PivotTo(
			anchor * CFrame.new(side * 1.12, 0, 0) * CFrame.Angles(0, math.rad(8 * side), 0)
		)
		for _, accessory in model:GetChildren() do
			if
				not accessory:IsA("Accessory")
				or accessory.AccessoryType ~= Enum.AccessoryType.Hair
			then
				continue
			end
			local handle = accessory:FindFirstChild("Handle")
			if handle and handle:IsA("MeshPart") then
				local silver = if i == 1
					then Color3.fromRGB(158, 152, 143)
					else Color3.fromRGB(202, 193, 179)
				handle:SetAttribute("OriginalHairTexture", handle.TextureID)
				handle.TextureID = ""
				local appearance = handle:FindFirstChildOfClass("SurfaceAppearance")
				if appearance then
					appearance:SetAttribute("OriginalHairColorMap", appearance.ColorMap)
					appearance.ColorMap = ""
					appearance.Color = silver
				end
				handle.Color = silver
			end
		end
		local upper = model:FindFirstChild("UpperTorso") :: BasePart
		local hand = model:FindFirstChild("LeftHand") :: BasePart
		if i == 1 then
			local yarn = Color3.fromRGB(147, 86, 100)
			tool(
				upper,
				model,
				"KnittedScarf",
				CFrame.new(0, upper.Size.Y * 0.43, -0.05),
				Vector3.new(0.79, 0.16, upper.Size.Z + 0.09),
				yarn
			)
			tool(
				upper,
				model,
				"ScarfEnd",
				CFrame.new(-0.20, upper.Size.Y * 0.15, -upper.Size.Z * 0.56)
					* CFrame.Angles(0, 0, -0.12),
				Vector3.new(0.22, 0.51, 0.09),
				yarn
			)
		else
			local leather = Color3.fromRGB(115, 81, 61)
			tool(
				hand,
				model,
				"Handbag",
				CFrame.new(0.11, -0.51, 0.06),
				Vector3.new(0.58, 0.49, 0.24),
				leather
			)
			for _, x in { -0.08, 0.27 } do
				tool(
					hand,
					model,
					"HandleStrap",
					CFrame.new(x, -0.19, 0.06),
					Vector3.new(0.05, 0.24, 0.07),
					leather
				)
			end
		end
		model:SetAttribute("SeatedNeighbor", i)
	end
end

return table.freeze(Residents)
