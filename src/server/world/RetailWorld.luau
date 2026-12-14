--!strict
-- Coordinates inside rooms use the authored Origin. The wardrobe's front faces its street.
local RS = game.ReplicatedStorage
local Text = require(RS.Shared.localization.Text)
local Art = require(RS.Shared.civic.LifestyleArt)
local Catalog = require(RS.Shared.civic.LifestyleCatalog)
local Rules = require(script.Parent.Parent.game.LifestyleRules)
local W = {}
local V = Vector3.new
local function part(
	m: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: string,
	material: Enum.Material?,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, solid == true, solid == true, false
	p.Parent = m
	return p
end
local function signs(face: BasePart, rows: { string }, side: Enum.NormalId?)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ShopLettering"
	gui.Face = side or Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 42
	gui.LightInfluence = 0.18
	gui.Parent = face
	for i, value in rows do
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Text = value
		l.Font = Enum.Font.GothamBold
		l.TextColor3 = Color3.fromRGB(252, 239, 209)
		l.Position, l.Size =
			UDim2.fromScale(0.03, (i - 1) / #rows), UDim2.fromScale(0.94, 1 / #rows)
		l.TextScaled = true
		l.Parent = gui
	end
end
local function tag(holder: Instance, cf: CFrame, kind: string, room: string?)
	local p = part(holder, "RetailCounter", cf, Vector3.one * 0.3, "FFFFFF")
	p.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "RetailPrompt"
	prompt.ActionText = Text.source(if kind == "Clothes" then "PX.Try" else "PX.BuyFood")
	prompt.ObjectText = Text.source("PX.Store." .. kind)
	prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0, 9, false
	prompt:SetAttribute("PXShop", kind)
	prompt:SetAttribute("PXRoom", room)
	prompt.Parent = p
	game:GetService("CollectionService"):AddTag(prompt, "PXShop")
end
local function display(holder: Instance, id: string, cf: CFrame, scale: number)
	local tool = Art.item(id)
	local m = Instance.new("Model")
	m.Name = id
	for _, p in tool:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.Parent = m
		end
	end
	tool:Destroy()
	m:ScaleTo(scale)
	local box, sz = m:GetBoundingBox()
	m:PivotTo(cf * CFrame.new(0, sz.Y / 2, 0) * box:ToObjectSpace(m:GetPivot()))
	m.Parent = holder
end
local counters =
	{ Grocery = V(13, 4.5, 7.2), Cafe = V(7.5, 4.5, 3.3), Pizzeria = V(-0.8, 4.1, -3.8) }
local boards = {
	Grocery = V(11, 9.2, -16.6),
	Cafe = V(6.5, 8.2, -6.9),
	Pizzeria = V(6, 8.6, -16.6),
	Mechanic = V(-17, 6, -9.6),
}
local function wrapBread(folder: Instance)
	if folder:GetAttribute("BakeryWrapped") then
		return
	end
	local loaves: { BasePart } = {}
	for _, product in folder:GetChildren() do
		if product.Name == "Bread" and product:IsA("Model") then
			local h = product:FindFirstChild("Handle")
			if h and h:IsA("BasePart") then
				table.insert(loaves, h)
			end
		end
	end
	table.sort(loaves, function(a, b)
		if math.abs(a.Position.Z - b.Position.Z) > 0.1 then
			return a.Position.Z < b.Position.Z
		end
		return a.Position.X < b.Position.X
	end)
	for index, handle in loaves do
		if index % 3 ~= 2 then
			continue
		end
		local parent = handle.Parent :: Instance
		-- A folded bakery packet on every third loaf. Both exposed ends show the bread.
		local cf = handle.CFrame
		part(
			parent,
			"BakeryPacket",
			cf * CFrame.new(0, 0.23, 0),
			V(0.68, 0.53, 0.63),
			"CEA874",
			Enum.Material.SmoothPlastic
		)
		part(
			parent,
			"PaperFold",
			cf * CFrame.new(0, 0.51, -0.08) * CFrame.Angles(math.rad(-19), 0, 0),
			V(0.68, 0.065, 0.22),
			"DABA90"
		)
		part(parent, "PaperSeal", cf * CFrame.new(0, 0.22, 0.326), V(0.17, 0.45, 0.021), "5C7F81")
	end
	if #loaves > 0 then
		folder:SetAttribute("BakeryWrapped", true)
	end
end
function W.room(room: Model)
	local previous = room:FindFirstChild("RetailInterior")
	if previous and room.Name == "Grocery" then
		wrapBread(previous)
	end
	if not boards[room.Name] or previous then
		return
	end
	local origin = room:FindFirstChild("Origin")
	if not origin or not origin:IsA("BasePart") then
		return
	end
	local cf = origin.CFrame
	local folder = Instance.new("Folder")
	folder.Name = "RetailInterior"
	local id = room.Name
	local board = part(
		folder,
		"MenuBoard",
		cf * CFrame.new(boards[id]),
		V(7.8, 3.55, 0.14),
		"344C47",
		Enum.Material.Wood
	)
	local rows = {}
	if id == "Mechanic" then
		table.insert(rows, Text.source("PX.Service1"))
		table.insert(rows, Text.source("PX.Service2"))
	else
		table.insert(rows, Text.source("PX.Menu"))
		for _, sku in Catalog.Stores[id] do
			table.insert(
				rows,
				Text.source(Catalog.Items[sku].key) .. "  ·  " .. Rules.prices[sku] .. " ₽"
			)
		end
		tag(folder, cf * CFrame.new(counters[id]), id, id)
	end
	signs(board, rows)
	if id == "Grocery" then
		for _, p in room:GetDescendants() do
			if p:IsA("BasePart") and p.Name:match("^Fixture_Stock_") then
				local localPos = cf:PointToObjectSpace(p.Position)
				local seed = tonumber(p.Name:match("(%d+)$")) or 1
				local sku = if localPos.Y < 1.5
					then "Water"
					elseif localPos.Y < 3.7 then "Bread"
					else "Apple"
				p.Transparency = 1
				p.CanCollide, p.CanQuery = false, false
				display(
					folder,
					sku,
					cf
						* CFrame.new(localPos.X, localPos.Y - p.Size.Y / 2, localPos.Z)
						* CFrame.Angles(0, math.rad((seed % 5) * 9), 0),
					if sku == "Water" then 1.27 else 1.03
				)
			end
		end
	elseif id == "Cafe" then
		display(folder, "Coffee", cf * CFrame.new(4.4, 3.12, 1.8), 1)
		display(folder, "Bread", cf * CFrame.new(6.0, 3.12, 1.6), 1)
	elseif id == "Pizzeria" then
		display(folder, "Pizza", cf * CFrame.new(5.9, 3.12, -5.9), 1.7)
		display(folder, "Water", cf * CFrame.new(6.9, 3.12, -6), 1)
	end
	folder.Parent = room
	if id == "Grocery" then
		wrapBread(folder)
	end
end
function W.lift(rooms: Instance)
	local room = rooms:FindFirstChild("Mechanic")
	local dealer = rooms:FindFirstChild("Dealer")
	local displays = dealer and dealer:FindFirstChild("Displays")
	local full = displays and displays:FindFirstChild("volna")
	if not room or not full or not full:IsA("Model") or room:FindFirstChild("LiftVehicle") then
		return
	end
	local origin = room:FindFirstChild("Origin")
	if not origin or not origin:IsA("BasePart") then
		return
	end
	local car = Instance.new("Model")
	car.Name = "LiftVehicle"
	for _, p in full:GetDescendants() do
		if not p:IsA("BasePart") or p.Transparency >= 1 then
			continue
		end
		local copy = p:Clone()
		if not copy then
			continue
		end
		for _, c in copy:GetChildren() do
			if not (c:IsA("SurfaceAppearance") or c:IsA("DataModelMesh") or c:IsA("Decal")) then
				c:Destroy()
			end
		end
		copy.Anchored, copy.CanCollide, copy.CanTouch, copy.CanQuery = true, false, false, false
		copy.Parent = car
	end
	if not car:FindFirstChildWhichIsA("BasePart") then
		car:Destroy()
		return
	end
	local box, size = car:GetBoundingBox()
	car:ScaleTo(math.min(1, 8.2 / math.min(size.X, size.Z)))
	box, size = car:GetBoundingBox()
	local rot = if size.Z < size.X then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity
	car:PivotTo(
		origin.CFrame
			* CFrame.new(6, 1.43 + size.Y / 2, 0.5)
			* rot
			* box:ToObjectSpace(car:GetPivot())
	)
	car.Parent = room
end
function W.kiosks(city: Instance)
	local retail = city:FindFirstChild("StreetRetail")
	if not retail then
		return
	end
	for _, id in { "QuayKiosk", "EstateNewsstand", "MarketAwnings" } do
		local model = retail:FindFirstChild(id)
		if not model or not model:IsA("Model") or model:FindFirstChild("RetailCounter") then
			continue
		end
		local cf, sz = model:GetBoundingBox()
		local side = if id == "MarketAwnings" then -1 else 1
		local front = cf * CFrame.new(0, -sz.Y / 2 + 3.5, side * (sz.Z / 2 + 0.8))
		tag(model, front, "Kiosk", nil)
		local menu = part(
			model,
			"CounterMenu",
			front * CFrame.new(-2.65, 0, 0) * CFrame.Angles(0, if side == 1 then 0 else math.pi, 0),
			V(2.4, 1.7, 0.14),
			"3E544D",
			Enum.Material.Wood
		)
		signs(menu, {
			Text.source("PX.Menu"),
			Text.source("PX.Coffee") .. " · " .. Rules.prices.Coffee .. " ₽",
			Text.source("PX.Water") .. " · " .. Rules.prices.Water .. " ₽",
		})
	end
end
-- Extend an already baked pavilion using its actual authored pivot. Keep the street path clear.
function W.finishBoutique(m: Model)
	if m:FindFirstChild("TailorShopfront") then
		return
	end
	local cf = m:GetPivot()
	local details = Instance.new("Model")
	details.Name = "TailorShopfront"
	local metal, wood, fabric = Enum.Material.Metal, Enum.Material.Wood, Enum.Material.Fabric
	local function box(n, x, y, z, w, h, d, c, mat, tilt)
		return part(
			details,
			n,
			cf * CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(tilt or 0)),
			V(w, h, d),
			c,
			mat
		)
	end
	-- An outward opening leaf stands at its hinge, leaving over six studs of clear width.
	local leaf = cf * CFrame.new(-5.0, 0.44, 10.54) * CFrame.Angles(0, math.rad(-78), 0)
	local function door(n, x, y, z, w, h, d, c, mat)
		return part(details, n, leaf * CFrame.new(x, y, z), V(w, h, d), c, mat)
	end
	door("OpenGlassDoor", 3.4, 3.62, 0, 6.8, 7.18, 0.15, "ABC9C6", Enum.Material.Glass).Transparency =
		0.70
	for _, x in { 0.09, 6.71 } do
		door("Stile", x, 3.62, 0, 0.18, 7.35, 0.24, "355955", metal)
	end
	for _, y in { 0.32, 3.20, 7.18 } do
		door("Rail", 3.4, y, 0, 6.82, if y == 0.32 then 0.64 else 0.19, 0.24, "355955", metal)
	end
	door("DoorPull", 6.2, 3.55, 0.22, 0.15, 1.37, 0.23, "D3AF71", metal)
	box("HeadJamb", -1.12, 7.88, 10.54, 8.0, 0.30, 0.41, "355955", metal)
	box("FixedGlazing", 2.43, 4.15, 10.52, 0.89, 7.20, 0.15, "ACC7BF", Enum.Material.Glass).Transparency =
		0.70
	box("RightJamb", 1.94, 4.12, 10.52, 0.18, 7.35, 0.25, "355955", metal)
	box("Threshold", -1.18, 0.48, 10.65, 7.91, 0.08, 0.88, "AD966D", metal)
	for _, x in { -10, 7.9 } do
		box("WindowMullion", x + 2.70, 4.68, 10.55, 0.14, 7.34, 0.19, "42534B", metal)
		local coat = if x < 0 then "607A8A" else "A76550"
		local head = box("DisplayHead", x, 5.94, 7.60, 0.90, 1.06, 0.83, "D7C4A3", wood)
		head.Shape = Enum.PartType.Ball
		for _, dir in { -1, 1 } do
			box(
				"MannequinSleeve",
				x + dir * 1.05,
				4.17,
				7.60,
				0.54,
				1.46,
				0.69,
				coat,
				fabric,
				dir * 13
			)
			box(
				"MannequinHand",
				x + dir * 1.22,
				3.35,
				7.6,
				0.37,
				0.51,
				0.43,
				"D7C4A3",
				wood,
				dir * 13
			)
			box("TailoredLeg", x + dir * 0.43, 2.13, 7.60, 0.69, 1.58, 0.78, "435353", fabric)
		end
		box("DisplayBelt", x, 3.23, 7.64, 1.56, 0.19, 0.82, "6E5546", Enum.Material.Leather)
	end
	for n, x in { -9, 7 } do
		for i = -2, 2 do
			local shade = ({ "C18F71", "778E84", "B6A3A2", "647C94", "D1B57F" })[(i + n + 4) % 5 + 1]
			for _, dir in { -1, 1 } do
				box(
					"HangerShoulder",
					x + i * 1.24 + dir * 0.25,
					4.92,
					-4.60,
					0.66,
					0.09,
					0.14,
					"A88E70",
					wood,
					-dir * 22
				)
				box(
					"ShirtSleeve",
					x + i * 1.24 + dir * 0.48,
					4.35,
					-4.57,
					0.35,
					0.73,
					0.42,
					shade,
					fabric,
					dir * 16
				)
			end
		end
	end
	details.Parent = m
end
function W.boutique(parent: Instance, cf: CFrame)
	if parent:FindFirstChild("RucheyAtelier") then
		W.finishBoutique(parent.RucheyAtelier)
		return parent.RucheyAtelier
	end
	local m = Instance.new("Model")
	m.Name = "RucheyAtelier"
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local function box(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		color: string,
		mat: Enum.Material?,
		solid: boolean?
	)
		return part(m, name, cf * CFrame.new(x, y, z), V(w, h, d), color, mat, solid)
	end
	local wood = Enum.Material.WoodPlanks
	local metal = Enum.Material.Metal
	local rock = Enum.Material.Brick
	box("ShopFloor", 0, 0.22, 0, 31, 0.44, 22, "B8A695", Enum.Material.Concrete, true)
	box("BackBrick", 0, 5, -10.5, 31, 10, 0.7, "AD796A", rock, true)
	box("WestBrick", -15.1, 5, 0, 0.8, 10, 22, "BA8270", rock, true)
	box("EastBrick", 15.1, 5, 0, 0.8, 10, 22, "BA8270", rock, true)
	for _, x in { -14.6, -5.4, 3.1, 14.6 } do
		box("Pilaster", x, 4.6, 10.45, 0.72, 8.6, 0.87, "E2C9AA", rock, true)
	end
	for _, x in { -10, 8.8 } do
		local pane = box(
			"ShopWindow",
			x,
			4.65,
			10.46,
			if x < 0 then 8.6 else 10.7,
			7.45,
			0.15,
			"A0C9C9",
			Enum.Material.Glass,
			true
		)
		pane.Transparency = 0.72
		box("Sill", x, 0.91, 10.5, if x < 0 then 9.4 else 11.6, 0.9, 0.85, "7E6558", rock, true)
		box("Transom", x, 6.94, 10.54, if x < 0 then 9.1 else 11.3, 0.19, 0.21, "424C49", metal)
	end
	box("Fascia", 0, 9.55, 10.65, 31, 1.7, 1.0, "326C68", wood, true)
	box("Roof", 0, 10.85, 0, 32, 0.94, 23, "55564D", metal, true)
	for _, x in { -12, -4, 4, 12 } do
		local awning = box(
			"Awning",
			x,
			8.4,
			12.0,
			7.9,
			0.28,
			3.3,
			if x == -4 or x == 12 then "C99575" else "E6C8A2",
			Enum.Material.Fabric
		)
		awning.CFrame *= CFrame.Angles(math.rad(8), 0, 0)
	end
	local nameplate = box("AtelierSign", -0.8, 9.57, 11.22, 16, 1.35, 0.16, "326C68", wood)
	signs(nameplate, { Text.source("PX.Store.Clothes") })
	for _, x in { -10, 7.9 } do
		box("DisplayPedestal", x, 0.90, 7.6, 5, 0.8, 2.4, "A28A71", wood)
		box("DummyPost", x, 2.65, 7.6, 0.25, 3.5, 0.25, "8E806D", metal)
		local torso = box(
			"DressForm",
			x,
			4.15,
			7.6,
			2.34,
			2.28,
			1.08,
			if x < 0 then "607A8A" else "A76550",
			Enum.Material.Fabric
		)
		torso.Shape = Enum.PartType.Ball
		local head = box("NeckBlock", x, 5.47, 7.6, 0.62, 0.62, 0.61, "CBB89D", wood)
		head.Shape = Enum.PartType.Ball
	end
	for n, x in { -9, 7 } do
		box("Rail", x, 5.5, -4.6, 7.8, 0.12, 0.13, "776955", metal)
		for _, dx in { -3.8, 3.8 } do
			box("RailFoot", x + dx, 2.95, -4.6, 0.15, 5.1, 0.15, "776955", metal)
		end
		for i = -2, 2 do
			local shade = ({ "C18F71", "778E84", "B6A3A2", "647C94", "D1B57F" })[(i + n + 4) % 5 + 1]
			box("Garment", x + i * 1.24, 3.67, -4.6, 1.05, 2.65, 0.40, shade, Enum.Material.Fabric)
			box("Hang", x + i * 1.24, 5.16, -4.6, 0.11, 0.54, 0.11, "7D7063", metal)
		end
	end
	box("ChangingBench", 10, 1.52, -7.7, 5, 0.32, 2.7, "AC8967", wood, true)
	local mirror = box("Mirror", 12.7, 4.7, -9.96, 3.2, 6.9, 0.15, "A5BEBF", Enum.Material.Glass)
	mirror.Reflectance = 0.33
	local counter = box("Counter", -11.2, 1.95, 0.1, 6.2, 3.05, 2.4, "597F76", wood, true)
	tag(m, counter.CFrame * CFrame.new(0, 1.6, 1.6), "Clothes", nil)
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Brightness = 1.25
	light.Range = 20
	light.Color = Color3.fromRGB(255, 231, 203)
	light.Parent = m.Roof
	m.WorldPivot = cf
	m.Parent = parent
	W.finishBoutique(m)
	return m
end
return W
