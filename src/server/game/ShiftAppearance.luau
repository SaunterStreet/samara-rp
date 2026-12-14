--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local CityRegistry = require(game.ReplicatedStorage.Shared.world.CityRegistry)
local Appearance = {}
local names = {
	Taxi = L10n.source("Text.e0b161af79a5"),
	Bus = L10n.source("Text.8beeac5ac6b8"),
	Minibus = L10n.source("Text.d7ab07da4b06"),
	Trolley = L10n.source("Text.ceeaeb7ff87a"),
	Tram = L10n.source("Text.9543c9fce56e"),
	CarCourier = L10n.source("Text.6e6be42c9d97"),
	Sanitation = L10n.source("Text.8de278a534da"),
	MopedCourier = L10n.source("Text.db626c7c5605"),
	Factory = L10n.source("Text.f3f0319a5325"),
	construction = L10n.source("Text.76528d25af5a"),
	postal = L10n.source("Text.47cabe21c5a4"),
	mechanic = L10n.source("Text.047ea51dd809"),
}
local lineNames = {
	Bus = L10n.source("Text.797bedf5c18d"),
	Minibus = L10n.source("Text.4300720c57f6"),
	Trolley = names.Trolley,
	Tram = names.Tram,
}
local workColors = {
	Taxi = Color3.fromRGB(215, 163, 59),
	CarCourier = Color3.fromRGB(152, 81, 62),
	MopedCourier = Color3.fromRGB(152, 81, 62),
	Sanitation = Color3.fromRGB(84, 126, 102),
	construction = Color3.fromRGB(190, 115, 61),
	Factory = Color3.fromRGB(84, 122, 121),
	postal = Color3.fromRGB(92, 124, 151),
	mechanic = Color3.fromRGB(91, 113, 125),
}
local function vest(uniform: Model, torso: BasePart, color: Color3)
	local size = torso.Size
	for _, side in { -1, 0, 1 } do
		local panel = Instance.new("Part")
		local back = side == 0
		panel.Name = if back then "VestBack" elseif side < 0 then "VestLeft" else "VestRight"
		panel.Size =
			Vector3.new(size.X * (if back then 0.93 else 0.40), size.Y * 0.82, size.Z * 0.075)
		panel.CFrame = torso.CFrame
			* CFrame.new(
				side * size.X * 0.255,
				-size.Y * 0.025,
				size.Z * (if back then 0.55 else -0.55)
			)
		panel.Color, panel.Material = color, Enum.Material.Fabric
		panel.Massless, panel.CanCollide, panel.CanTouch, panel.CanQuery = true, false, false, false
		panel.Parent = uniform
		local joint = Instance.new("WeldConstraint")
		joint.Part0, joint.Part1, joint.Parent = torso, panel, panel
	end
