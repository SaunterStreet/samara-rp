--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Text = require(Replicated.Shared.localization.Text)
local Business = require(script.Parent.Parent.game.BusinessService)
local Rules = require(script.Parent.Parent.game.BusinessRules)
local Stands = {}
local wood = Color3.fromRGB(127, 89, 60)
local ivory = Color3.fromRGB(237, 224, 195)
local teal = Color3.fromRGB(56, 110, 103)
local coral = Color3.fromRGB(189, 104, 78)
local amber = Color3.fromRGB(213, 167, 82)
local colors = { coral, teal, amber, Color3.fromRGB(95, 141, 172), Color3.fromRGB(151, 105, 153) }
local function block(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material?,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery =
		name, true, collide == true, false, collide == true
	p.CFrame, p.Size, p.Material, p.Color = cf, size, material or Enum.Material.Wood, color
	p.Parent = parent
	return p
end
local function textBoard(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	caption: string
): TextLabel
	local plaque = block(parent, "Sign", cf, Vector3.new(w, h, 0.15), teal)
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Face, gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence =
		"Lettering", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 40, 0.25
	gui.Parent = plaque
	local t = Instance.new("TextLabel")
	t.Name, t.Text, t.Size, t.Position =
		"Title", caption, UDim2.fromScale(0.94, 0.87), UDim2.fromScale(0.03, 0.06)
	t.Font, t.TextColor3, t.TextScaled, t.TextWrapped, t.BackgroundTransparency =
		Enum.Font.GothamBold, ivory, true, true, 1
	t.Parent = gui
	return t
end
local function counter(
	parent: Instance,
	id: string,
	cf: CFrame,
	color: Color3
): (Model, BasePart, TextLabel)
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = id, Enum.ModelStreamingMode.Atomic
	local top = block(
		m,
		"Counter",
		cf * CFrame.new(0, 2.8, 0),
		Vector3.new(7, 0.32, 3.5),
		wood,
		Enum.Material.WoodPlanks,
		true
	)
	for _, x in { -3, 3 } do
		for _, z in { -1.3, 1.3 } do
			block(m, "Leg", cf * CFrame.new(x, 1.34, z), Vector3.new(0.26, 2.68, 0.26), wood)
		end
		block(m, "Post", cf * CFrame.new(x, 4.8, 1.35), Vector3.new(0.17, 5.4, 0.17), wood)
	end
	block(
		m,
		"Apron",
		cf * CFrame.new(0, 1.65, -1.66),
		Vector3.new(6.9, 1.9, 0.13),
		color,
		Enum.Material.Fabric
	)
	for j = 1, 5 do
		block(
			m,
			"Awning",
			cf * CFrame.new((j - 3) * 1.56, 7.15, 0) * CFrame.Angles(math.rad(-9), 0, 0),
			Vector3.new(1.56, 0.18, 4.7),
			if j % 2 == 0 then ivory else color,
			Enum.Material.Fabric
		)
	end
	local title = textBoard(m, cf * CFrame.new(0, 5.9, 1.26), 5.7, 1.15, Text.source("Fair.Vacant"))
	m.PrimaryPart, m.Parent = top, parent
	return m, top, title
end
local function ground(spawn: Vector3, offset: Vector2, yaw: number): CFrame?
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	local box = OverlapParams.new()
	box.RespectCanCollide = true
	for _, shift in { 0, 3, -3, 6, -6, 9, -9 } do
		local x, z = spawn.X + offset.X + shift, spawn.Z + offset.Y
		local hit = workspace:Raycast(Vector3.new(x, spawn.Y + 9, z), -Vector3.yAxis * 25, ray)
		if not hit or hit.Normal.Y < 0.9 or math.abs(hit.Position.Y - spawn.Y) > 3 then
			continue
		end
		local cf = CFrame.new(hit.Position) * CFrame.Angles(0, math.rad(yaw), 0)
		if
			#workspace:GetPartBoundsInBox(cf * CFrame.new(0, 4, -0.7), Vector3.new(8, 7.35, 6), box)
			== 0
		then
			return cf
		end
	end
	return nil
end
local function goods(m: Model, cf: CFrame, top: BasePart)
	local crate = Instance.new("Folder")
	crate.Name, crate.Parent = "OnSale", m
	local last = ""
	local function paint()
		local id, count =
			top:GetAttribute("FairProduct"), math.min(3, top:GetAttribute("FairStock") or 0)
		local key = tostring(id) .. count
		if key == last then
			return
		end
		last = key
		crate:ClearAllChildren()
		for j = 1, count do
			local at = cf * CFrame.new(j * 1.4 - 2.8, 3.24, -0.1)
			if id == "Bun" or id == "Pie" then
				local p = block(
					crate,
					"Pastry",
					at,
					Vector3.new(1.03, 0.55, if id == "Pie" then 0.58 else 0.89),
					amber,
					Enum.Material.SmoothPlastic
				)
				p.Shape = Enum.PartType.Ball
			elseif id == "Tea" or id == "Juice" then
				local cup = block(
					crate,
					"Cup",
					at * CFrame.Angles(0, 0, math.pi * 0.5),
					Vector3.new(0.7, 0.46, 0.46),
					if id == "Tea" then ivory else coral,
					Enum.Material.SmoothPlastic
				)
				cup.Shape = Enum.PartType.Cylinder
			else
				block(
					crate,
					"Souvenir",
					at * CFrame.Angles(math.rad(-12), math.rad(j * 4), 0),
					Vector3.new(0.85, 0.55, 0.12),
					if id == "Magnet" then teal else coral,
					Enum.Material.Wood
				)
			end
		end
	end
	top:GetAttributeChangedSignal("FairProduct"):Connect(paint)
	top:GetAttributeChangedSignal("FairStock"):Connect(paint)
	paint()
end
function Stands.build(folder: Folder, spawn: Vector3, active: () -> boolean): any
	local offsets = {
		Vector2.new(13, 33),
		Vector2.new(30, 31),
		Vector2.new(47, 33),
		Vector2.new(13, 56),
		Vector2.new(30, 55),
		Vector2.new(47, 56),
	}
	for i, id in Rules.sites do
		local cf =
			ground(spawn, offsets[i], (if i <= 3 then 180 else 0) + ({ -7, 2, 5, 4, -2, -6 })[i])
		if not cf then
			continue
		end
		local m, top, title = counter(folder, "Seller" .. id, cf, colors[(i - 1) % #colors + 1])
		top:SetAttribute("FairSite", id)
		goods(m, cf, top)
		Business.bindFairCounter(id, top, title, active)
	end
	local points = {}
	for i, kind in { "Rings", "Balloons" } do
		local cf = ground(
			spawn,
			if i == 1 then Vector2.new(-17, 34) else Vector2.new(-34, 53),
			if i == 1 then 158 else 14
		)
		if not cf then
			continue
		end
		local m, top, title = counter(folder, kind, cf, if i == 1 then coral else teal)
		title.Text = Text.source("Fair." .. kind)
		if i == 1 then
			for j = 1, 3 do
				block(
					m,
					"Peg" .. j,
					cf * CFrame.new((j - 2) * 1.6, 3.72, -0.2),
					Vector3.new(0.22, 1.55, 0.22),
					colors[j]
				)
			end
			for j = 1, 8 do
				local a = j * math.pi * 0.25
				block(
					m,
					"Ring",
					cf
						* CFrame.new(-2.6 + math.cos(a) * 0.46, 3.04, -0.7 + math.sin(a) * 0.46)
						* CFrame.Angles(0, -a, 0),
					Vector3.new(0.12, 0.12, 0.43),
					ivory,
					Enum.Material.SmoothPlastic
				)
			end
		else
			block(
				m,
				"BalloonBoard",
				cf * CFrame.new(0, 4.43, 0.52),
				Vector3.new(6.1, 2.8, 0.18),
				wood
			)
			for j = 1, 5 do
				local balloon = block(
					m,
					"Balloon" .. j,
					cf * CFrame.new((j - 3) * 1.05, 4.2 + 0.5 * (j % 2), 0.15),
					Vector3.new(0.82, 1.05, 0.78),
					colors[j],
					Enum.Material.SmoothPlastic
				)
				balloon.Shape = Enum.PartType.Ball
			end
		end
		points[kind] = top
	end
	return points
end
return table.freeze(Stands)
