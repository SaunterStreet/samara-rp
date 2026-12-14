--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Original shop identities. One typography primitive, deliberately different
-- physical compositions; no real-chain logos, glyph textures or uploaded assets.
local Brands = require(game:GetService("ReplicatedStorage").Shared.world.Brands)
local Identity = {}
local INK = Color3.fromRGB(29, 43, 49)
local PAPER = Color3.fromRGB(246, 239, 219)
local PPS = 64

function Identity.text(
	part: BasePart,
	value: string,
	color: Color3,
	font: Enum.Font?,
	padding: number?
): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Typography"
	gui.Face, gui.LightInfluence, gui.MaxDistance = Enum.NormalId.Front, 0.15, 260
	-- FixedSize must have exactly the same aspect ratio as the physical face.
	local density = math.min(PPS, 2048 / part.Size.X)
	gui.CanvasSize = Vector2.new(part.Size.X * density, part.Size.Y * density)
	local text = Instance.new("TextLabel")
	local inset = padding or 0.06
	text.Name, text.BackgroundTransparency = "Lettering", 1
	text.Position, text.Size = UDim2.fromScale(inset, 0.08), UDim2.fromScale(1 - 2 * inset, 0.84)
	text.Text, text.TextColor3, text.Font = value, color, font or Enum.Font.GothamBold
	text.TextWrapped, text.TextScaled = true, true
	text.Parent, gui.Parent = gui, part
	part:SetAttribute("TypographyAspect", part.Size.X / part.Size.Y)
	return gui
end

