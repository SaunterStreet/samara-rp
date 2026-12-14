--!strict
-- Edit-only import preparation. Run after Creator Store insertions into ArtQuarantine.
-- Never ship the quarantine or source controllers. See docs/ASSET_SOURCES.md.
assert(not game:GetService("RunService"):IsRunning(), "Stop Play before importing art")
local storage = game:GetService("ServerStorage")
local quarantine = storage:WaitForChild("ArtQuarantine")
local root = storage:FindFirstChild("CreatorStoreTemplates") or Instance.new("Folder")
root.Name, root.Parent = "CreatorStoreTemplates", storage
local excluded = { FL = true, FR = true, RL = true, RR = true, Wheels = true }
local function strip(instance: Instance)
	for _, d in instance:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("PackageLink") then
			d:Destroy()
		end
	end
end
strip(quarantine)
local function insideWheel(p: Instance, stop: Instance): boolean
	local node: Instance? = p.Parent
	while node and node ~= stop do
		if excluded[node.Name] then
			return true
		end
		node = node.Parent
	end
	return false
end
local function flatten(source: Instance, name: string, reference: CFrame, wheels: boolean): Model
	for _, old in root:GetChildren() do
		if old.Name == name then
			old:Destroy()
		end
	end
	local model = Instance.new("Model")
	model.Name = name
	for _, d in source:GetDescendants() do
		if not d:IsA("BasePart") or d.Transparency >= 1 or (wheels and insideWheel(d, source)) then
			continue
		end
		local donorName = d.Name:lower()
		if name == "VolnaClassicBody" then
			local node = d.Parent
			local interior = false
			while node and node ~= source do
				if node.Name == "Int" then
					interior = true
				end
				node = node.Parent
			end
			if interior or donorName == "smoke" or donorName == "smog" or donorName == "cam" then
				continue
			end
		end
		if
			name:match("^CityBuilding")
			and donorName:find("_bot_")
			and donorName:find("_trim")
			and not donorName:find("_toptrim")
		then
			continue
		end
		if
			name:match("^CityBuilding")
			and (
				donorName:find("cap_c90o")
				or donorName:find("fireescape")
				or donorName:find("rooftopunit")
				or donorName:find("planter")
				or donorName:find("evergreen")
			)
		then
			continue
		end
		if name == "ParkedBusBody" and d.Name ~= "Main" and d.Name ~= "Windows" then
			continue
		end
		if donorName:find("logo") or donorName:find("badge") or donorName:find("emblem") then
			continue
		end
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			continue
		end
		local p = d:Clone()
		-- Only visual children survive. No constraints, prompts, sounds, UI or packages.
		for _, child in p:GetChildren() do
			if
				not child:IsA("DataModelMesh")
				and not child:IsA("SurfaceAppearance")
				and not (name == "CityPanelBlock" and child:IsA("Decal"))
			then
				child:Destroy()
			end
		end
		for _, child in p:GetDescendants() do
			assert(
				child:IsA("DataModelMesh")
					or child:IsA("SurfaceAppearance")
					or (name == "CityPanelBlock" and child:IsA("Decal")),
				child.ClassName
			)
		end
		p.CFrame = reference:ToObjectSpace(d.CFrame)
		p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch =
			true, true, false, false, false
		if p:IsA("MeshPart") then
			p.CollisionFidelity, p.RenderFidelity =
				Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic
		end
		for key in p:GetAttributes() do
			p:SetAttribute(key, nil)
		end
		for _, tag in p:GetTags() do
			p:RemoveTag(tag)
		end
		local lower = d.Name:lower()
		local _, saturation, value = d.Color:ToHSV()
		local paint = (
			lower:find("roof")
			or lower:find("hood")
			or lower:find("bumper")
			or lower:find("door")
		) and not lower:find("glass")
		if
			name == "VolnaClassicBody"
			and d.Color.G > d.Color.R
			and d.Color.G > d.Color.B * 1.05
			and saturation > 0.15
			and d.Material ~= Enum.Material.Glass
		then
			paint = true
		end
		if
			(paint or (saturation < 0.08 and value > 0.9))
			and d.Material ~= Enum.Material.Glass
			and d.Material ~= Enum.Material.Neon
			and not lower:find("light")
			and not lower:find("glass")
			and not lower:find("window")
		then
			p:SetAttribute("CreatorPaint", true)
		end
		if
			name == "YantarHatchBody"
			and math.abs(d.Color.R - 213 / 255)
					+ math.abs(d.Color.G - 115 / 255)
					+ math.abs(d.Color.B - 61 / 255)
				< 0.02
		then
			p:SetAttribute("CreatorPaint", true)
		end
		if name == "VolnaClassicBody" then
			local node = d.Parent
			while node and node ~= source do
				if node.Name == "Lights" then
					p:SetAttribute("CreatorLamp", true)
				end
				if node.Name == "Lights" or node.Name == "Windows" then
					p:SetAttribute("CreatorExterior", true)
				end
				node = node.Parent
			end
		end
		p:SetAttribute("CreatorStoreArt", true)
		p:SetAttribute("CreatorSourceName", d.Name)
		p.Name = "Visual_" .. tostring(#model:GetChildren() + 1)
		p.Parent = model
	end
	model.WorldPivot = CFrame.identity
	model.Parent = root
	return model
end
local function fit(model: Model, size: Vector3, center: Vector3)
	local cf, bounds = model:GetBoundingBox()
	local scale = size / bounds
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") then
			local rotation = d.CFrame.Rotation
			local function axisScale(axis: Vector3): number
				return Vector3.new(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)):Dot(scale)
			end
			d.Size *= Vector3.new(
				axisScale(rotation.XVector),
				axisScale(rotation.YVector),
				axisScale(rotation.ZVector)
			)
			d.CFrame = CFrame.new((d.Position - cf.Position) * scale + center) * rotation
		end
	end
