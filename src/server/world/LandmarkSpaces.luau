--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Meshes = require(script.Parent.MeshLibrary)
local Brands = require(game:GetService("ReplicatedStorage").Shared.world.Brands)
local Spaces = {}

function Spaces.collisions(entry: any, frame: CFrame, proxy: any)
	if entry.Collision == "Station" then
		proxy("StationGroundCore", Vector3.new(68, 11.8, 44), frame * CFrame.new(4, 6.1, 0))
		for _, edge in
			{
				{ -48, -29, 30, -42 },
				{ 30, -42, 67, -5 },
				{ 67, -5, 49, 39 },
				{ 49, 39, 25, 41.461538 },
				{ -31, 39, -48, -29 },
			}
		do
			local dx, dy = edge[3] - edge[1], edge[4] - edge[2]
			proxy(
				"StationGroundFacade",
				Vector3.new(math.sqrt(dx * dx + dy * dy), 13, 0.7),
				frame
					* CFrame.new((edge[1] + edge[3]) / 2, 6.5, -(edge[2] + edge[4]) / 2)
					* CFrame.Angles(0, math.atan2(dy, dx), 0)
			)
		end
	end

	local boxes = if entry.Collision == "Station"
		then {
			{ 4, 55, 0, 108, 86, 78 },
			{ -78, 14, 8, 47, 28, 41 },
			{ 78, 14, 8, 47, 28, 41 },
			{ 16, 120, 10, 48, 60, 48 },
			{ 0, 0.11, 0, 150, 0.22, 100 },
			{ -3, 0.16, -40, 56, 0.32, 32 },
			{ -31, 5.9, -40, 0.7, 11.6, 32 },
			{ 25, 5.9, -40, 0.7, 11.6, 32 },
			{ -3, 5.9, -24, 56, 11.6, 0.6 },
			{ -19, 5.6, -56.1, 24, 10.3, 0.25 },
			{ 13, 5.6, -56.1, 24, 10.3, 0.25 },
			{ -3, 11.1, -56.1, 8, 1.1, 0.4 },
			{ -22, 1.8, -39, 8, 3.4, 2.6 },
			{ 16, 1.8, -39, 8, 3.4, 2.6 },
			{ -22, 1.8, -48, 8, 3.4, 2.6 },
			{ 16, 1.8, -48, 8, 3.4, 2.6 },
			{ -19, 1.8, -30, 13.4, 3.7, 3.8 },
			{ 13, 1.8, -30, 13.4, 3.7, 3.8 },
		}
		elseif entry.Collision == "Rocket" then {
			{ 0, 6, 14, 60, 12, 39 },
			{ 0, 73, -10, 20, 120, 20 },
			{ -42, 10, 10, 23, 20, 33 },
		}
		else { { 0, 15, 4, 190, 30, 58 }, { 0, 40, 5, 58, 25, 60 } }
	local factor = entry.Scale or Vector3.one
	for i, b in boxes do
		proxy(
			entry.Id .. "Proxy" .. i,
			Vector3.new(b[4], b[5], b[6]) * factor,
			frame * CFrame.new(Vector3.new(b[1], b[2], b[3]) * factor)
		)
	end
end

function Spaces.stationInterior(parent: Model, frame: CFrame, part: any)
	-- The mesh's closed double doors obscured the actual eight-stud lobby opening.
	for _, v in parent:GetDescendants() do
		if v:IsA("MeshPart") and (v.Name:lower():find("door")) then
			v.Transparency, v.CanCollide, v.CanQuery = 1, false, false
		end
	end
	local function board(
		name: string,
		value: string,
		position: Vector3,
		size: Vector2,
		color: Color3
	)
		local p = part(
			name,
			Vector3.new(size.X, size.Y, 0.08),
			frame * CFrame.new(position),
			color,
			nil,
			false
		)
		p.Parent = parent
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.LightInfluence, gui.Parent =
			Enum.NormalId.Front, size * 55, 0.3, p
		local text = Instance.new("TextLabel")
		text.Size, text.BackgroundTransparency, text.Font =
			UDim2.fromScale(1, 1), 1, Enum.Font.GothamBold
		text.Text, text.TextColor3, text.TextScaled, text.TextWrapped, text.Parent =
			value, Color3.fromRGB(241, 235, 216), true, true, gui
	end
	board(
		"StationDoorMarker",
		L10n.source("Text.fd4126ba8141"),
		Vector3.new(-3, 11.8, -56.85),
		Vector2.new(7, 2),
		Color3.fromRGB(42, 61, 67)
	)
	board(
		"StationWelcome",
		L10n.source("Text.0041a1feffbb"),
		Vector3.new(-3, 10.5, -56.85),
		Vector2.new(39, 1.6),
		Color3.fromRGB(42, 61, 67)
	)
	board(
		"StationInformation",
		L10n.source("Text.cd46ebe06baf"),
		Vector3.new(-3, 8.5, -25.05),
		Vector2.new(27, 2.6),
		Color3.fromRGB(31, 45, 50)
	)
	for _, x in { -19, 13 } do
		board(
			"TicketDeskSign",
			L10n.source("Text.f36ba358c74a"),
			Vector3.new(x, 5.3, -26),
			Vector2.new(12, 1.1),
			Color3.fromRGB(49, 78, 85)
		)
	end
	for _, x in { -20, 14 } do
		local anchor = part(
			"StationLobbyFill",
			Vector3.new(0.1, 0.1, 0.1),
			frame * CFrame.new(x, 10.7, -40),
			Color3.new(1, 1, 1),
			nil,
			false
		)
		anchor.Transparency, anchor.Parent = 1, parent
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows, light.Parent =
			Color3.fromRGB(248, 240, 218), 0.65, 27, false, anchor
	end
	parent:SetAttribute("AccessibleInterior", "StationLobby")