function Identity.poster(id: string, frame: CFrame, part: any)
	local copy = {
		Pizza = {
			L10n.source("Text.5462ded9d89f"),
			L10n.source("Text.973f14226369"),
			L10n.source("Text.3e1a3eb1ea70"),
		},
		Market = {
			L10n.source("Text.0f69b880c67b"),
			L10n.source("Text.d9cf0b041f03"),
			L10n.source("Text.7e5d2aef5076"),
		},
		Magnolia = {
			L10n.source("Text.1baad1ed437d"),
			L10n.source("Text.c9127da4f872"),
			L10n.source("Text.0c9a9c1b3e45"),
		},
		Burger = {
			L10n.source("Text.11c6e337f0c4"),
			L10n.source("Text.a593201cf788"),
			L10n.source("Text.d8247eedaa90"),
		},
		Electronics = {
			L10n.source("Text.2a7730f1c6d9"),
			L10n.source("Text.65fddf9bd03d"),
			L10n.source("Text.3c03c082e568"),
		},
		Bank = {
			L10n.source("Text.c6a66c7f5418"),
			L10n.source("Text.e9df6955b620"),
			L10n.source("Text.8cb9078268a0"),
		},
		Pharmacy = {
			L10n.source("Text.e75abaf5d0a3"),
			L10n.source("Text.b1975032320d"),
			"09:00—21:00",
		},
		Bakery = {
			L10n.source("Text.f8e6126b353f"),
			L10n.source("Text.734ce96dc49f"),
			L10n.source("Text.2a8e1574ef77"),
		},
		Auto = {
			L10n.source("Text.4660f5e0d290"),
			L10n.source("Text.8b8995262c45"),
			L10n.source("Text.695cd01d7630"),
		},
		Factory = {
			L10n.source("Text.880bdac4d732"),
			L10n.source("Text.b40dd2fa235d"),
			L10n.source("Text.2221d834aa04"),
		},
		School = {
			L10n.source("Text.d0d0fb603346"),
			L10n.source("Text.2f17a25f46c8"),
			L10n.source("Text.05be39da4cf2"),
		},
	}
	local message = copy[id]
	if not message then
		return
	end
	local board = part("WindowPoster_" .. id, Vector3.new(3, 4.2, 0.04), frame, PAPER, nil, false)
	board:SetAttribute("BrandId", id)
	local gui = Identity.text(board, "", INK)
	gui.Lettering:Destroy()
	local function label(value: string, y: number, h: number, color: Color3)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency, t.Position, t.Size =
			1, UDim2.fromScale(0.08, y), UDim2.fromScale(0.84, h)
		t.Text, t.Font, t.TextColor3 = value, Enum.Font.GothamBold, color
		t.TextWrapped, t.TextScaled, t.Parent = true, true, gui
	end
	label(message[1], 0.05, 0.17, Brands[id].Color)
	label(message[2], 0.23, 0.12, INK)
	label(message[3], 0.83, 0.1, INK)
	local function rectangle(
		x: number,
		y: number,
		w: number,
		h: number,
		color: Color3,
		radius: number?
	)
		local f = Instance.new("Frame")
		f.BorderSizePixel, f.Position, f.Size, f.BackgroundColor3 =
			0, UDim2.fromScale(x, y), UDim2.fromScale(w, h), color
		f.Parent = gui
		if radius then
			local c = Instance.new("UICorner")
			c.CornerRadius, c.Parent = UDim.new(radius, 0), f
		end
	end
	if id == "Pizza" then
		rectangle(0.2, 0.4, 0.6, 0.36, Brands[id].Color, 1)
		for _, p in { { 0.32, 0.48 }, { 0.55, 0.5 }, { 0.44, 0.64 } } do
			rectangle(p[1], p[2], 0.1, 0.07, PAPER, 1)
		end
	elseif id == "Electronics" then
		rectangle(0.17, 0.43, 0.66, 0.26, INK, 0.06)
		rectangle(0.22, 0.47, 0.56, 0.17, Brands[id].Color)
		rectangle(0.46, 0.69, 0.08, 0.06, INK)
		rectangle(0.34, 0.75, 0.32, 0.025, INK)
	elseif id == "Burger" then
		for i, color in { Brands[id].Color, Color3.fromRGB(204, 166, 65), INK, Brands[id].Color } do
			rectangle(0.23, 0.38 + i * 0.08, 0.54, 0.06, color, 0.12)
		end
	elseif id == "Bank" then
		for i = 1, 3 do
			rectangle(0.12 + i * 0.15, 0.44, 0.07, 0.26, Brands[id].Color)
		end
		rectangle(0.18, 0.68, 0.64, 0.035, Brands[id].Color)
	elseif id == "Auto" then
		rectangle(0.17, 0.57, 0.66, 0.13, Brands[id].Color, 0.04)
		rectangle(0.32, 0.47, 0.34, 0.14, Brands[id].Color, 0.04)
		for _, x in { 0.26, 0.64 } do
			rectangle(x, 0.66, 0.11, 0.08, INK, 1)
		end
	elseif id == "Factory" then
		for _, xy in { { 0.19, 0.59 }, { 0.51, 0.59 }, { 0.35, 0.4 } } do
			rectangle(xy[1], xy[2], 0.28, 0.18, Color3.fromRGB(180, 145, 98))
			rectangle(xy[1] + 0.12, xy[2], 0.04, 0.18, PAPER)
		end
	elseif id == "School" then
		rectangle(0.17, 0.43, 0.66, 0.3, Brands[id].Color)
		rectangle(0.49, 0.43, 0.02, 0.3, PAPER)
		for _, x in { 0.22, 0.55 } do
			for _, y in { 0.49, 0.55, 0.61 } do
				rectangle(x, y, 0.22, 0.02, PAPER)
			end
		end
	elseif id == "Pharmacy" then
		rectangle(0.42, 0.4, 0.16, 0.36, Brands[id].Color)
		rectangle(0.25, 0.52, 0.5, 0.12, Brands[id].Color)
	elseif id == "Bakery" then
		rectangle(0.17, 0.48, 0.66, 0.24, Color3.fromRGB(190, 142, 74), 0.2)
		for _, x in { 0.32, 0.47, 0.62 } do
			rectangle(x, 0.5, 0.035, 0.13, PAPER, 0.1)
		end
	else
		rectangle(0.28, 0.46, 0.44, 0.3, Brands[id].Color, 0.04)
		rectangle(0.38, 0.39, 0.24, 0.04, INK)
		rectangle(0.36, 0.41, 0.04, 0.12, INK)
		rectangle(0.6, 0.41, 0.04, 0.12, INK)
	end
end

