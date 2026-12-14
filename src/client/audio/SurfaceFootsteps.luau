--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Audio = require(script.Parent.AudioController)
local Steps = {}
local materials: { [Enum.Material]: string } = {}
for _, entry in
	{
		{
			"StepAsphalt",
			{
				Enum.Material.Asphalt,
				Enum.Material.Basalt,
				Enum.Material.Rock,
			},
		},
		{
			"StepTile",
			{
				Enum.Material.Concrete,
				Enum.Material.Brick,
				Enum.Material.Marble,
				Enum.Material.Slate,
				Enum.Material.Cobblestone,
				Enum.Material.Pavement,
				Enum.Material.Plastic,
				Enum.Material.SmoothPlastic,
				Enum.Material.Granite,
				Enum.Material.CeramicTiles,
			},
		},
		{
			"StepGrass",
			{
				Enum.Material.Grass,
				Enum.Material.LeafyGrass,
				Enum.Material.Ground,
				Enum.Material.Mud,
			},
		},
		{ "StepWood", { Enum.Material.Wood, Enum.Material.WoodPlanks } },
		{
			"StepMetal",
			{
				Enum.Material.Metal,
				Enum.Material.CorrodedMetal,
				Enum.Material.DiamondPlate,
				Enum.Material.Foil,
			},
		},
	}
do
	for _, material in entry[2] :: { Enum.Material } do
		materials[material] = entry[1] :: string
	end
end

function Steps.start(): () -> ()
	local player = Players.LocalPlayer
	local random = Random.new()
	local avatar: Model? = nil
	local humanoid: Humanoid? = nil
	local stock: { [Instance]: number } = {}
	local characterConnections: { RBXScriptConnection } = {}
	local custom = false
	local function stockVolume(item: Instance, volume: number)
		if item:IsA("Sound") or item:IsA("AudioPlayer") then
			item.Volume = volume
		end
	end
	local function restore()
		custom = false
		for item, volume in stock do
			if item.Parent then
				stockVolume(item, volume)
			end
		end
	end
	local function cleanup()
		restore()
		for _, conn in characterConnections do
			conn:Disconnect()
		end
		table.clear(characterConnections)
		table.clear(stock)
		avatar, humanoid = nil, nil
	end
	local function observe(item: Instance)
		if item:IsA("Humanoid") then
			humanoid = item
		end
		-- Roblox's RbxCharacterSounds has both a Sound and an AudioPlayer implementation.
		if item.Name == "Running" and (item:IsA("Sound") or item:IsA("AudioPlayer")) then
			stock[item] = item.Volume
			table.insert(
				characterConnections,
				item:GetPropertyChangedSignal("Volume"):Connect(function()
					if custom and item.Volume > 0 then
						stock[item] = item.Volume
						item.Volume = 0
					end
				end)
			)
			if custom then
				stockVolume(item, 0)
			end
		end
	end
	local function bind(character: Model)
		cleanup()
		avatar = character
		for _, o in character:GetDescendants() do
			observe(o)
		end
		table.insert(characterConnections, character.DescendantAdded:Connect(observe))
		table.insert(
			characterConnections,
			character.DescendantRemoving:Connect(function(item)
				stock[item] = nil
			end)
		)
	end
	local added = player.CharacterAdded:Connect(bind)
	local removed = player.CharacterRemoving:Connect(cleanup)
	if player.Character then
		bind(player.Character)
	end
	local distance, elapsed = 0, 0
	local last: Vector3? = nil
	local filter = RaycastParams.new()
	filter.FilterType = Enum.RaycastFilterType.Exclude
	filter.RespectCanCollide = true
	local update = Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.075 then
			return
		end
		elapsed = 0
		local h = humanoid
		local root = avatar and avatar:FindFirstChild("HumanoidRootPart")
		if not h or not root or not root:IsA("BasePart") then
			last, distance = nil, 0
			return
		end
		local pos = root.Position
		local delta = if last
			then (Vector2.new(pos.X, pos.Z) - Vector2.new(last.X, last.Z)).Magnitude
			else 0
		last = pos
		local floor = h.FloorMaterial
		local key = materials[floor]
		local walking = h.Health > 0
			and not h.SeatPart
			and not h.Sit
			and h.MoveDirection.Magnitude > 0.1
			and (
				h:GetState() == Enum.HumanoidStateType.Running
				or h:GetState() == Enum.HumanoidStateType.Landed
			)
		if not walking or not key or delta > 7 then
			if custom then
				restore()
			end
			distance = 0
			return
		end
		if not custom then
			custom = true
			for item in stock do
				stockVolume(item, 0)
			end
		end
		distance += delta
		if distance < math.clamp(h.WalkSpeed * 0.23, 2.5, 5.6) then
			return
		end
		distance = 0
		-- The authored road and its tiled sidewalk occasionally share the same concrete material.
		filter.FilterDescendantsInstances = { avatar :: Instance }
		local hit =
			workspace:Raycast(pos, -Vector3.yAxis * (h.HipHeight + root.Size.Y / 2 + 2), filter)
		if hit then
			local p = hit.Instance
			local n = p.Name:lower()
			if n == "asphalt" or p:FindFirstAncestor("Asphalt") then
				key = "StepAsphalt"
			elseif n:find("sidewalk", 1, true) or p:FindFirstAncestor("Sidewalk") then
				key = "StepTile"
			end
		end
		Audio.play(
			key,
			if hit then hit.Position else pos,
			random:NextNumber(0.76, 0.98),
			random:NextNumber(0.92, 1.08)
		)
	end)
	return function()
		update:Disconnect()
		added:Disconnect()
		removed:Disconnect()
		cleanup()
	end
end
return table.freeze(Steps)