end

function Spaces.bankInterior(parent: Model, frame: CFrame, part: any)
	-- Replace the closed residential ground floor with an authored walkable bank.
	for _, v in parent:GetDescendants() do
		if v:IsA("BasePart") then
			v.Transparency, v.CanCollide, v.CanQuery = 1, false, false
		end
	end
	local cream, blue = Color3.fromHex("FFFCF3"), Color3.fromHex("2F6BFF")
	local function box(name: string, size: Vector3, at: Vector3, color: Color3)
		local p = part("Bank" .. name, size, frame * CFrame.new(at), color, nil, true)
		p.Parent = parent
		return p
	end
	box("Floor", Vector3.new(62, 0.22, 28), Vector3.new(0, 0.11, 0), cream)
	box("Back", Vector3.new(62, 11, 0.6), Vector3.new(0, 5.5, 14), cream)
	for _, s in { -1, 1 } do
		box("Side", Vector3.new(0.6, 11, 28), Vector3.new(s * 31, 5.5, 0), cream)
		box("Front", Vector3.new(27, 11, 0.6), Vector3.new(s * 17.5, 5.5, -14), cream)
		box("DoorPost", Vector3.new(0.3, 8, 0.5), Vector3.new(s * 4.2, 4, -14.4), blue)
	end
	box("Lintel", Vector3.new(8, 3, 0.6), Vector3.new(0, 9.5, -14), blue)
	box("Upper", Vector3.new(62, 25, 28), Vector3.new(0, 24, 0), Color3.fromHex("C6D7E9"))
	local sign = box("Sign", Vector3.new(22, 2, 0.15), Vector3.new(0, 10, -14.5), blue)
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.Parent = sign
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Text = L10n.source("Text.6758d99dc5ff")
	t.TextScaled = true
	t.TextColor3 = cream
	t.FontFace = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
	t.Parent = g
	local light = Instance.new("PointLight")
	light.Range = 40
	light.Brightness = 1
	light.Parent = sign
	parent:SetAttribute("AccessibleInterior", "BankLobby")
end

function Spaces.brandSign(id: string, frame: CFrame, width: number, part: any)
	require(script.Parent.CommercialIdentity).create(id, frame, width, part)
end