function Identity.create(id: string, frame: CFrame, width: number, part: any)
	local brand = Brands[id]
	local function slab(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		color: Color3,
		material: Enum.Material?
	): Part
		local object = part(
			"Brand_" .. id .. "_" .. name,
			Vector3.new(w, h, d),
			frame * CFrame.new(x, y, z),
			color,
			material or Enum.Material.SmoothPlastic,
			false
		)
		object:SetAttribute("BrandId", id)
		object:SetAttribute("IdentityStyle", id)
		return object
	end
	local function letters(
		name: string,
		value: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		color: Color3,
		font: Enum.Font?
	)
		local plane = slab(name, x, y, z, w, h, 0.025, PAPER)
		plane.Transparency = 1
		Identity.text(plane, value, color, font)
	end
	local w = math.max(width, 10)
	local posterX = if id == "Bank"
			or id == "Pharmacy"
			or id == "Auto"
			or id == "School"
		then 0
		elseif id == "Factory" then 17
		else w * 0.3
	Identity.poster(
		id,
		frame * CFrame.new(posterX, if id == "Factory" then -7 else -4.2, -0.4),
		part
	)
	if id == "Pizza" or id == "Courier" then
		-- Warm enamel nameplate, offset oven seal and a separate narrow service line.
		slab("Enamel", 0, 0.25, 0, w, 2.8, 0.32, PAPER)
		slab("TerracottaEdge", 0, -1.15, -0.04, w + 0.15, 0.16, 0.4, brand.Color)
		local seal = slab("OvenSeal", -w / 2 + 1.6, 0.25, -0.24, 2.25, 2.25, 0.2, brand.Color)
		Identity.text(seal, L10n.source("Text.a4af3e9a60e8"), PAPER, Enum.Font.GothamBlack, 0.12)
		letters("Name", brand.Name, 1.2, 0.65, -0.25, w - 5, 1.6, INK)
		letters(
			"Service",
			L10n.source("Text.6a2f87e3960d"),
			1.2,
			-0.55,
			-0.25,
			w - 5,
			0.55,
			brand.Color
		)
	elseif id == "Market" then
		-- Grocery: tall number tile + raised wordmark on a pale fascia, not a long banner.
		slab("PaleFascia", 0, 0, 0, w, 3.15, 0.28, Color3.fromRGB(237, 234, 215))
		local tile = slab("NumberTile", -w / 2 + 1.8, 0, -0.25, 2.8, 2.8, 0.24, brand.Color)
		Identity.text(tile, "6", PAPER, Enum.Font.SourceSansBold, 0.1)
		letters(
			"Name",
			brand.Name,
			1.5,
			0.4,
			-0.3,
			w - 6,
			1.85,
			brand.Color,
			Enum.Font.SourceSansBold
		)
		letters("Category", L10n.source("Text.7e5d2aef5076"), 1.5, -0.85, -0.3, w - 6, 0.55, INK)
	elseif id == "Magnolia" then
		-- Supermarket: freestanding light letters over a deep plum fascia and thin gold rule.
		slab("PlumCassette", 0, 0, 0, w, 3.5, 0.5, brand.Color)
		letters("Name", brand.Name, 0, 0.5, -0.3, w - 2, 1.9, PAPER, Enum.Font.GothamMedium)
		letters(
			"Category",
			L10n.source("Text.0c9a9c1b3e45"),
			0,
			-0.9,
			-0.3,
			w - 2,
			0.6,
			Color3.fromRGB(237, 194, 111)
		)
		slab("GoldRule", 0, -1.67, -0.3, w - 1, 0.08, 0.1, Color3.fromRGB(237, 194, 111))
	elseif id == "Electronics" then
		slab("Graphite", 0, 0, 0, w, 3.1, 0.3, INK)
		for _, side in { -1, 1 } do
			slab("CircuitEnd", side * (w / 2 - 0.55), 0, -0.2, 0.13, 2.35, 0.1, brand.Color)
		end
		letters("Name", brand.Name, 0, 0.42, -0.22, w - 3, 1.65, Color3.fromRGB(142, 217, 223))
		letters("Category", L10n.source("Text.08b37d53afd4"), 0, -0.9, -0.22, w - 3, 0.5, PAPER)
	elseif id == "Burger" then
		slab("YellowPlate", 0, 0, 0, w, 3.35, 0.35, Color3.fromRGB(232, 185, 79))
		slab("RedInset", 0, 0.25, -0.2, w - 0.7, 2.2, 0.12, brand.Color)
		letters("Name", brand.Name, 0, 0.3, -0.3, w - 2, 1.8, PAPER, Enum.Font.GothamBlack)
		letters("Category", L10n.source("Text.b7cc14bb3a0a"), 0, -1.15, -0.22, w - 2, 0.45, INK)
	elseif id == "Bank" then
		-- A quiet office wordmark with separate bronze fins and a terminal/service label.
		local backing = slab("OfficeStone", 0, 0, 0, w, 2.8, 0.26, PAPER)
		backing.Material = Enum.Material.Concrete
		for i = 1, 3 do
			slab(
				"BronzeFin",
				-w / 2 + 0.6 + i * 0.38,
				0,
				-0.25,
				0.16,
				1.7 + i * 0.2,
				0.35,
				Color3.fromRGB(174, 135, 76)
			)
		end
		letters("Name", brand.Name, 1, 0.1, -0.24, w - 5, 1.65, brand.Color, Enum.Font.GothamMedium)
	elseif id == "Bakery" then
		-- Bakery has an individual timber fascia and serif lettering.
		for i = 0, 3 do
			slab(
				"Timber",
				0,
				-1.2 + i * 0.8,
				0,
				w,
				0.72,
				0.28,
				Color3.fromRGB(126 + i * 5, 91 + i * 3, 55)
			)
		end
		letters("Name", brand.Name, 0, 0.45, -0.25, w - 1.5, 1.75, PAPER, Enum.Font.Garamond)
		letters("Category", L10n.source("Text.7dfa2366a8e5"), 0, -0.9, -0.25, w - 2, 0.6, PAPER)
	elseif id == "Mall" or id == "LocalMall" then
		-- Rooftop identity on two metal supports; no stretched rectangular corporate banner.
		for _, side in { -1, 1 } do
			slab(
				"RoofSupport",
				side * w * 0.36,
				-1.2,
				0.3,
				0.18,
				3.4,
				0.18,
				INK,
				Enum.Material.Metal
			)
		end
		letters("RoofName", brand.Name, 0, 0.45, -0.05, w, 2.6, brand.Color, Enum.Font.GothamBlack)
		letters(
			"Category",
			if id == "Mall"
				then L10n.source("Text.abf23297ade1")
				else L10n.source("Text.88d9e0a90e5b"),
			0,
			-1.25,
			-0.05,
			w - 2,
			0.65,
			INK
		)
	elseif id == "Pharmacy" then
		slab("WhiteBox", 0, 0, 0, w, 2.8, 0.25, PAPER)
		slab("MedicalStem", -w / 2 + 1.5, 0, -0.2, 0.55, 2.0, 0.1, brand.Color)
		slab("MedicalBar", -w / 2 + 1.5, 0, -0.2, 2.0, 0.55, 0.1, brand.Color)
		letters("Name", brand.Name, 1.1, 0, -0.2, w - 5, 1.9, brand.Color)
	elseif id == "Auto" then
		slab("ShowroomBeam", 0, 0, 0, w, 2.9, 0.35, INK, Enum.Material.Metal)
		letters("Name", brand.Name, 0, 0.1, -0.28, w - 4, 1.9, PAPER, Enum.Font.GothamMedium)
		for _, side in { -1, 1 } do
			slab(
				"ChromeEnd",
				side * (w / 2 - 0.8),
				0,
				-0.25,
				0.15,
				2.3,
				0.15,
				PAPER,
				Enum.Material.Metal
			)
		end
	elseif id == "Factory" then
		slab("IndustrialPlate", 0, 0, 0, w, 3.1, 0.3, brand.Color, Enum.Material.Metal)
		for _, side in { -1, 1 } do
			for _, edge in { -1, 1 } do
				slab("Fastener", side * (w / 2 - 0.45), edge * 1.1, -0.2, 0.18, 0.18, 0.1, INK)
			end
		end
		letters("Name", brand.Name, 0, 0.25, -0.25, w - 3, 1.5, PAPER, Enum.Font.SourceSansBold)
		letters("Category", L10n.source("Text.16b4124d1a3a"), 0, -0.9, -0.25, w - 3, 0.55, PAPER)
	elseif id == "School" then
		slab("DrivingSchoolPlate", 0, 0, 0, w, 3.2, 0.3, PAPER)
		local plate = slab("LearningB", -w / 2 + 1.7, 0, -0.25, 2.5, 2.5, 0.18, brand.Color)
		Identity.text(plate, "B", PAPER)
		letters("Name", brand.Name, 1.1, 0.5, -0.24, w - 6, 1.65, INK)
		letters(
			"Category",
			L10n.source("Text.b7fb781002c5"),
			1.1,
			-0.85,
			-0.24,
			w - 6,
			0.6,
			brand.Color
		)
	else
		slab("ServicePanel", 0, 0, 0, w, 2.8, 0.2, brand.Color)
		letters("Name", brand.Name, 0, 0.25, -0.15, w - 1, 1.5, PAPER)
		letters("Category", brand.Tagline, 0, -0.85, -0.15, w - 1, 0.55, PAPER)
	end
end

function Identity.directory(id: string, frame: CFrame, part: any)
	local base =
		part("Directory_" .. id, Vector3.new(8, 10.6, 0.7), frame, PAPER, Enum.Material.Concrete)
	base:SetAttribute("BrandId", id)
	local function line(name: string, value: string, y: number, h: number, color: Color3)
		local plate =
			part(name, Vector3.new(7.3, h, 0.06), frame * CFrame.new(0, y, -0.4), PAPER, nil, false)
		Identity.text(plate, value, color)
	end
	line("DirectoryName", Brands[id].Name, 3.3, 1.7, Brands[id].Color)
	line("DirectoryKind", L10n.source("Text.abf23297ade1"), 1.9, 0.6, INK)
	local tenants = if id == "Mall"
		then { "Magnolia", "Burger", "Electronics" }
		else { "Market", "Bakery" }
	for i, tenant in tenants do
		line(
			"DirectoryTenant_" .. tenant,
			Brands[tenant].Name,
			0.5 - (i - 1) * 1.25,
			0.85,
			Brands[tenant].Color
		)
	end
	line("DirectoryParking", L10n.source("Text.4bf7fd822a6b"), -4.0, 0.8, INK)
end

return Identity