end
local function vehicle(
	source: Model,
	body: Instance,
	name: string,
	size: Vector3,
	center: Vector3
): Model
	local seat = source:FindFirstChildWhichIsA("VehicleSeat", true) :: VehicleSeat?
	local reference = if seat then seat.CFrame else source:GetPivot()
	local wheelPoints: { Vector3 } = {}
	local radius = 0
	local wheelRoot = source:FindFirstChild("Wheels")
	if wheelRoot then
		for _, wheelName in { "FL", "FR", "RL", "RR" } do
			local wheel = wheelRoot:FindFirstChild(wheelName)
			if wheel and wheel:IsA("BasePart") then
				table.insert(wheelPoints, wheel.Position)
				radius = math.max(radius, wheel.Size.X, wheel.Size.Y, wheel.Size.Z)
			elseif wheel and wheel:IsA("Model") then
				local cf, bounds = wheel:GetBoundingBox()
				table.insert(wheelPoints, cf.Position)
				radius = math.max(radius, bounds.X, bounds.Y, bounds.Z)
			end
		end
	else
		for _, wheel in source:GetDescendants() do
			if wheel:IsA("BasePart") and wheel.Name == "Wheel" then
				table.insert(wheelPoints, wheel.Position)
				radius = math.max(radius, wheel.Size.X, wheel.Size.Y, wheel.Size.Z)
			end
		end
	end
	assert(#wheelPoints == 4, "Four donor axle centres required: " .. name)
	local middle = Vector3.zero
	for _, point in wheelPoints do
		middle += point / 4
	end
	table.sort(wheelPoints, function(a, b)
		return reference:PointToObjectSpace(a).Z < reference:PointToObjectSpace(b).Z
	end)
	local front = (wheelPoints[1] + wheelPoints[2]) / 2
	local right = wheelPoints[2] - wheelPoints[1]
	if reference:VectorToObjectSpace(right).X < 0 then
		right = -right
	end
	local forward = (front - middle).Unit
	reference = CFrame.lookAt(middle, front, right.Unit:Cross(forward).Unit)
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, point in wheelPoints do
		local v = reference:PointToObjectSpace(point)
		low = low:Min(v)
		high = high:Max(v)
	end
	local factor = Vector3.new(7.2 / (high.X - low.X), 3 / radius, 8 / (high.Z - low.Z))
	local model = flatten(body, name, reference, true)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local rotation = part.CFrame.Rotation
			local function axisScale(axis: Vector3): number
				return Vector3.new(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)):Dot(factor)
			end
			part.Size *= Vector3.new(
				axisScale(rotation.XVector),
				axisScale(rotation.YVector),
				axisScale(rotation.ZVector)
			)
			part.CFrame = CFrame.new(part.Position * factor + Vector3.new(0, -1.15, 0)) * rotation
		end
	end
	model:SetAttribute("VisualWheelbase", 8)
	model:SetAttribute("VisualTrack", 7.2)
	-- size/center remain explicit documentation of the former bounding-box targets.
	model:SetAttribute("PreviousBoxSize", size)
	model:SetAttribute("PreviousBoxCenter", center)
	return model
