--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Hollow Blender storefronts, simple collision walls and original in-world menus.
-- Presentation only: no purchases, rewards or new interaction protocol.
local Brands = require(game:GetService("ReplicatedStorage").Shared.world.Brands)
local Spaces = require(script.Parent.LandmarkSpaces)
local Meshes = require(script.Parent.MeshLibrary)
local Commercial = {}

function Commercial.supports(entry: any): boolean
	return entry.Asset == "PizzaShopHouse" or entry.Asset == "MarketShopHouse"
end

function Commercial.create(entry: any, frame: CFrame, visual: Model, part: any, proxy: any)
	local pizza = entry.Asset == "PizzaShopHouse"
	local door = if pizza then 20 else 0
	local forecourt = part(
		entry.Id .. "Forecourt",
		Vector3.new(64, 0.14, 14),
		frame * CFrame.new(0, 0.08, -21),
		Color3.fromRGB(183, 178, 163),
		Enum.Material.Pavement
	)
	forecourt.Parent = visual
	local function box(name: string, center: Vector3, size: Vector3)
		local p = proxy(entry.Id .. name, size, frame * CFrame.new(center))
		p.Parent = visual
	end
	box("UpperFloors", Vector3.new(0, (entry.H + 11) / 2, 0), Vector3.new(62, entry.H - 11, 28))
	box("Floor", Vector3.new(0, 0.16, 0), Vector3.new(62, 0.32, 28))
	box("BackWall", Vector3.new(0, 5.5, 13.6), Vector3.new(62, 10.5, 0.8))
	for _, side in { -1, 1 } do
		box("SideWall", Vector3.new(side * 30.5, 5.5, 0), Vector3.new(1, 10.5, 28))
	end
	for _, limits in { { -31, door - 2.8 }, { door + 2.8, 31 } } do
		box(
			"ShopWindow",
			Vector3.new((limits[1] + limits[2]) / 2, 4.2, -14.1),
			Vector3.new(limits[2] - limits[1], 8.1, 0.25)
		)
	end
	box("EntryLintel", Vector3.new(door, 9.4, -14.1), Vector3.new(5.6, 2.4, 0.4))
	if pizza then
		box("Counter", Vector3.new(-8, 1.9, 3), Vector3.new(24.4, 3.7, 3.5))
		box("Oven", Vector3.new(-16, 2.8, 10), Vector3.new(6, 5, 3.4))
		box("Preparation", Vector3.new(-2, 1.9, 10), Vector3.new(12, 3.8, 3.2))
		box("WaitingBench", Vector3.new(-23, 1.8, -7), Vector3.new(3, 3.3, 9))
		for _, p in { { 8, 5 }, { 19, -3 }, { 9, -8 } } do
			box("Table", Vector3.new(p[1], 2.6, -p[2]), Vector3.new(3.6, 0.3, 3.4))
		end
	else
		for _, x in { -58 * 0.27, 58 * 0.15 } do
			Meshes.place("RetailShelf", visual, frame * CFrame.new(x, 0, 2))
			box("Shelf", Vector3.new(x, 2.7, 2), Vector3.new(12, 5.4, 2.8))
		end
		Meshes.place("RetailFridge", visual, frame * CFrame.new(0, 0, 11))
		Meshes.place("RetailCheckout", visual, frame * CFrame.new(23, 0, -7))
		Meshes.place("RetailCart", visual, frame * CFrame.new(-27, 0, -14))
		box("Refrigerators", Vector3.new(0, 3.3, 11), Vector3.new(24, 6.2, 2.5))
		box("Checkout", Vector3.new(23, 1.7, -7), Vector3.new(6.8, 3.5, 3.1))
		for _, z in { -9, -5 } do
			box("Produce", Vector3.new(-24, 1.7, z), Vector3.new(5.5, 3, 2.9))
		end
	end

	local function board(
		name: string,
		value: string,
		location: Vector3,
		width: number,
		height: number,
		color: Color3
	)
		local p = part(
			name,
			Vector3.new(width, height, 0.08),
			frame * CFrame.new(location),
			color,
			nil,
			false
		)
		p.Parent = visual
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.LightInfluence, gui.Parent =
			Enum.NormalId.Front, Vector2.new(width * 65, height * 65), 0.35, p
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.Font = UDim2.fromScale(1, 1), 1, Enum.Font.GothamMedium
		t.Text, t.TextColor3, t.TextScaled, t.TextWrapped, t.Parent =
			value, Color3.fromRGB(242, 233, 212), true, true, gui
	end
	local id = if pizza then "Pizza" else "Market"
	-- Keep the grocery wordmark below the upper eave and beside the entry canopy.
	Spaces.brandSign(
		id,
		frame * CFrame.new(if pizza then -5 else -17, if pizza then 9.05 else 8.7, -14.75),
		if pizza then 39 else 25,
		part
	)
	board(
		entry.Id .. "Hours",
		L10n.source("Text.17e8c350410a"),
		Vector3.new(door - 4.3, 5.0, -14.3),
		2.2,
		2.0,
		Brands[id].Color
	)
	if pizza then
		for i, menu in
			{
				L10n.source("Text.330989057d58"),
				L10n.source("Text.cd455f53b982"),
				L10n.source("Text.db30c8e1bd26"),
			}
		do
			board(
				entry.Id .. "Menu" .. i,
				menu,
				Vector3.new(-26 + i * 8, 7.5, 4.5),
				5.5,
				2.3,
				Color3.fromRGB(34, 54, 56)
			)
		end
		board(
			entry.Id .. "Kitchen",
			L10n.source("Text.0e9ebcf6f1d2"),
			Vector3.new(14, 7, 12.7),
			10,
			2.2,
			Brands.Pizza.Color
		)
	else
		board(
			entry.Id .. "Aisles",
			L10n.source("Text.d879c26cc609"),
			Vector3.new(0, 8.2, 11),
			24,
			1.4,
			Brands.Market.Color
		)
		board(
			entry.Id .. "CheckoutNumber",
			L10n.source("Text.f9b3d6a5987a"),
			Vector3.new(23, 6.4, -7),
			4,
			1.2,
			Brands.Market.Color
		)
	end
	-- Six broad light sources per store would be expensive. Two unshadowed fills
	-- complement the modeled ceiling fixtures; daylight enters actual openings.
	for _, x in { -16, 16 } do
		local anchor = part(
			entry.Id .. "InteriorLight",
			Vector3.new(0.1, 0.1, 0.1),
			frame * CFrame.new(x, 9.8, 0),
			Color3.new(1, 1, 1),
			nil,
			false
		)
		anchor.Transparency, anchor.Parent = 1, visual
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range, light.Shadows, light.Parent =
			Color3.fromRGB(255, 239, 213), 0.7, 27, false, anchor
	end
	visual:SetAttribute("AccessibleInterior", id)
	Meshes.tint(visual, "RetailAccent", Brands[id].Color)
end

return Commercial