end
function Appearance.update(player: Player, session: any, data: any?)
	local kind = if session.taxiShift
		then "Taxi"
		elseif session.transportWork then session.transportWork.kind
		elseif session.occupation then session.occupation.kind
		elseif session.job then "MopedCourier"
		elseif session.factoryJob then "Factory"
		else nil
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local head = character and character:FindFirstChild("Head")
	if not character or not head or not head:IsA("BasePart") then
		return
	end
	if not human or human.Health <= 0 then
		kind = nil
	end
	local label = kind and names[kind]
	local work = session.transportWork
	if kind and work and work.kind == kind and work.lineId and lineNames[kind] then
		local registry = CityRegistry.active()
		local line = registry
			and registry.Transit
			and registry.Transit.Lines
			and registry.Transit.Lines[work.lineId]
		label = lineNames[kind]
		if line and line.Kind == kind then
			label ..= " №" .. line.Number
		end
	end
	player:SetAttribute("ShiftRole", label)
	local today = data and data.Today
	player:SetAttribute("ResidentBadge", today and today.Equipped)
	player:SetAttribute(
		"CalendarEdition",
		if today and today.Equipped == "Calendar"
			then today.Edition or math.floor(today.Visits / 7)
			else nil
	)
	player:SetAttribute(
		"WorkRankKey",
		if kind and data
			then require(script.Parent.CareerRules).rank(data.Career.Operations, kind).Key
			else nil
	)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	local edition = player:GetAttribute("CalendarEdition")
	local oldPin = character:FindFirstChild("VolgaEditionPin")
	if oldPin and oldPin:GetAttribute("Edition") ~= edition then
		oldPin:Destroy()
		oldPin = nil
	end
	if edition and not oldPin and torso and torso:IsA("BasePart") then
		local pin = Instance.new("Part")
		pin.Name, pin.Material = "VolgaEditionPin", Enum.Material.Metal
		pin.Shape = if edition % 2 == 1 then Enum.PartType.Ball else Enum.PartType.Block
		pin.Size = Vector3.new(0.32, 0.32, 0.09)
		pin.Color = Color3.fromHSV((0.53 + edition * 0.381966) % 1, 0.68, 0.94)
		pin.CanCollide, pin.CanQuery, pin.CanTouch, pin.Massless = false, false, false, true
		pin.CFrame = torso.CFrame
			* CFrame.new(torso.Size.X * 0.28, torso.Size.Y * 0.28, -torso.Size.Z * 0.5 - 0.07)
			* CFrame.Angles(0, 0, math.rad(45))
		pin:SetAttribute("Edition", edition)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = torso, pin, pin
		pin.Parent = character
	end
	if
		torso
		and torso:IsA("BasePart")
		and data
		and data.DailyQuests
		and data.DailyQuests.WeekPin
		and not character:FindFirstChild("CityWeekPin")
	then
		local pin = Instance.new("Part")
		pin.Name, pin.Size, pin.Shape =
			"CityWeekPin", Vector3.new(0.30, 0.32, 0.08), Enum.PartType.Ball
		pin.CanCollide, pin.CanTouch, pin.CanQuery, pin.Massless = false, false, false, true
		pin.Material, pin.Color = Enum.Material.Metal, Color3.fromRGB(231, 183, 79)
		pin.CFrame, pin.Parent =
			torso.CFrame * CFrame.new(
				-torso.Size.X * 0.26,
				torso.Size.Y * 0.22,
				-torso.Size.Z * 0.60 - 0.04
			),
			character
		local joint = Instance.new("WeldConstraint")
		joint.Part0, joint.Part1, joint.Parent = torso, pin, pin
	end
	local cap = character:FindFirstChild("ShiftUniform")
	if cap and cap:GetAttribute("ShiftKind") == kind then
		return
	end
	if cap then
		cap:Destroy()
	end
	if not label then
		return
	end
	-- Each piece is welded to its own body part. Stream the outfit together.
	local uniform = Instance.new("Model")
	uniform.Name = "ShiftUniform"
	uniform.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	uniform:SetAttribute("ShiftKind", kind)
	local handle = Instance.new("Part")
	handle.Name, handle.Size, handle.Color =
		"Handle",
		Vector3.new(head.Size.X * 1.12, head.Size.Y * 0.41, head.Size.Z * 1.14),
		workColors[kind] or Color3.fromRGB(63, 98, 128)
	handle.Shape = Enum.PartType.Ball
	handle.Massless, handle.CanCollide, handle.CanTouch, handle.CanQuery = true, false, false, false
	handle.CFrame, handle.Parent = head.CFrame * CFrame.new(0, 0.63, 0), uniform
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = head, handle, handle
	if torso and torso:IsA("BasePart") then
		vest(uniform, torso, handle.Color)
	else
		-- R15 can replicate the head before the upper torso. The current shift owns
		-- this connection, including when the player finishes work or respawns early.
		local pending: RBXScriptConnection
		pending = character.ChildAdded:Connect(function(child)
			if
				(child.Name == "UpperTorso" or child.Name == "Torso")
				and child:IsA("BasePart")
				and uniform.Parent == character
				and not uniform:FindFirstChild("VestBack")
			then
				pending:Disconnect()
				vest(uniform, child, handle.Color)
			end
		end)
		uniform.Destroying:Once(function()
			pending:Disconnect()
		end)
	end
	uniform.Parent = character
end
return Appearance
