--!strict
local Art = {}
local Catalog = require(script.Parent.LifestyleCatalog)
local function piece(
	parent: Instance,
	name: string,
	sz: Vector3,
	cf: CFrame,
	hex: string,
	shape: Enum.PartType?,
	mat: Enum.Material?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, sz, cf, Color3.fromHex(hex)
	p.Shape, p.Material = shape or Enum.PartType.Block, mat or Enum.Material.SmoothPlastic
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless, p.Parent =
		false, false, false, true, true, parent
	return p
end
local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1, w.Parent = a, b, b
end
function Art.item(id: string): Tool
	local tool = Instance.new("Tool")
	tool.CanBeDropped = false
	tool.Name = id
	local handle = piece(tool, "Handle", Vector3.one * 0.12, CFrame.identity, "403B35")
	handle.Transparency = 1
	local function add(
		n: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		c: string,
		kind: string?,
		tilt: number?
	)
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(tilt or 0))
		local shape = Enum.PartType.Block
		if kind == "round" then
			cf *= CFrame.Angles(0, 0, math.pi / 2)
			w, h = h, w
			shape = Enum.PartType.Cylinder
		elseif kind == "ball" then
			shape = Enum.PartType.Ball
		end
		local p = piece(tool, n, Vector3.new(w, h, d), cf, c, shape)
		weld(handle, p)
	end
	if id == "Coffee" then
		add("Cup", 0, 0.16, 0, 0.63, 0.87, 0.63, "D8B38C", "round")
		add("Sleeve", 0, 0.12, 0, 0.66, 0.35, 0.66, "986642", "round")
		add("Lid", 0, 0.62, 0, 0.70, 0.11, 0.70, "F4EEE3", "round")
	elseif id == "Water" then
		add("Bottle", 0, 0.15, 0, 0.50, 0.85, 0.50, "73AFBD", "round")
		add("Shoulder", 0, 0.59, 0, 0.50, 0.28, 0.50, "73AFBD", "ball")
		add("Cap", 0, 0.79, 0, 0.24, 0.18, 0.24, "305E78", "round")
		add("Band", 0, 0.12, 0, 0.51, 0.22, 0.51, "E9ECD5", "round")
	elseif id == "OrderBox" then
		-- A delivery pizza box held flat in front: white card, orange Dudo band.
		add("Box", 0, 0.1, -0.55, 1.7, 0.36, 1.7, "F6F1E7")
		add("Band", 0, 0.29, -0.55, 1.72, 0.03, 0.42, "E8661C")
		add("Seal", 0.55, 0.29, -0.1, 0.36, 0.04, 0.36, "E8661C", "round")
	elseif id == "Pizza" then
		-- Two mirrored half wedges meet at the centre line to form a flat triangular slice.
		for _, side in { -1, 1 } do
			for _, layer in
				{ { "Crust", 0.12, 0.14, "CD944F" }, { "Cheese", 0.20, 0.045, "E8AF50" } }
			do
				local w = Instance.new("WedgePart")
				w.Name = layer[1]
				w.Size = Vector3.new(layer[3], 0.47, 0.93)
				w.CFrame = CFrame.new(side * 0.235, layer[2], -0.1)
					* CFrame.Angles(0, 0, -side * math.pi / 2)
				w.Color = Color3.fromHex(layer[4])
				w.Massless, w.CanCollide, w.CanTouch, w.CanQuery = true, false, false, false
				w.Parent = tool
				weld(handle, w)
			end
		end
		add("BakedRim", 0, 0.18, 0.34, 0.92, 0.14, 0.14, "BC844A", "ball")
		for i = 1, 3 do
			add(
				"Tomato",
				(i - 2) * 0.21,
				0.248,
				-0.08 + (i % 2) * 0.14,
				0.19,
				0.05,
				0.19,
				"B74732",
				"round"
			)
		end
	elseif id == "Apple" then
		add("Apple", 0, 0.22, 0, 0.63, 0.58, 0.60, "BC5240", "ball")
		add("Stalk", 0, 0.52, 0, 0.055, 0.18, 0.055, "614735", nil, 12)
		add("Leaf", 0.1, 0.56, 0, 0.24, 0.07, 0.12, "648449", "ball", -15)
	elseif id == "Bread" then
		add("Loaf", 0, 0.23, 0, 1.12, 0.48, 0.59, "C08C58", "ball")
		for i = -1, 1 do
			add("Crust", i * 0.24, 0.43, 0, 0.09, 0.065, 0.30, "E0B983", "ball", 12)
		end
	elseif id == "Bag" then
		add("CanvasBag", 0, -0.45, 0, 0.86, 0.8, 0.38, "B88F60")
		for _, x in { -0.29, 0.29 } do
			add("Strap", x, 0.05, 0, 0.07, 0.55, 0.08, "684E43")
		end
		add("Grip", 0, 0.30, 0, 0.65, 0.07, 0.08, "684E43")
	elseif id == "Folder" then
		add("Paper", 0, 0.12, 0, 0.78, 0.08, 1.03, "F0DFC0")
		add("Cover", 0, 0.18, 0.02, 0.83, 0.055, 1.1, "3E777B")
		add("Spine", -0.36, 0.16, 0.01, 0.07, 0.15, 1.15, "28585C")
	elseif id == "Umbrella" then
		add("Shaft", 0, 0.59, 0, 0.07, 2.20, 0.07, "4A5055", "round")
		add("Canopy", 0, 1.74, 0, 2.38, 0.62, 2.38, "476F8B", "ball")
		add("Tip", 0, 2.07, 0, 0.10, 0.12, 0.10, "384047", "round")
	else
		add("PhoneBody", 0, 0.20, 0, 0.56, 0.92, 0.11, "263B48")
		add("Screen", 0, 0.20, -0.062, 0.46, 0.75, 0.022, "4C989B")
		add("Lens", -0.13, 0.54, 0.064, 0.11, 0.11, 0.028, "17323B", "ball")
	end
	return tool
