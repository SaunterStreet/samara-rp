--!strict
local Players = game:GetService("Players")
local Appearance = require(game.ReplicatedStorage.Shared.civic.AvatarAppearance)
local E = require(script.Parent.Elements)
local Avatar = {}
local photograph: Model? = nil
function Avatar.clear()
	if photograph then
		photograph:Destroy()
		photograph = nil
	end
end
function Avatar.capture(player: Player)
	Avatar.clear()
	local character = player.Character
	if not character then
		return
	end
	local archivable = character.Archivable
	character.Archivable = true
	photograph = character:Clone()
	character.Archivable = archivable
end
function Avatar.create(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	ownerId: number,
	appearance: any?,
	fullBody: boolean?
): ViewportFrame
	local view = Instance.new("ViewportFrame")
	view.Name, view.Position, view.Size = "AvatarPortrait", position, size
	view.BackgroundColor3, view.BorderSizePixel = Color3.fromHex("D9E8FF"), 0
	view.Ambient, view.LightColor, view.LightDirection =
		Color3.fromRGB(205, 215, 225), Color3.new(1, 1, 1), Vector3.new(-1, -2, -3)
	view.Parent = parent
	E.corner(view, 16)
	local world = Instance.new("WorldModel")
	world.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 32
	camera.Parent = view
	view.CurrentCamera = camera
	local function display(model: Model)
		if not view.Parent then
			model:Destroy()
			return
		end
		for _, v in model:GetDescendants() do
			if
				v:IsA("BaseScript")
				or v:IsA("ModuleScript")
				or v:IsA("Animator")
				or v:IsA("BillboardGui")
			then
				v:Destroy()
			elseif v:IsA("BasePart") then
				v.Anchored, v.CanCollide, v.LocalTransparencyModifier = true, false, 0
			end
		end
		model:PivotTo(CFrame.identity)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.AutomaticScalingEnabled = false
		end
		-- Anchored snapshot handles do not get a physics step to solve accessory welds.
		for _, accessory in model:GetChildren() do
			if accessory:IsA("Accessory") then
				local handle = accessory:FindFirstChild("Handle")
				local weld = handle and handle:FindFirstChildOfClass("Weld")
				if handle and handle:IsA("BasePart") and weld then
					if weld.Part0 == handle and weld.Part1 then
						handle.CFrame = weld.Part1.CFrame * weld.C1 * weld.C0:Inverse()
					elseif weld.Part1 == handle and weld.Part0 then
						handle.CFrame = weld.Part0.CFrame * weld.C0 * weld.C1:Inverse()
					end
				end
			end
		end
		model.Parent = world
		local head = model:FindFirstChild("Head")
		local box, extent = model:GetBoundingBox()
		local center = if not fullBody
				and head
				and head:IsA("BasePart")
			then head.Position - Vector3.new(0, 0.35, 0)
			else box.Position
		local distance = if fullBody then math.max(8, extent.Y * 2.1) else 5.8
		camera.CFrame = CFrame.lookAt(center + Vector3.new(0, 0.1, -distance), center)
	end
	if appearance and ownerId == Players.LocalPlayer.UserId and photograph then
		display(photograph:Clone())
		return view
	end
	local replicas = game.ReplicatedStorage:FindFirstChild("CivicPortraits")
	local replica = replicas and replicas:FindFirstChild(tostring(ownerId))
	if appearance and replica and replica:IsA("Model") then
		display(replica:Clone())
		return view
	end
	local owner = Players:GetPlayerByUserId(ownerId)
	if not appearance and owner and owner.Character then
		local before = owner.Character.Archivable
		owner.Character.Archivable = true
		local clone = owner.Character:Clone()
		owner.Character.Archivable = before
		if clone then
			display(clone)
		end
	else
		task.spawn(function()
			local ok, model = pcall(function()
				if appearance then
					local desc = Appearance.description(appearance)
					local result = Players:CreateHumanoidModelFromDescriptionAsync(
						desc,
						if appearance.Rig == "R6"
							then Enum.HumanoidRigType.R6
							else Enum.HumanoidRigType.R15
					)
					desc:Destroy()
					return result
				end
				return Players:CreateHumanoidModelFromUserIdAsync(ownerId)
			end)
			if ok then
				display(model)
			end
		end)
	end
	return view
end
return Avatar