end
local sedan = quarantine:WaitForChild("Sedan (white)_Single") :: Model
local suv = quarantine:WaitForChild("SUV (white)_Single") :: Model
local van = quarantine:WaitForChild("Van (white)_Single") :: Model
local classic = quarantine.Classic_LowPoly:GetChildren()[1] :: Model
local hatch = quarantine.Candidate_Hatch_SokudoYoga:GetChildren()[1] :: Model
vehicle(
	classic,
	classic.Body,
	"VolnaClassicBody",
	Vector3.new(8.4, 4.3, 14.3),
	Vector3.new(0, 1.4, 0)
)
local classicBody = root.VolnaClassicBody :: Model
for _, p in classicBody:GetChildren() do
	if
		p:IsA("BasePart")
		and not p:GetAttribute("CreatorPaint")
		and not p:GetAttribute("CreatorExterior")
		and p.Material ~= Enum.Material.Glass
	then
		local cf = p.CFrame
		local function absolute(v: Vector3): Vector3
			return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
		end
		local half = (
			absolute(cf.XVector) * p.Size.X
			+ absolute(cf.YVector) * p.Size.Y
			+ absolute(cf.ZVector) * p.Size.Z
		) / 2
		if
			math.abs(p.Position.X) + half.X < 3.1
			and p.Position.Y + half.Y < 3.2
			and math.abs(p.Position.Z) + half.Z < 6.4
		then
			p:Destroy()
		end
	end
end
for _, p in classicBody:GetChildren() do
	if
		p:IsA("BasePart")
		and p.Size.Magnitude < 1.8
		and math.abs(p.Position.Z) > 5.8
		and math.abs(p.Position.X) < 1.8
	then
		p:Destroy()
	end
end
local grilleFrame, grilleBounds = classicBody:GetBoundingBox()
local grilleZ = grilleFrame.Z - grilleBounds.Z / 2 - 0.04
local lampHeight, lampCount = 0, 0
for _, p in classicBody:GetChildren() do
	if p:IsA("BasePart") and p:GetAttribute("CreatorLamp") and p.Position.Z < -3 then
		lampHeight += p.Position.Y
		lampCount += 1
	end
end
local grilleY = if lampCount > 0 then lampHeight / lampCount else 0.5
-- Replace the donor's central grille/badge with an unbranded three-bar face.
for i = 0, 3 do
	local p = Instance.new("Part")
	p.Name = "FictionalGrille" .. i
	p.Size = if i == 0 then Vector3.new(3.8, 0.9, 0.15) else Vector3.new(3.5, 0.055, 0.18)
	p.CFrame = CFrame.new(0, grilleY + (if i == 0 then 0 else (i - 2) * 0.23), grilleZ)
	p.Color = if i == 0 then Color3.fromRGB(35, 42, 49) else Color3.fromRGB(153, 163, 172)
	p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = true, true, false, false, false
	p:SetAttribute("CreatorStoreArt", true)
	p.Parent = classicBody