end
local colors = {
	Denim = "476779",
	Sweater = "AB644A",
	Jacket = "567C70",
	Jeans = "475969",
	Chinos = "A7926D",
	Joggers = "606670",
	Trainers = "E6DDCC",
	Boots = "735640",
	Loafers = "49505C",
	Beanie = "A5584E",
	Cap = "587D86",
	Beret = "695F7C",
	Scarf = "CFA258",
	Satchel = "895D42",
	Tie = "425C79",
}
local extraColors = {
	Hoodie = "537E70",
	Varsity = "953F45",
	Sailor = "3D618A",
	Polo = "C59248",
	Cargo = "747E57",
	Shorts = "BF8B62",
	Dungarees = "4A748A",
	Flares = "886984",
	Sandals = "AC7850",
	HighTops = "995347",
	DeckShoes = "426479",
	SlipOns = "998A75",
	Sunhat = "C59F69",
	Bucket = "87966F",
	Visor = "B28557",
	Earmuffs = "A66673",
	Backpack = "7E966C",
	BowTie = "8A4652",
	HipBag = "AC7348",
	Crossbody = "697D97",
}
for name, color in extraColors do
	colors[name] = color
end
local M = Enum.Material
local materials = {
	Jacket = M.Leather,
	Varsity = M.Leather,
	Polo = M.Fabric,
	Cargo = M.Fabric,
	Boots = M.Leather,
	Loafers = M.Leather,
	DeckShoes = M.Leather,
	Sandals = M.Leather,
	Trainers = M.SmoothPlastic,
	HighTops = M.Rubber,
	SlipOns = M.Leather,
	Visor = M.SmoothPlastic,
	Satchel = M.Leather,
	HipBag = M.Leather,
	Crossbody = M.Leather,
}
local function coverHair(character: Model, covered: boolean)
	for _, accessory in character:GetChildren() do
		if not accessory:IsA("Accessory") then
			continue
		end
		local handle = accessory:FindFirstChild("Handle")
		if
			not handle
			or (
				accessory.AccessoryType ~= Enum.AccessoryType.Hair
				and not handle:FindFirstChild("HairAttachment")
			)
		then
			continue
		end
		for _, mesh in accessory:GetDescendants() do
			if not mesh:IsA("BasePart") then
				continue
			end
			local original = mesh:GetAttribute("CityHairTransparency")
			if covered and original == nil then
				mesh:SetAttribute("CityHairTransparency", mesh.Transparency)
				mesh.Transparency = 1
			elseif not covered and typeof(original) == "number" then
				mesh.Transparency = original
				mesh:SetAttribute("CityHairTransparency", nil)
			end
		end
	end
