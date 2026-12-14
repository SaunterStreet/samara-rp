--!strict
local Finish = require(game.ReplicatedStorage.Shared.vehicle.CarFinish)
local Mesh = require(script.Parent.Parent.world.MeshLibrary)
local Visual = {}
local RimDesign = require(script.Parent.RimDesign)
local rimColors = {
	Color3.new(1, 1, 1),
	Color3.fromRGB(49, 54, 60),
	Color3.fromRGB(184, 142, 84),
	Color3.fromRGB(169, 177, 180),
	Color3.fromRGB(113, 124, 128),
}
local function plate(root: BasePart, body: Model, sign: number): TextLabel
	local name = if sign < 0 then "FrontRegistration" else "RearRegistration"
	local existing = root:FindFirstChild(name)
	if existing then
		return existing.SurfaceGui.Number
	end
	-- Get the extent in chassis space even when the donor has a rotated pivot.
	local cf, size = body:GetBoundingBox()
	local localCf = root.CFrame:ToObjectSpace(cf)
	local extent = (
		math.abs(localCf.RightVector.Z) * size.X
		+ math.abs(localCf.UpVector.Z) * size.Y
		+ math.abs(localCf.LookVector.Z) * size.Z
	) * 0.5
	local p = Instance.new("Part")
	p.Name, p.Size = name, Vector3.new(2.35, 0.58, 0.08)
	p.CFrame = root.CFrame
		* CFrame.new(0, -0.06, localCf.Z + sign * (extent + 0.055))
		* CFrame.Angles(0, if sign > 0 then math.pi else 0, 0)
	p.Color, p.Material = Color3.fromRGB(228, 227, 213), Enum.Material.SmoothPlastic
	p.Massless, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
		true, false, false, false, false
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = root, p, p
	p.Parent = root
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence, gui.Parent =
		Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 100, 0.8, p
	local label = Instance.new("TextLabel")
	label.Name, label.Font, label.TextScaled, label.TextColor3 =
		"Number", Enum.Font.GothamBold, true, Color3.fromRGB(29, 32, 34)
	label.Size, label.BackgroundTransparency, label.Parent = UDim2.fromScale(1, 1), 1, gui
	return label
end
local function tailSticker(root: BasePart, style: number)
	local holder = root:FindFirstChild("RearRegistration")
	if not holder or not holder:IsA("BasePart") then
		return
	end
	local label = holder:FindFirstChild("PostcardBadge")
	if style == 1 then
		if label then
			label:Destroy()
		end
		return
	end
	if label and label:GetAttribute("Design") == style then
		return
	end
	if label then
		label:Destroy()
	end
	-- A small bumper badge beside the registration. Pure shapes keep the illustration asset-free.
	local badge = Instance.new("Part")
	badge.Name, badge.Size, badge.CFrame =
		"PostcardBadge", Vector3.new(0.82, 0.56, 0.07), holder.CFrame * CFrame.new(1.82, 0, 0)
	badge.CanCollide, badge.CanQuery, badge.CanTouch, badge.Massless, badge.CastShadow =
		false, false, false, true, false
	badge.Color = Color3.fromRGB(224, 221, 190)
	badge:SetAttribute("Design", style)
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = holder, badge, badge
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.LightInfluence, gui.Parent =
		Enum.NormalId.Front, Vector2.new(120, 84), 0.4, badge
	local function graphic(x, y, w, h, color, rotation, round)
		local f = Instance.new("Frame")
		f.Position, f.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
		f.Rotation, f.BorderSizePixel, f.BackgroundColor3 = rotation, 0, color
		if round then
			local corner = Instance.new("UICorner")
			corner.CornerRadius, corner.Parent = UDim.new(1, 0), f
		end
		f.Parent = gui
	end
	if style == 2 then
		for i = 0, 2 do
			graphic(
				0.13 + i * 0.24,
				0.47 - i % 2 * 0.10,
				0.31,
				0.15,
				Color3.fromRGB(41, 112, 125),
				if i % 2 == 0 then -18 else 18,
				true
			)
		end
	else
		graphic(0.35, 0.19, 0.33, 0.45, Color3.fromRGB(203, 118, 56), 0, true)
		graphic(0.13, 0.65, 0.74, 0.10, Color3.fromRGB(73, 111, 105), 0, true)
	end
	badge.Parent = holder
end
function Visual.apply(record: any, entry: any, owner: number, car: any)
	if entry.Electric then
		return
	end
	local model: Model = record.car.model
	local body: Model? = nil
	for _, child in model:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("VehicleVisualRole") == nil then
			body = child
			break
		end
	end
	if not body then
		return
	end
	local looks = car.Looks or Finish.Default
	Mesh.tint(body, "VehiclePaint", entry.Colors[car.Color])
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		if
			part:IsDescendantOf(body)
			and (
				part:GetAttribute("CreatorPaint")
				or part:GetAttribute("TintGroup") == "VehiclePaint"
			)
		then
			if part:GetAttribute("EnamelReflectance") == nil then
				part:SetAttribute("EnamelMaterial", part.Material.Name)
				part:SetAttribute("EnamelReflectance", part.Reflectance)
			end
			local metallic = looks.Coat == 2
			part.Material = if metallic
				then Enum.Material.Metal
				else Enum.Material[part:GetAttribute("EnamelMaterial")]
			part.Reflectance = if metallic then 0.22 else part:GetAttribute("EnamelReflectance")
		end
		local rim = part:GetAttribute("VehicleWheelArt")
			and (
				part.Name == "Rim"
				or part.Name == "Spoke"
				or part.Name == "Hubcap"
				or part.Name == "AxleCap"
			)
		local name = part.Name:lower()
		local glass = not part:GetAttribute("VehicleLampRole")
			and part:IsDescendantOf(body)
			and (
				part.Material == Enum.Material.Glass
				or part.Transparency > 0 and part.Transparency < 0.95
				or name:find("windscreen", 1, true)
				or name:find("windshield", 1, true)
				or name:find("window", 1, true)
			)
		if rim or glass then
			if part:GetAttribute("FactoryFinishColor") == nil then
				part:SetAttribute("FactoryFinishColor", part.Color)
				part:SetAttribute("FactoryFinishTransparency", part.Transparency)
			end
			local base = part:GetAttribute("FactoryFinishColor")
			if rim then
				part.Color = if looks.Rim == 1 then base else rimColors[looks.Rim]
			elseif glass then
				part.Color = base:Lerp(Color3.fromRGB(28, 38, 45), ({ 0, 0.36, 0.72 })[looks.Tint])
				part.Transparency = part:GetAttribute("FactoryFinishTransparency")
					* ({ 1, 0.78, 0.5 })[looks.Tint]
			end
		end
	end
	RimDesign.apply(model, record.car.chassis, looks.Rim)
	model:SetAttribute("CoatOption", looks.Coat or 1)
	local registration = Finish.plate(entry.Id, owner, looks.Plate)
	for _, sign in { -1, 1 } do
		plate(record.car.chassis, body, sign).Text = registration
	end
	require(script.Parent.Parent.game.PostcardRewards).plate(model, owner)
	tailSticker(record.car.chassis, looks.Sticker or 1)
	model:SetAttribute("Registration", registration)
	model:SetAttribute("TintOption", looks.Tint)
	model:SetAttribute("RimOption", looks.Rim)
end
return Visual