end
vehicle(hatch, hatch.Body, "YantarHatchBody", Vector3.new(8.3, 4.3, 13.2), Vector3.new(0, 1.4, 0))
vehicle(sedan, sedan.Body, "VolnaSedanBody", Vector3.new(8.4, 4.3, 14.8), Vector3.new(0, 1.4, 0))
vehicle(suv, suv.Body, "TaigaSUVBody", Vector3.new(8.8, 5.2, 14.9), Vector3.new(0, 1.9, 0))
vehicle(suv, suv.Body, "TerekCrossoverBody", Vector3.new(8.5, 4.8, 14.2), Vector3.new(0, 1.7, 0))
vehicle(van, van.Body, "KurganVanBody", Vector3.new(8.7, 5.5, 15.1), Vector3.new(0, 2, 0))
local bus = quarantine.Bus_Mesh:GetChildren()[1] :: Model
local busSeat = bus:FindFirstChild("DriveSeat", true) :: VehicleSeat
local busBody = flatten(bus, "ParkedBusBody", busSeat.CFrame, false)
fit(busBody, Vector3.new(10, 8, 31.1), Vector3.new(0, 3.3, 0))
local moped =
	flatten(quarantine.Moped_Pedal, "DeliveryMopedBody", CFrame.Angles(0, math.rad(-135), 0), false)
fit(moped, Vector3.new(2.5, 4.2, 6.6), Vector3.new(0, 0.95, 0.2))
-- Remove only the eight original tyre/rim objects. A height/position filter also
-- deleted the fork, exhaust and frame, leaving disconnected bodywork.
for _, p in moped:GetChildren() do
	if table.find({ "Visual_60", "Visual_61", "Visual_62", "Visual_63", "Visual_173", "Visual_174", "Visual_175", "Visual_176" }, p.Name) then
		p:Destroy()
	end
end
-- Small fit adapters connect the donor's fork/swingarm to our existing wheel hubs.
local function bikeAdapter(label: string, a: Vector3, b: Vector3)
	local p = Instance.new("Part")
	p.Name = label
	p.Size = Vector3.new(0.14, 0.14, (b - a).Magnitude)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
	p.Color = Color3.fromRGB(54, 62, 68)
	p.Material = Enum.Material.Metal
	p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = true, true, false, false, false
	p:SetAttribute("CreatorStoreArt", true)
	p.Parent = moped
end
for _, side in { -1, 1 } do
	bikeAdapter(
		"ForkAdapter",
		Vector3.new(side * 0.22, 0.4, -1.8),
		Vector3.new(side * 0.22, -0.95, -2)
	)
	bikeAdapter(
		"SwingarmAdapter",
		Vector3.new(side * 0.22, -0.25, 1.1),
		Vector3.new(side * 0.22, -0.95, 2)
	)
end

local trainSource = quarantine.Train_Electric:GetChildren()[1]:GetChildren()[1]
local train = flatten(trainSource, "ArrivalTrain", CFrame.Angles(0, math.pi / 2, 0), false)
fit(train, Vector3.new(8.5, 11.5, 31), Vector3.new(0, 5.75, 0))
local kit = quarantine.Official_CityKit :: Folder
for _, key in { "C" } do
	local source = kit.PrefabBuildings[key] :: Model
	local model = flatten(source, "CityBuilding" .. key, source:GetPivot().Rotation, false)
	local _, size = model:GetBoundingBox()
	fit(model, size, Vector3.new(0, size.Y / 2, 0))
end
local dressing = kit["Modular Building Kit"]["Set Dressing"]["Building Set Dressing"]
for _, key in
	{ "HangingMarigolds", "PottedPlant_A", "PottedPlant_B", "Potted_Planter_A", "Potted_Planter_B" }
do
	local source = dressing[key] :: Model
	local model = flatten(source, key, source:GetPivot().Rotation, false)
	local _, size = model:GetBoundingBox()
	fit(model, size, Vector3.new(0, size.Y / 2, 0))
