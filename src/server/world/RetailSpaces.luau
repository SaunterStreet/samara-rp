--!strict

-- Art-only retail rooms. The Blender plan owns dimensions, doors and fixture placement.
local Layout = require(script.Parent.RetailLayout)
local Meshes = require(script.Parent.MeshLibrary)
local Spaces = require(script.Parent.LandmarkSpaces)
local Brands = require(game:GetService("ReplicatedStorage").Shared.world.Brands)
local Retail = {}

function Retail.supports(entry: any): boolean
	return Layout[entry.Asset] ~= nil
end

function Retail.create(entry: any, frame: CFrame, visual: Model, part: any, proxy: any)
	local plan = Layout[entry.Asset]
	local function v(value: { number }): Vector3
		return Vector3.new(value[1], value[2], value[3])
	end
	local function box(name: string, position: Vector3, size: Vector3)
		local p = proxy(entry.Id .. name, size, frame * CFrame.new(position))
		p.Parent = visual
	end
	box("Floor", Vector3.new(0, 0.16, 0), Vector3.new(plan.W, 0.32, plan.D))
	box(
		"UpperFloors",
		Vector3.new(0, (plan.H + 12) / 2, 0),
		Vector3.new(plan.W, plan.H - 12, plan.D)
	)
	box("BackWall", Vector3.new(0, 5.9, plan.D / 2 - 0.5), Vector3.new(plan.W, 11.5, 1))
	for _, side in { -1, 1 } do
		box(
			"SideWall",
			Vector3.new(side * (plan.W / 2 - 0.5), 5.9, 0),
			Vector3.new(1, 11.5, plan.D)
		)
	end
	local cuts = { -plan.W / 2 }
	for _, door in plan.Doors do
		table.insert(cuts, door[1] - door[2] / 2)
		table.insert(cuts, door[1] + door[2] / 2)
	end
	table.insert(cuts, plan.W / 2)
	for i = 2, #cuts do
		local a, b = cuts[i - 1], cuts[i]
		local center = (a + b) / 2
		local opening = false
		for _, door in plan.Doors do
			if math.abs(center - door[1]) < door[2] / 2 - 0.01 then
				opening = true
			end
		end
		if not opening then
			box(
				"ShopWindow",
				Vector3.new(center, 5.4, -plan.D / 2 - 0.1),
				Vector3.new(b - a, 10.3, 0.25)
			)
		end
	end
	for _, door in plan.Doors do
		box("EntryLintel", Vector3.new(door[1], 11.3, -plan.D / 2), Vector3.new(door[2], 1.4, 0.5))
	end
	for _, fixture in plan.Fixtures do
		Meshes.place(fixture.Asset, visual, frame * CFrame.new(v(fixture.Position)))
	end
	for _, collider in plan.Colliders do
		box(collider.Name, v(collider.Position), v(collider.Size))
	end
	local forecourt = part(
		entry.Id .. "Forecourt",
		Vector3.new(plan.W + 3, 0.14, 14),
		frame * CFrame.new(0, 0.08, -plan.D / 2 - 7),
		Color3.fromRGB(183, 178, 163),
		Enum.Material.Pavement
	)
	forecourt.Parent = visual
	for _, shop in plan.Shops do
		Spaces.brandSign(
			shop.Brand,
			frame * CFrame.new(shop.X, 10.1, -plan.D / 2 - 0.85),
			shop.Width,
			part
		)
	end
	if entry.Asset == "VolgaMall" then
		require(script.Parent.CommercialIdentity).directory("Mall", CFrame.new(314, 5.3, 99), part)
	elseif entry.Asset == "NeighborhoodMall" then
		require(script.Parent.CommercialIdentity).directory(
			"LocalMall",
			CFrame.new(-468, 5.3, 157),
			part
		)
	end
	-- Broad unshadowed fills, not one dynamic light per modeled ceiling panel.
	for _, x in { -plan.W * 0.3, plan.W * 0.3 } do
		for _, z in { -plan.D * 0.24, plan.D * 0.24 } do
			local anchor = part(
				entry.Id .. "InteriorLight",
				Vector3.new(0.1, 0.1, 0.1),
				frame * CFrame.new(x, 10.8, z),
				Color3.new(1, 1, 1),
				nil,
				false
			)
			anchor.Transparency, anchor.Parent = 1, visual
			local light = Instance.new("PointLight")
			light.Color, light.Brightness, light.Range, light.Shadows, light.Parent =
				Color3.fromRGB(255, 240, 218), 0.65, 30, false, anchor
		end
	end
	Meshes.tint(
		visual,
		"RetailAccent",
		Brands[if entry.Asset == "VolgaMall" then "Magnolia" else "Market"].Color
	)
	visual:SetAttribute(
		"AccessibleInterior",
		if entry.Asset == "VolgaMall" then "Supermarket" else "NeighborhoodRetail"
	)
end

return Retail