function Spaces.shopfronts(_parent: Model, entry: any, frame: CFrame, part: any, _label: any)
	if not entry.Shops then
		return
	end
	part(
		"ShopForecourt",
		Vector3.new(entry.W + 2, 0.14, 14),
		frame * CFrame.new(0, 0.08, -entry.D / 2 - 7),
		Color3.fromRGB(191, 184, 164),
		Enum.Material.Concrete
	)
	for _, shop in entry.Shops do
		local f = frame * CFrame.new(shop.X, 0, -entry.D / 2 - 0.7)
		local brand = Brands[shop.Brand]
		Spaces.brandSign(shop.Brand, f * CFrame.new(0, 8.8, -0.4), shop.Width, part)
		part(
			"ShopAwning",
			Vector3.new(shop.Width + 0.5, 0.25, 3.8),
			f * CFrame.new(0, 7, -1),
			brand.Color,
			nil,
			false
		)
		for _, side in { -1, 1 } do
			part(
				"StorefrontFrame",
				Vector3.new(0.25, 6.6, 0.4),
				f * CFrame.new(side * shop.Width / 2, 3.4, 0),
				Color3.fromRGB(205, 211, 202),
				Enum.Material.Metal,
				false
			)
		end
		local glass = part(
			"ShopWindow",
			Vector3.new(shop.Width - 1, 5.7, 0.08),
			f * CFrame.new(0, 3.5, -0.15),
			Color3.fromRGB(85, 122, 132),
			Enum.Material.Glass,
			false
		)
		glass.Transparency = 0.2
		part(
			"ShopDoor",
			Vector3.new(3.4, 6.2, 0.18),
			f * CFrame.new(shop.Width / 3, 3.1, -0.3),
			Color3.fromRGB(45, 61, 63),
			Enum.Material.Metal,
			false
		)
		part(
			"ShopDoorHandle",
			Vector3.new(0.09, 1.1, 0.12),
			f * CFrame.new(shop.Width / 3 - 1, 3.3, -0.43),
			Color3.fromRGB(205, 211, 202),
			Enum.Material.Metal,
			false
		)
		if shop.Pickup then
			part(
				"PizzaPickupCounter",
				Vector3.new(8, 3, 2.2),
				f * CFrame.new(-7, 1.5, -1.4),
				brand.Color,
				nil,
				false
			)
			part(
				"PickupCounterTop",
				Vector3.new(8.5, 0.18, 2.6),
				f * CFrame.new(-7, 3.1, -1.4),
				Color3.fromRGB(229, 220, 199),
				nil,
				false
			)
			for i = 1, 3 do
				part(
					"DeliveryParcel",
					Vector3.new(1.6, 0.3, 1.6),
					f * CFrame.new(-9 + i * 1.3, 3.35, -1.4),
					Color3.fromRGB(197, 164, 115),
					nil,
					false
				)
			end
		end
	end
end