end
local props = quarantine.Official_Props
for key, name in
	{
		MetalBench_01_A = "ParkBench",
		StreetLamp_Small_Var01 = "StreetLamp",
		Bus_Stop_01_A = "BusShelter",
		Garbage_Bin_01 = "GarbageBin",
		Planter_Rectangle_01_A = "StreetPlanter",
		Planter_Square_01_A = "SquarePlanter",
		FireHydrant_01_A = "FireHydrant",
		AC_Unit_01_A = "AirConditioner",
	}
do
	local source = props[key] :: Model
	local model = flatten(source, name, source:GetPivot().Rotation, false)
	local _, size = model:GetBoundingBox()
	fit(model, size, Vector3.new(0, size.Y / 2, 0))
end
local terminal = flatten(
	quarantine.ATM_City,
	"CivicTerminal",
	quarantine.ATM_City:GetPivot().Rotation * CFrame.Angles(0, math.pi, 0),
	false
)
fit(terminal, Vector3.new(2.4, 4.4, 1.4), Vector3.new(0, 2.2, 0))
local desk = flatten(
	quarantine.Desk_Marble,
	"BankReception",
	quarantine.Desk_Marble:GetPivot().Rotation,
	false
)
fit(desk, Vector3.new(9.5, 4.5, 4), Vector3.new(0, 2.25, 0))
for _, p in desk:GetChildren() do
	if p:IsA("BasePart") and p.Color.R > 0.7 and p.Color.G > 0.7 then
		p.Material, p.Color = Enum.Material.Marble, Color3.fromRGB(198, 194, 180)
	end
end
for _, key in { "14", "16" } do
	local source = quarantine.Trees_Yasu.Models_Trees.Models["Tree_" .. key]
	local model = flatten(source, "StreetTree" .. key, source:GetPivot().Rotation, false)
	local _, size = model:GetBoundingBox()
	fit(model, size * (22 / size.Y), Vector3.new(0, 11, 0))
end
local outfitSource = quarantine.NPC_Outfits:GetChildren()[1]
local oldOutfit = root:FindFirstChild("CitizenOutfit")
if oldOutfit then
	oldOutfit:Destroy()
end
local outfit = Instance.new("Folder")
outfit.Name, outfit.Parent = "CitizenOutfit", root
for _, item in outfitSource:GetChildren() do
	if item:IsA("Shirt") or item:IsA("Pants") or item:IsA("Accessory") then
		local copy = item:Clone()
		for _, child in copy:GetDescendants() do
			if
				child:IsA("LuaSourceContainer")
				or child:IsA("JointInstance")
				or child:IsA("Constraint")
			then
				child:Destroy()
			end
		end
		for _, child in copy:GetDescendants() do
			if child:IsA("SpecialMesh") and child.TextureId:find("81504106") then
				child.TextureId = ""
				if child.Parent and child.Parent:IsA("BasePart") then
					child.Parent.Color = Color3.fromRGB(74, 49, 32)
				end
			end
		end
		copy.Parent = outfit
	end
end
for _, name in { "SamaraMVPAsphalt", "SamaraMVPPaving", "SamaraMVPGrass" } do
	local material = game:GetService("MaterialService"):FindFirstChild(name, true)
	if material then
		local old = root:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		-- Prepare privileged properties in Edit; never copy the generator's transient packed cache.
		local copy = Instance.new("MaterialVariant")
		copy.Name, copy.BaseMaterial, copy.MaterialPattern =
			material.Name, material.BaseMaterial, material.MaterialPattern
		copy.ColorMap, copy.NormalMap = material.ColorMap, material.NormalMap
		copy.RoughnessMap, copy.MetalnessMap = material.RoughnessMap, material.MetalnessMap
		copy.StudsPerTile = if name == "SamaraMVPPaving"
			then 6
			elseif name == "SamaraMVPGrass" then 5
			else 12
		copy.Parent = root
	end
end
local sky = quarantine.Sky_Realistic:FindFirstChildWhichIsA("Sky", true)
if sky then
	for _, old in root:GetChildren() do
		if old.Name == "DaySky" then
			old:Destroy()
		end
	end
	local copy = sky:Clone()
	copy.Name, copy.Parent = "DaySky", root
end
return #root:GetChildren()
