--!strict
-- Exterior trim rotates with the existing wheel. The tire and its Motor6D remain untouched.
local Design = {}
local graphite = Color3.fromRGB(75, 82, 87)
local bronze = Color3.fromRGB(177, 136, 83)
local silver = Color3.fromRGB(169, 177, 180)
local steel = Color3.fromRGB(113, 124, 128)
local black = Color3.fromRGB(34, 38, 41)

local function style(wheel: Model, chassis: BasePart, option: number)
	if wheel:GetAttribute("AppliedRimDesign") == option then
		return
	end
	local tire = wheel:FindFirstChild("TyreSidewall")
	if not tire or not tire:IsA("BasePart") then
		return
	end
	local side = if chassis.CFrame:PointToObjectSpace(tire.Position).X >= 0 then 1 else -1
	local outward = chassis.CFrame.RightVector * side
	local old = wheel:FindFirstChild("SelectedRimDesign")
	if old then
		old:Destroy()
	end
	local rim: BasePart? = nil
	for _, v in wheel:GetChildren() do
		if not v:IsA("BasePart") or (v.Position - tire.Position):Dot(outward) < 0.1 then
			continue
		end
		if v.Name == "Rim" then
			rim = v
		elseif v.Name ~= "TyreSidewall" then
			if v:GetAttribute("FactoryRimAlpha") == nil then
				v:SetAttribute("FactoryRimAlpha", v.Transparency)
			end
			v.Transparency = if option == 1 then v:GetAttribute("FactoryRimAlpha") else 1
		end
	end
	if not rim then
		return
	end
	wheel:SetAttribute("AppliedRimDesign", option)
	if option == 1 then
		return
	end
	local holder = Instance.new("Folder")
	holder.Name, holder.Parent = "SelectedRimDesign", wheel
	local center = rim.CFrame
	local axis = if center.RightVector:Dot(outward) > 0 then 1 else -1
	local function trim(
		name: string,
		shape: Enum.PartType,
		offset: CFrame,
		size: Vector3,
		color: Color3
	)
		local p = Instance.new("Part")
		p.Name, p.Shape, p.Size = name, shape, size
		p.Color, p.Material = color, Enum.Material.Metal
		p.Massless, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
			true, false, false, false, false
		p.CFrame, p.Parent = center * offset, holder
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = rim, p, p
	end
	local disk = Enum.PartType.Cylinder
	local metal = ({ graphite, bronze, silver, steel })[option - 1]
	trim(
		"Dish",
		disk,
		CFrame.new(axis * 0.064, 0, 0),
		Vector3.new(0.045, 1.51, 1.51),
		if option == 5 then metal else black
	)
	local count = ({ 5, 4, 9, 8 })[option - 1]
	for i = 1, count do
		local origin = CFrame.new(axis * 0.096, 0, 0)
			* CFrame.Angles((i - 1) * math.pi * 2 / count, 0, 0)
		if option == 5 then
			trim(
				"Vent",
				disk,
				origin * CFrame.new(0, 0.51, 0),
				Vector3.new(0.025, 0.25, 0.25),
				black
			)
		else
			local spokes = if option == 3 then 2 else 1
			for j = 1, spokes do
				local angle = if option == 4
					then 0.31
					elseif option == 3 then (j - 1.5) * 0.34
					else 0
				local frame = origin
					* CFrame.new(0, 0.15, 0)
					* CFrame.Angles(angle, 0, 0)
					* CFrame.new(0, 0.27, 0)
				trim(
					"Spoke",
					Enum.PartType.Block,
					frame,
					Vector3.new(
						0.074,
						0.59,
						if option == 2 then 0.20 elseif option == 4 then 0.14 else 0.085
					),
					metal
				)
			end
		end
	end
	trim("CenterCap", disk, CFrame.new(axis * 0.16, 0, 0), Vector3.new(0.08, 0.39, 0.39), metal)
end

function Design.apply(model: Model, chassis: BasePart, option: number)
	for _, wheel in model:GetChildren() do
		if wheel:IsA("Model") and wheel:GetAttribute("VehicleVisualRole") == "Wheel" then
			style(wheel, chassis, option)
		end
	end
end
return Design