end
function Art.dress(character: Model, look: any, wearingWorkCap: boolean?)
	local old = character:FindFirstChild("CityOutfit")
	if old then
		old:Destroy()
	end
	coverHair(character, wearingWorkCap == true or (look ~= nil and colors[look.Head] ~= nil))
	if not look then
		return
	end
	local model = Instance.new("Model")
	model.Name = "CityOutfit"
	model.Parent = character
	local material = Enum.Material.Fabric
	local function fit(
		name: string,
		limb: string,
		scale: Vector3,
		offset: Vector3,
		color: string,
		shape: Enum.PartType?
	)
		local body = character:FindFirstChild(limb)
		if not body or not body:IsA("BasePart") then
			return
		end
		local p = piece(
			model,
			name,
			body.Size * scale,
			body.CFrame * CFrame.new(body.Size * offset),
			color,
			shape,
			material
		)
		weld(body, p)
	end
	local v = Vector3.new
	local c = colors[look.Top]
	material = materials[look.Top] or M.Fabric
	if c then
		c = Catalog.Pigments[look.TopTint] or c
	end
	if c then
		fit("Top", "UpperTorso", v(1.045, 1.02, 1.055), Vector3.zero, c)
		for _, side in { "Left", "Right" } do
			fit("Sleeve", side .. "UpperArm", v(1.055, 0.83, 1.06), v(0, 0.075, 0), c)
		end
		if look.Top == "Hoodie" then
			fit("Hood", "UpperTorso", v(0.86, 0.52, 0.66), v(0, 0.45, 0.27), c, Enum.PartType.Ball)
			fit("Pouch", "UpperTorso", v(0.59, 0.21, 0.17), v(0, -0.31, -0.50), c)
		elseif look.Top == "Varsity" then
			for _, side in { "Left", "Right" } do
				fit(
					"ContrastSleeve",
					side .. "UpperArm",
					v(1.08, 0.89, 1.08),
					v(0, 0.04, 0),
					"EAD8BA"
				)
			end
			fit("JerseyPatch", "UpperTorso", v(0.18, 0.22, 0.05), v(-0.28, 0.22, -0.54), "EAD8BA")
		elseif look.Top == "Sailor" then
			for i = 0, 2 do
				fit(
					"SailorStripe",
					"UpperTorso",
					v(1.05, 0.075, 1.07),
					v(0, 0.21 - i * 0.21, 0),
					"EBE2D5"
				)
			end
		elseif look.Top == "Polo" or look.Top == "Sweater" then
			fit(
				"Neckband",
				"UpperTorso",
				v(0.62, if look.Top == "Polo" then 0.19 else 0.31, 0.94),
				v(0, 0.47, 0),
				c
			)
		elseif look.Top == "Denim" then
			for _, dx in { -0.27, 0.27 } do
				fit("Pocket", "UpperTorso", v(0.20, 0.23, 0.07), v(dx, 0.15, -0.52), c)
			end
		elseif look.Top == "Jacket" then
			fit("Placket", "UpperTorso", v(0.045, 0.89, 0.02), v(0, -0.02, -0.54), "D4BB90")
		end
	end
	c = colors[look.Bottom]
	material = materials[look.Bottom] or M.Fabric
	if c then
		c = Catalog.Pigments[look.BottomTint] or c
	end
	if c then
		if look.Bottom == "Dungarees" then
			fit("Bib", "UpperTorso", v(0.65, 0.66, 0.08), v(0, -0.17, -0.56), c)
			for _, dx in { -0.24, 0.24 } do
				fit("Brace", "UpperTorso", v(0.10, 0.40, 0.08), v(dx, 0.31, -0.55), c)
			end
		end
		fit("Waist", "LowerTorso", v(1.05, 0.84, 1.05), v(0, -0.07, 0), c)
		for _, side in { "Left", "Right" } do
			for _, seg in { "UpperLeg", "LowerLeg" } do
				if seg == "LowerLeg" and look.Bottom == "Shorts" then
					continue
				end
				local width = if seg == "LowerLeg" and look.Bottom == "Flares" then 1.29 else 1.07
				fit(
					"Trouser",
					side .. seg,
					v(width, if look.Bottom == "Shorts" then 0.75 else 0.99, 1.06),
					Vector3.zero,
					c
				)
				if seg == "UpperLeg" and (look.Bottom == "Cargo" or look.Bottom == "Jeans") then
					local dx = if side == "Left" then -0.5 else 0.5
					fit("LegPocket", side .. seg, v(0.18, 0.36, 0.51), v(dx, 0.01, 0.03), c)
				elseif seg == "LowerLeg" and look.Bottom == "Joggers" then
					fit("AnkleCuff", side .. seg, v(1.09, 0.19, 1.09), v(0, -0.41, 0), "455054")
				end
			end
		end
	end
	c = colors[look.Shoes]
	material = materials[look.Shoes] or M.Fabric
	if c then
		c = Catalog.Pigments[look.ShoesTint] or c
	end
	if c then
		for _, side in { "Left", "Right" } do
			if look.Shoes == "Sandals" then
				for _, dz in { -0.25, 0.20 } do
					fit("Strap", side .. "Foot", v(1.08, 1.06, 0.20), v(0, 0, dz), c)
				end
			else
				fit("Shoe", side .. "Foot", v(1.12, 1.11, 1.15), v(0, 0.025, -0.03), c)
			end
			if look.Shoes == "Boots" or look.Shoes == "HighTops" then
				fit("BootShaft", side .. "LowerLeg", v(1.105, 0.35, 1.10), v(0, -0.30, 0), c)
			elseif look.Shoes == "Loafers" or look.Shoes == "DeckShoes" then
				fit("Vamp", side .. "Foot", v(0.75, 0.11, 0.19), v(0, 0.55, -0.21), "D2BB95")
			elseif look.Shoes == "Trainers" then
				fit("Laces", side .. "Foot", v(0.72, 0.065, 0.28), v(0, 0.53, -0.18), "A4B8BA")
			end
			fit("Sole", side .. "Foot", v(1.13, 0.17, 1.16), v(0, -0.46, -0.04), "363D3D")
		end
	end
	c = colors[look.Head]
	material = materials[look.Head] or M.Fabric
	if c then
		if look.Head == "Earmuffs" then
			for _, dx in { -0.50, 0.50 } do
				fit("EarPad", "Head", v(0.22, 0.49, 0.61), v(dx, 0.05, 0), c, Enum.PartType.Ball)
			end
			fit("Band", "Head", v(1.08, 0.09, 0.18), v(0, 0.49, 0), c)
		elseif look.Head == "Visor" then
			fit("Band", "Head", v(1.08, 0.20, 1.08), v(0, 0.31, 0), c)
		else
			fit(
				"Hat",
				"Head",
				v(if look.Head == "Beret" then 1.32 else 1.1, 0.57, 1.12),
				v(0, 0.44, 0),
				c,
				Enum.PartType.Ball
			)
		end
		if look.Head == "Sunhat" or look.Head == "Bucket" then
			local w = if look.Head == "Sunhat" then 1.65 else 1.34
			fit("Brim", "Head", v(w, 0.13, w), v(0, 0.32, 0), c, Enum.PartType.Ball)
		elseif look.Head == "Cap" or look.Head == "Visor" then
			fit("Peak", "Head", v(0.83, 0.07, 0.54), v(0, 0.34, -0.51), c, Enum.PartType.Ball)
		elseif look.Head == "Beanie" then
			fit("Pompom", "Head", v(0.22, 0.25, 0.22), v(0, 0.74, 0), c, Enum.PartType.Ball)
		end
	end
	c = colors[look.Accessory]
	material = materials[look.Accessory] or M.Fabric
	if c then
		if look.Accessory == "Backpack" then
			fit("Pack", "UpperTorso", v(0.81, 0.89, 0.54), v(0, 0, 0.70), c)
			for _, dx in { -0.31, 0.31 } do
				fit("Strap", "UpperTorso", v(0.11, 1.04, 1.13), v(dx, 0, 0), c)
			end
		elseif look.Accessory == "BowTie" then
			for _, dx in { -0.11, 0.11 } do
				fit(
					"Bow",
					"UpperTorso",
					v(0.23, 0.20, 0.13),
					v(dx, 0.40, -0.54),
					c,
					Enum.PartType.Ball
				)
			end
		elseif look.Accessory == "HipBag" or look.Accessory == "Crossbody" then
			fit("Pouch", "LowerTorso", v(0.50, 0.42, 0.35), v(-0.28, 0.15, -0.56), c)
			if look.Accessory == "Crossbody" then
				for i = 0, 5 do
					fit(
						"ShoulderStrap",
						"UpperTorso",
						v(0.14, 0.19, 0.04),
						v(-0.28 + 0.11 * i, -0.41 + 0.17 * i, -0.56),
						c
					)
				end
			else
				fit("Belt", "LowerTorso", v(1.08, 0.13, 1.09), v(0, 0.17, 0), c)
			end
		elseif look.Accessory == "Satchel" then
			fit("Satchel", "LowerTorso", v(0.43, 0.84, 0.56), v(0.56, 0.05, 0.03), c)
		elseif look.Accessory == "Tie" then
			fit("Tie", "UpperTorso", v(0.14, 0.70, 0.035), v(0, 0.07, -0.55), c)
		else
			fit("Collar", "UpperTorso", v(0.69, 0.22, 1.07), v(0, 0.4, 0), c)
			fit("Scarf", "UpperTorso", v(0.20, 0.65, 0.035), v(-0.18, 0.07, -0.55), c)
		end
	end
end
return Art
