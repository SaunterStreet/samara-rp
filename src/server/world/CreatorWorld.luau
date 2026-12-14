--!strict
-- MVP art placement. Existing collision proxies, entrances and service prompts stay authoritative.
local Lighting = game:GetService("Lighting")
local Collection = game:GetService("CollectionService")
local Meshes = require(script.Parent.MeshLibrary)
local Map = require(game.ReplicatedStorage.Shared.world.DistrictMap)
local World = {}
function World.create(city: Model)
	local templates = game.ServerStorage:WaitForChild("CreatorStoreTemplates")
	for _, item in templates:GetChildren() do
		if item:IsA("MaterialVariant") and not game.MaterialService:FindFirstChild(item.Name) then
			item:Clone().Parent = game.MaterialService
		end
	end
	local materials = {
		[Enum.Material.Asphalt] = "SamaraMVPAsphalt",
		[Enum.Material.Pavement] = "SamaraMVPPaving",
		[Enum.Material.Grass] = "SamaraMVPGrass",
	}
	for _, p in city:GetDescendants() do
		if
			p:IsA("BasePart")
			and materials[p.Material]
			and game.MaterialService:FindFirstChild(materials[p.Material])
		then
			p.MaterialVariant = materials[p.Material]
			p.Color = Color3.new(1, 1, 1)
		end
	end
	Lighting.ClockTime, Lighting.Brightness = 15.1, 2
	Lighting.Ambient, Lighting.OutdoorAmbient =
		Color3.fromRGB(74, 84, 105), Color3.fromRGB(135, 148, 166)
	Lighting.ExposureCompensation = -0.4
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density, atmosphere.Haze, atmosphere.Glare = 0.25, 1.2, 0.12
		atmosphere.Color, atmosphere.Decay =
			Color3.fromRGB(204, 224, 245), Color3.fromRGB(226, 201, 173)
	end
	local grade = Lighting:FindFirstChild("SamaraDaylight")
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.Contrast, grade.Saturation, grade.TintColor = 0.08, 0.1, Color3.fromRGB(255, 250, 242)
	end
	local sky = templates:FindFirstChild("DaySky")
	if sky then
		for _, old in Lighting:GetChildren() do
			if old:IsA("Sky") then
				old:Destroy()
			end
		end
		sky:Clone().Parent = Lighting
	end
	local bloom = Instance.new("BloomEffect")
	bloom.Name, bloom.Intensity, bloom.Size, bloom.Threshold, bloom.Parent =
		"SamaraBloom", 0.05, 18, 2.5, Lighting
	local rays = Instance.new("SunRaysEffect")
	rays.Name, rays.Intensity, rays.Spread, rays.Parent = "SamaraSunRays", 0.025, 0.75, Lighting
	local root = Instance.new("Folder")
	root.Name, root.Parent = "CreatorStoreMVP", city
	local function place(
		name: string,
		position: Vector3,
		scale: (number | Vector3)?,
		yaw: number?
	): Model
		return Meshes.place(
			name,
			root,
			CFrame.new(position) * CFrame.Angles(0, math.rad(yaw or 0), 0),
			scale
		)
	end
	-- Only closed neighbours: service buildings, traversable residential entrances,
	-- delivery shop entrances and every existing collision proxy remain intact.
	local replacements = {
		StationHouse = "CityStalinka",
		PizzaHouse = "CityBuildingE",
		["FactoryHomes-1-1"] = "CityPanelBlock",
		["FactoryHomes-11"] = "CityKhrushchevka",
		["RailHomes-11"] = "CityBuildingB",
		RailHomes11 = "CityPanelBlock",
		["HistoricCourt-1-1"] = "CityMerchant",
		["HistoricCourt-11"] = "CityBuildingC",
		HistoricCourt11 = "CityCornerShop",
		["Leningrad-1_5"] = "CityBuildingB",
		Leningrad1_5 = "CityBuildingC",
		["Leningrad-1_4"] = "CityMerchant",
		["Leningrad-1_2"] = "CityBuildingE",
		Leningrad1_2 = "CityKhrushchevka",
		["Leningrad-1_1"] = "CityPanelBlock",
		Leningrad1_1 = "CityMerchant",
	}
	for index, entry in Map.Buildings do
		local name = replacements[entry.Id]
		local old = city:FindFirstChild(entry.Id)
		if name and old and old:IsA("Model") then
			local source = templates:FindFirstChild(name) :: Model
			local _, size = source:GetBoundingBox()
			for _, p in old:GetDescendants() do
				if p:IsA("BasePart") and not p:GetAttribute("CollisionProxy") then
					p.Transparency = 1
				elseif p:IsA("SurfaceGui") then
					p.Enabled = false
				end
			end
			local building = place(
				name,
				Vector3.new(entry.X, 0.22, entry.Z),
				Vector3.new(entry.W / size.X, entry.H / size.Y, entry.D / size.Z),
				entry.Yaw or 0
			)
			building.Name = "Neighbour_" .. entry.Id
			building:SetAttribute("ReplacesBuilding", entry.Id)
			local colors = {
				Color3.fromRGB(220, 202, 172),
				Color3.fromRGB(166, 191, 174),
				Color3.fromRGB(206, 166, 150),
				Color3.fromRGB(176, 190, 207),
			}
			for partIndex, p in building:GetChildren() do
				if p:IsA("BasePart") then
					if p.Material == Enum.Material.Glass and partIndex % 3 == 0 then
						Collection:AddTag(p, "SamaraArtWindow")
					elseif
						p.Material == Enum.Material.Concrete
						or p.Material == Enum.Material.Plaster
					then
						p.Color = p.Color:Lerp(colors[index % #colors + 1], 0.45)
					end
				end
			end
		end
	end
	require(script.Parent.StationArt).create(city)
	require(script.Parent.DistantLandscape).create(city)

	for _, p in
		{
			Vector3.new(-36, 0.3, 341),
			Vector3.new(31, 0.3, 341),
			Vector3.new(-20, 0.3, 377),
			Vector3.new(18, 0.3, 377),
			Vector3.new(-27, 0.3, 114),
			Vector3.new(-27, 0.3, 145),
			Vector3.new(168, 0.3, 113),
			Vector3.new(225, 0.3, 113),
			Vector3.new(418, 0.3, 384),
			Vector3.new(459, 0.3, 384),
		}
	do
		place("Potted_Planter_A", p, 0.7)
	end
	for _, row in
		{
			{ -30, 338, 90 },
			{ 28, 338, -90 },
			{ -20, 391, 90 },
			{ 18, 391, -90 },
			{ -27, 137, 90 },
			{ 221, 118, 90 },
			{ -133, 334, 180 },
		}
	do
		place("ParkBench", Vector3.new(row[1], 0.3, row[2]), 0.7, row[3])
	end
	for _, p in
		{
			Vector3.new(-26, 0.3, 335),
			Vector3.new(29, 0.3, 335),
			Vector3.new(-29, 0.3, 143),
			Vector3.new(233, 0.3, 116),
		}
	do
		place("GarbageBin", p, 0.16)
	end
	for _, row in
		{ { -22, 356 }, { 24, 356 }, { -67, 198 }, { -67, 151 }, { 176, 104 }, { 236, 104 } }
	do
		local lamp = place("StreetLamp", Vector3.new(row[1], 0.3, row[2]), 0.6)
		local anchor = Instance.new("Part")
		anchor.Name, anchor.Size, anchor.CFrame =
			"LocalLamp", Vector3.one * 0.1, CFrame.new(row[1], 3, row[2])
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency =
			true, false, false, false, 1
		anchor.Parent = lamp
		Collection:AddTag(anchor, "SamaraArtLamp")
	end
	for _, p in
		{
			Vector3.new(-3, 9, 383),
			Vector3.new(-3, 9, 397),
			Vector3.new(-38, 9, 118),
			Vector3.new(-38, 9, 140),
		}
	do
		local anchor = Instance.new("Part")
		anchor.Name, anchor.Size, anchor.CFrame = "InteriorFill", Vector3.one * 0.1, CFrame.new(p)
		anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.Transparency =
			true, false, false, false, 1
		anchor:SetAttribute("IndoorLight", true)
		anchor.Parent = root
		Collection:AddTag(anchor, "SamaraArtLamp")
	end
	for _, row in
		{ { -45, 356 }, { 45, 356 }, { -64, 151 }, { -64, 197 }, { -180, 337 }, { 248, 91 } }
	do
		place("StreetPlanter", Vector3.new(row[1], 0.3, row[2]), 0.45)
	end
	place("AirConditioner", Vector3.new(-24, 8, 145), 0.6)
	place("FireHydrant", Vector3.new(242, 0.3, 97), 0.65)
	for index, row in
		{
			{ -58, 363 },
			{ 57, 342 },
			{ 65, 365 },
			{ -155, 500 },
			{ -158, 530 },
			{ -153, 550 },
			{ -63, 102 },
			{ -63, 152 },
			{ 399, 377 },
			{ 483, 379 },
			{ 145, 122 },
			{ 239, 121 },
			{ 288, 135 },
		}
	do
		place(
			if index % 3 == 0 then "StreetTree16" else "StreetTree14",
			Vector3.new(row[1], 0.25, row[2]),
			1,
			index * 47
		)
	end
	local previews = Instance.new("Folder")
	previews.Name, previews.Parent = "ArtVisuals", game.ReplicatedStorage
	local train = Instance.new("Model")
	train.Name, train.Parent = "ArrivalTrain", previews
	for carriage = 0, 2 do
		Meshes.place("ArrivalTrain", train, CFrame.new(0, 0, carriage * 32))
	end
	train.WorldPivot = CFrame.identity
end
function World.services(civic: Model)
	local function shell(part: BasePart)
		part.Transparency = 1
		Meshes.place(
			"CivicTerminal",
			civic,
			CFrame.new(part.Position - Vector3.new(0, part.Size.Y / 2, 0))
				* CFrame.Angles(0, math.pi, 0)
		)
	end
	for _, serviceName in { "BankService", "StreetATM" } do
		local service = civic:FindFirstChild(serviceName)
		if service then
			local cabinet = service:FindFirstChild(
				if serviceName == "BankService" then "QueueTerminal" else "ATMBody"
			)
			if cabinet and cabinet:IsA("BasePart") then
				shell(cabinet)
			end
		end
	end
	local bank = civic:FindFirstChild("BankService")
	if bank then
		for _, name in { "Counter", "CounterTop" } do
			local p = bank:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Transparency = 1
			end
		end
		Meshes.place(
			"BankReception",
			civic,
			CFrame.new(-34, 0.35, 133) * CFrame.Angles(0, -math.pi / 2, 0)
		)
	end
	local passport = civic:FindFirstChild("PassportStudio")
	if passport then
		for _, p in passport:GetChildren() do
			if p:IsA("BasePart") and p:IsA("MeshPart") then
				p.Color = Color3.fromRGB(88, 110, 129)
			end
		end
	end
end
return World
