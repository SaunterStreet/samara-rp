--!strict
local Players = game:GetService("Players")
local Rules = require(script.Parent.PostcardRules)
local Catalog = require(game.ReplicatedStorage.Shared.world.PostcardCatalog)
local Today = require(script.Parent.TodayRules)
local Rewards = {}
local brass = Color3.fromRGB(225, 178, 85)
local turquoise = Color3.fromRGB(48, 133, 133)
function Rewards.plate(model: Model, owner: number)
	local player = Players:GetPlayerByUserId(owner)
	local chassis = model:FindFirstChild("Chassis")
	if not chassis then
		return
	end
	for _, name in { "FrontRegistration", "RearRegistration" } do
		local base = chassis:FindFirstChild(name)
		local surface = base and base:FindFirstChildOfClass("SurfaceGui")
		local number = surface and surface:FindFirstChild("Number")
		if not number or not number:IsA("TextLabel") then
			continue
		end
		local frame = surface:FindFirstChild("PostcardFrame")
		if not player or not player:GetAttribute("PostcardPlate") then
			if frame then
				frame:Destroy()
			end
			continue
		end
		if not frame then
			local border = Instance.new("Frame")
			border.Name, border.Size, border.AnchorPoint, border.Position =
				"PostcardFrame",
				UDim2.fromScale(0.96, 0.88),
				Vector2.one * 0.5,
				UDim2.fromScale(0.5, 0.5)
			border.BackgroundTransparency, border.BorderSizePixel = 1, 0
			local stroke = Instance.new("UIStroke")
			stroke.Color, stroke.Thickness, stroke.Parent = turquoise, 3, border
			border.Parent = surface
		end
	end
end
local function piece(
	parent: Instance,
	torso: BasePart,
	name: string,
	size: Vector3,
	pose: CFrame,
	color: Color3
)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material = name, size, color, Enum.Material.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless =
		false, false, false, false, true
	p.CFrame, p.Parent = torso.CFrame * pose, parent
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = torso, p, p
	return p
end
local function clothing(
	character: Model,
	name: string,
	earned: boolean,
	make: (Folder, BasePart) -> ()
)
	local previous = character:FindFirstChild(name)
	if not earned then
		if previous then
			previous:Destroy()
		end
		return
	end
	if previous then
		return
	end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = name, character
	make(folder, torso)
end
function Rewards.sync(player: Player, data: any)
	if not data then
		return
	end
	local cards = data.Postcards or {}
	local n = Rules.count(cards)
	local mask = 0
	for index, row in Catalog do
		if cards[row.Id] then
			mask = bit32.bor(mask, bit32.lshift(1, index - 1))
		end
	end
	player:SetAttribute("PostcardMask", mask)
	player:SetAttribute("PostcardUnlocked", Today.unlocked(data))
	local frame = n >= 5
	if player:GetAttribute("PostcardPlate") ~= frame then
		player:SetAttribute("PostcardPlate", frame)
		local fleet = workspace:FindFirstChild("Vehicles")
		if fleet then
			for _, m in fleet:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("OwnerUserId") == player.UserId then
					Rewards.plate(m, player.UserId)
				end
			end
		end
	end
	local char = player.Character
	if not char then
		return
	end
	clothing(char, "PhotographerPin", n >= 10, function(f, t)
		local pos = CFrame.new(t.Size.X * 0.24, t.Size.Y * 0.19, -t.Size.Z * 0.52 - 0.045)
		piece(f, t, "Camera", Vector3.new(0.37, 0.23, 0.09), pos, brass)
		piece(f, t, "Lens", Vector3.new(0.15, 0.15, 0.07), pos * CFrame.new(0, 0, -0.06), turquoise).Shape =
			Enum.PartType.Ball
	end)
	clothing(char, "PhotographerBag", n >= 20, function(f, t)
		local pos = CFrame.new(-t.Size.X * 0.49, -t.Size.Y * 0.49, -t.Size.Z * 0.25)
		piece(f, t, "Canvas bag", Vector3.new(0.69, 0.63, 0.44), pos, turquoise)
		piece(
			f,
			t,
			"Flap",
			Vector3.new(0.73, 0.21, 0.47),
			pos * CFrame.new(0, 0.22, 0),
			Color3.fromRGB(37, 96, 99)
		)
		piece(f, t, "Clasp", Vector3.new(0.11, 0.13, 0.08), pos * CFrame.new(0, 0.09, -0.23), brass)
		piece(
			f,
			t,
			"Strap",
			Vector3.new(0.095, t.Size.Y * 1.25, 0.045),
			CFrame.new(0, 0, -t.Size.Z * 0.52) * CFrame.Angles(0, 0, -0.67),
			Color3.fromRGB(74, 61, 48)
		)
	end)
end
return Rewards