function Spaces.create(parent: Model, map: any, part: any, label: any, strip: any)
	local stone, paving, green =
		Color3.fromRGB(145, 147, 136), Color3.fromRGB(201, 191, 170), Color3.fromRGB(114, 139, 89)
	local function tree(x: number, z: number, scale: number?)
		Meshes.place("LindenTree", parent, CFrame.new(x, 0, z), scale or 0.9)
	end
	local function bench(x: number, z: number, yaw: number?)
		Meshes.place(
			"CourtyardSet",
			parent,
			CFrame.new(x, 0.2, z) * CFrame.Angles(0, math.rad(yaw or 0), 0),
			0.75
		)
	end
	local function lamp(x: number, z: number)
		Meshes.place("StreetLantern", parent, CFrame.new(x, 0, z), 0.85)
	end
	local function bed(x: number, z: number, w: number, d: number)
		part(
			"FlowerBedRim",
			Vector3.new(w, 0.45, d),
			CFrame.new(x, 0.225, z),
			stone,
			Enum.Material.Concrete
		)
		part(
			"FlowerBedSoil",
			Vector3.new(w - 0.6, 0.1, d - 0.6),
			CFrame.new(x, 0.5, z),
			Color3.fromRGB(82, 86, 61),
			Enum.Material.Ground,
			false
		)
		for _, dx in { -w * 0.3, 0, w * 0.3 } do
			Meshes.place("BushCluster", parent, CFrame.new(x + dx, 0.5, z), 0.45)
			part(
				"FlowerPatch",
				Vector3.new(1.5, 0.12, 1.6),
				CFrame.new(x + dx, 1, z),
				Color3.fromRGB(190, 112, 105),
				Enum.Material.Grass,
				false
			)
		end
	end
	-- Safe arrival axis: the traffic loop stays east of this pedestrian square.
	part(
		"StationForecourt",
		Vector3.new(140, 0.22, 50),
		CFrame.new(-35, 0.11, 330),
		paving,
		Enum.Material.Pavement
	)
	part(
		"StationEntryWalk",
		Vector3.new(59, 0.21, 59),
		CFrame.new(-3, 0.105, 362),
		paving,
		Enum.Material.Pavement
	)
	strip(
		"FirstJobWalk",
		Vector2.new(-35, 315),
		Vector2.new(-145, 326),
		8,
		0.18,
		paving,
		Enum.Material.Concrete
	)
	for x = -102, 30, 4 do
		part(
			"ArrivalBollard",
			Vector3.new(0.45, 2.3, 0.45),
			CFrame.new(x, 1.15, 304),
			stone,
			Enum.Material.Metal
		)
	end
	for _, x in { -94, 27 } do
		bed(x, 336, 14, 9)
		bench(x, 318, 90)
		lamp(x, 348)
	end
	label("FirstJobsLabel", L10n.source("Text.80f1ba3f0080"), CFrame.new(-72, 3, 316), 16)
	label("ArrivalLabel", L10n.source("Text.dd4b64dfe78e"), CFrame.new(-20, 3, 303), 17)
	-- Static railway suggestion behind the station, no train simulation.
	part(
		"RailBallast",
		Vector3.new(360, 0.18, 25),
		CFrame.new(0, 0.09, 492),
		Color3.fromRGB(101, 104, 98),
		Enum.Material.Pebble
	)
	for _, z in { 484, 498 } do
		for _, dz in { -1.5, 1.5 } do
			part(
				"Rail",
				Vector3.new(360, 0.25, 0.18),
				CFrame.new(0, 0.25, z + dz),
				stone,
				Enum.Material.Metal,
				false
			)
		end
		for x = -176, 176, 7 do
			part(
				"RailSleeper",
				Vector3.new(0.7, 0.2, 5),
				CFrame.new(x, 0.15, z),
				Color3.fromRGB(91, 79, 67),
				Enum.Material.Wood,
				false
			)
		end
	end
	-- Four green corners around a broad central opera axis.
	part(
		"KuibyshevSquare",
		Vector3.new(168, 0.2, 150),
		CFrame.new(-270, 0.1, -135),
		paving,
		Enum.Material.Pavement
	)
	for _, dx in { -54, 54 } do
		for _, dz in { -47, 47 } do
			local x, z = -270 + dx, -135 + dz
			part(
				"SquareGarden",
				Vector3.new(51, 0.22, 43),
				CFrame.new(x, 0.22, z),
				green,
				Enum.Material.Grass,
				false
			)
			strip(
				"SquareGardenWalk",
				Vector2.new(x - 23, z),
				Vector2.new(x + 23, z),
				5,
				0.25,
				paving
			)
			for _, side in { -1, 1 } do
				tree(x + side * 15, z + 11, 0.95)
				tree(x + side * 15, z - 11, 0.8)
			end
			bench(x, z - 2, if dz > 0 then 0 else 180)
			lamp(x + 24, z)
		end
	end
	bed(-270, -86, 36, 10)
	label("SquareLabel", L10n.source("Text.be53e0dbd657"), CFrame.new(-270, 3, -64), 16)
	-- The rocket plaza is public space, its shaft/engines are purely decorative.
	part(
		"CosmosPlaza",
		Vector3.new(130, 0.2, 116),
		CFrame.new(305, 0.1, -245),
		paving,
		Enum.Material.Pavement
	)
	strip("MuseumWalk", Vector2.new(40, -190), Vector2.new(305, -190), 7, 0.18, paving)
	for _, x in { 245, 365 } do
		for _, z in { -285, -204 } do
			tree(x, z)
			lamp(x + 5, z)
		end
		bench(x, -245, 90)
	end
	label(
		"CosmosLabel",
		L10n.source("Text.3e692b9b1cef"),
		CFrame.new(305, 3, -192) * CFrame.Angles(0, math.pi, 0),
		20
	)
	-- A consistent pedestrian street: shop terraces and lighting sit outside the clear axis.
	for _, z in { -275, -195, -110, 45, 125, 205 } do
		for _, x in { -96, -64 } do
			lamp(x, z + 31)
		end
		tree(-95, z - 28, 0.65)
		bench(-64, z - 27, 90)
	end
	for _, stop in map.BusStops do
		local f = CFrame.new(stop.X, 0, stop.Z) * CFrame.Angles(0, math.rad(stop.Yaw), 0)
		Meshes.place("BusShelter", parent, f, 0.9)
		label(
			"BusStopLabel",
			L10n.source("Text.1207fc1be438") .. stop.Title,
			f * CFrame.new(0, 7.9, -4.6),
			12
		)
	end
	-- Physical access at the market forecourt; decorations stay away from drive aisles.
	for _, p in
		{ { -464, 166 }, { -360, 166 }, { 275, 100 }, { 434, 100 }, { 130, 105 }, { 260, 105 } }
	do
		lamp(p[1], p[2])
	end
	for _, p in { { -464, 211 }, { -359, 211 }, { 281, 190 }, { 430, 190 } } do
		bed(p[1], p[2], 8, 12)
	end
	-- Workshop service yard and small garages fill the functional rear plot.
	part(
		"FactoryServiceYard",
		Vector3.new(94, 0.18, 66),
		CFrame.new(-445, 0.09, 421),
		Color3.fromRGB(118, 124, 116),
		Enum.Material.Concrete
	)
	for i = 1, 3 do
		part(
			"WorkshopCrate",
			Vector3.new(5, 4, 5),
			CFrame.new(-479, 2, 395 + i * 7),
			Color3.fromRGB(139, 116, 82),
			Enum.Material.Wood
		)
	end
end
return Spaces
