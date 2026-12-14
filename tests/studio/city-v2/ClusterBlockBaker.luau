--!strict
-- Offline assembly of a closed city block from audited Creator Store templates.
local Baker = {}
function Baker.build(layout: any, registry: any): any
	local Run = game:GetService("RunService")
	assert(Run:IsStudio() and not Run:IsRunning() and game.GameId == 0, "Unpublished Edit only")
	local storage = game:GetService("ServerStorage")
	local art, legacy = storage.ClusterArtTemplates, storage.CreatorStoreTemplates
	local previous = workspace:FindFirstChild("CityV2Cluster")
	if previous then
		previous:Destroy()
	end
	local root = Instance.new("Model")
	root.Name, root.Parent = "CityV2Cluster", workspace
	root:SetAttribute("LayoutRevision", layout.revision)
	root:SetAttribute("BlockCoverage", layout.cluster.coverage)
	local navy, cream, blue =
		Color3.fromRGB(32, 48, 69), Color3.fromRGB(232, 223, 205), Color3.fromRGB(47, 107, 255)
	local function part(
		parent: Instance,
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material?,
		collide: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch =
			true, collide == true, collide == true, false
		p.CastShadow = collide == true
		p.TopSurface, p.BottomSurface, p.Parent =
			Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, parent
		return p
	end
	local function sign(
		parent: Instance,
		value: string,
		frame: CFrame,
		width: number,
		height: number?,
		color: Color3?
	): BasePart
		local p =
			part(parent, "Sign", Vector3.new(width, height or 2.5, 0.15), frame, color or navy)
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.Active, gui.SizingMode, gui.PixelsPerStud =
			Enum.NormalId.Front, false, Enum.SurfaceGuiSizingMode.PixelsPerStud, 60
		gui.LightInfluence = 0
		gui.Parent = p
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.Text, label.TextScaled =
			UDim2.fromScale(1, 1), 1, value, true
		label.TextColor3 = Color3.fromRGB(255, 247, 220)
		label.FontFace =
			Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
		label.Parent = gui
		return p
	end
	local function place(name: string, parent: Instance, frame: CFrame, scale: number?): Model
		local source = (art:FindFirstChild(name) or legacy:FindFirstChild(name)) :: Model
		assert(source, name)
		local m = source:Clone()
		m:ScaleTo(source:GetScale() * (scale or 1))
		local bb, size = m:GetBoundingBox()
		local ground = bb * CFrame.new(0, -size.Y / 2, 0)
		m:PivotTo(frame * ground:Inverse() * m:GetPivot())
		for _, p in m:GetDescendants() do
			assert(not p:IsA("LuaSourceContainer") and not p:IsA("Tool"), "Unsafe visual template")
			if p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
				p.CastShadow = p.Size.Magnitude > 15
			end
		end
		m.Parent = parent
		return m
	end
	local function localLight(
		parent: Instance,
		frame: CFrame,
		range: number,
		brightness: number,
		indoor: boolean?
	): PointLight
		local anchor = part(parent, "LightAnchor", Vector3.one * 0.1, frame, Color3.new(1, 1, 1))
		anchor.Transparency = 1
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Shadows, light.Color =
			range,
			brightness,
			false,
			if indoor then Color3.fromRGB(230, 240, 255) else Color3.fromRGB(255, 222, 172)
		light.Enabled = false -- The client selects at most twelve, including indoor fixtures.
		light:SetAttribute("ClusterLight", true)
		light:SetAttribute("Indoor", indoor == true)
		light.Parent = anchor
		return light
	end
	local function mergeBlockTrim(model: Model)
		local groups: { [string]: { BasePart } } = {}
		for _, p in model:GetChildren() do
			if p:IsA("Part") and p.Shape == Enum.PartType.Block and #p:GetChildren() == 0 then
				local key = p.Color:ToHex() .. p.Material.Name .. tostring(p.Transparency)
				groups[key] = groups[key] or {}
				table.insert(groups[key], p)
			end
		end
		for _, parts in groups do
			if #parts > 1 then
				local first = table.remove(parts, 1) :: BasePart
				local union = first:UnionAsync(
					parts,
					Enum.CollisionFidelity.Box,
					Enum.RenderFidelity.Automatic
				)
				union.Name, union.UsePartColor = "BakedTrim", true
				union.Anchored, union.CanCollide, union.CanQuery, union.CanTouch =
					true, false, false, false
				union.Parent = model
				first:Destroy()
				for _, p in parts do
					p:Destroy()
				end
			end
		end
	end
	local ground = Instance.new("Model")
	ground.Name, ground.Parent = "Ground", root
	for key, material in
		{
			pavingRects = Enum.Material.Concrete,
			asphaltRects = Enum.Material.Asphalt,
			gardenRects = Enum.Material.Grass,
		}
	do
		for i, rectangle in layout.cluster[key] do
			local x0, z0, x1, z1 = table.unpack(rectangle)
			local y = if key == "asphaltRects" then 1 else 1.8
			local p = part(
				ground,
				key .. i,
				Vector3.new(x1 - x0, 0.4, z1 - z0),
				CFrame.new((x0 + x1) / 2, y - 0.2, (z0 + z1) / 2),
				if key == "asphaltRects"
					then Color3.fromRGB(102, 108, 111)
					elseif key == "gardenRects" then Color3.fromRGB(89, 118, 67)
					else Color3.new(1, 1, 1),
				material,
				true
			)
			if key ~= "gardenRects" then
				p.MaterialVariant = if key == "pavingRects"
					then "SamaraPavingB2"
					else "SamaraAsphaltB2"
			end
		end
	end
	-- Restore the accepted Terrain first; the block patch has no effect on roads.
	local baseline = storage.CityV2TerrainRegion :: TerrainRegion
	local min = baseline:GetAttribute("MinCell") :: Vector3
	workspace.Terrain:PasteRegion(baseline, Vector3int16.new(min.X, min.Y, min.Z), true)
	workspace.Terrain:FillBlock(
		CFrame.new(-744, -5, -613),
		Vector3.new(480, 22, 322),
		Enum.Material.Air
	)
	workspace.Terrain:FillBlock(
		CFrame.new(-744, -12, -613),
		Vector3.new(480, 10, 322),
		Enum.Material.Rock
	)
	local buildings: { [string]: Model } = {}
	local function assemble(row: any, interactive: boolean)
		local frame = CFrame.new(table.unpack(row.center)) * CFrame.Angles(0, math.rad(row.yaw), 0)
		local size = Vector3.new(table.unpack(row.size))
		local m = Instance.new("Model")
		m.Name, m.ModelStreamingMode, m.Parent = row.id, Enum.ModelStreamingMode.Atomic, root
		m:SetAttribute("SourceTemplate", row.template)
		m:SetAttribute("CityPlaceId", row.id)
		m:SetAttribute("Floors", row.floors)
		local render = place(row.template, m, frame, row.scale)
		render.Name = "Render"
		if row.id == "Station" then
			for _, p in render:GetChildren() do
				if p:IsA("BasePart") then
					local pos = frame:PointToObjectSpace(p.Position)
					if
						p.Color.G > p.Color.R * 1.25
						or (pos.Y > 24 and p.Size.X < 2 and p.Size.Z < 2 and p.Size.Y > 8)
					then
						p:Destroy() -- donor roof shrubs and unfinished upright posts
					else
						p.Color, p.Material = Color3.fromRGB(213, 204, 183), Enum.Material.Limestone
					end
				end
			end
			-- The donor's stone mouldings overlap each other coplanarly. Bake a
			-- single CSG shell offline, retaining our separate doorway collision.
			local stones: { BasePart } = {}
			for _, p in render:GetChildren() do
				if p:IsA("Part") and not p:FindFirstChildOfClass("SpecialMesh") then
					table.insert(stones, p)
				end
			end
			local first = table.remove(stones, 1) :: BasePart
			local merged =
				first:UnionAsync(stones, Enum.CollisionFidelity.Box, Enum.RenderFidelity.Automatic)
			merged.Name, merged.UsePartColor = "StoneHall", true
			merged.Anchored, merged.CanCollide, merged.CanQuery, merged.CanTouch =
				true, false, false, false
			merged.Parent = render
			first:Destroy()
			for _, p in stones do
				p:Destroy()
			end
		end
		local x = if row.passage then 0 else row.doorX
		local width = if row.passage then 14 else 11.4
		local function box(
			name: string,
			dimensions: Vector3,
			position: Vector3,
			color: Color3,
			material: Enum.Material?,
			collide: boolean?
		): Part
			return part(m, name, dimensions, frame * CFrame.new(position), color, material, collide)
		end
		if interactive or row.passage then
			-- Imported mesh walls are often non-manifold. Remove only the native
			-- door module around the chosen opening; never stretch a mesh or CSG
			-- a non-manifold donor into missing geometry.
			for _, p in render:GetChildren() do
				if p:IsA("BasePart") then
					local pos = frame:PointToObjectSpace(p.Position)
					local path = p:GetAttribute("SourcePath") or ""
					if
						path:find("Bldg_Doors")
						or (
							pos.Y < 12
							and math.abs(pos.X - x) < width * 0.5 + 4
							and pos.Z < -size.Z / 2 + 12
							and (path:find("_Door_") or row.passage)
						)
					then
						p:Destroy()
					end
				end
			end
			local floor = box(
				"Floor",
				Vector3.new(size.X - 0.4, 0.3, size.Z - 0.4),
				Vector3.new(0, 0.05, 0),
				cream,
				Enum.Material.Marble,
				true
			)
			floor.CastShadow = false
			box(
				"Ceiling",
				Vector3.new(size.X - 0.5, 0.35, size.Z - 0.5),
				Vector3.new(0, 13.4, 0),
				Color3.fromRGB(232, 232, 224),
				Enum.Material.SmoothPlastic,
				true
			)
			box(
				"RearWall",
				Vector3.new(size.X - 0.5, 13, 0.4),
				Vector3.new(0, 6.5, size.Z / 2 - 0.25),
				cream,
				Enum.Material.Plaster,
				true
			)
			for _, side in { -1, 1 } do
				box(
					"InteriorWall",
					Vector3.new(0.4, 13, size.Z - 0.9),
					Vector3.new(side * (size.X / 2 - 0.25), 6.5, -0.2),
					cream,
					Enum.Material.Plaster,
					true
				)
				local length = if side == -1
					then x - width / 2 + size.X / 2
					else size.X / 2 - x - width / 2
				local center = if side == -1
					then -size.X / 2 + length / 2
					else size.X / 2 - length / 2
				local wall = box(
					"FrontCollision",
					Vector3.new(math.max(0.1, length), 12, 0.3),
					Vector3.new(center, 6, -size.Z / 2),
					cream,
					Enum.Material.Concrete,
					true
				)
				wall.Transparency = 1
				box(
					"DoorPost",
					Vector3.new(0.35, 11.7, 0.7),
					Vector3.new(x + side * (width / 2 + 0.175), 5.85, -size.Z / 2 - 0.1),
					navy,
					Enum.Material.Metal,
					true
				)
			end
			box(
				"DoorLintel",
				Vector3.new(width + 0.7, 1.1, 0.7),
				Vector3.new(x, 12.25, -size.Z / 2 - 0.1),
				cream,
				Enum.Material.Concrete,
				true
			)
			if row.passage then
				-- An open, visible corridor under the upper storeys into the court.
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and (p.Name == "RearWall" or p.Name == "InteriorWall") then
						p:Destroy()
					end
				end
				sign(m, "ВО ДВОР", frame * CFrame.new(0, 12.2, -size.Z / 2 - 0.55), 10, 1.5)
			else
				buildings[row.id] = m
				sign(
					m,
					row.title,
					frame * CFrame.new(x, 12.6, -size.Z / 2 - 0.55),
					math.min(25, size.X - 2),
					2
				)
				place("DoorMat", m, frame * CFrame.new(x, 0.22, -size.Z / 2 + 2), 1.2)
			end
			local upper = box(
				"UpperCollision",
				Vector3.new(size.X - 0.5, math.max(0.1, size.Y - 14), size.Z - 0.5),
				Vector3.new(0, 14 + (size.Y - 14) / 2, 0),
				cream,
				Enum.Material.Concrete,
				true
			)
			upper.Transparency = 1
		else
			local body = box(
				"CorpusCollision",
				Vector3.new(size.X - 0.5, size.Y, size.Z - 0.5),
				Vector3.new(0, size.Y / 2, 0),
				cream,
				Enum.Material.Concrete,
				true
			)
			body.Transparency = 1
			if row.title ~= "" then
				sign(
					m,
					row.title,
					frame * CFrame.new(0, 10, -size.Z / 2 - 0.15),
					math.min(22, size.X - 2),
					2
				)
			end
		end
		-- Light the donor's actual glass meshes, never rectangles floating off
		-- a facade. Frames/walls keep their original material and texture.
		local glassIndex = 0
		for _, p in render:GetChildren() do
			if
				p:IsA("MeshPart")
				and p.Name:match("_glass$")
				and frame:PointToObjectSpace(p.Position).Y > 14
			then
				glassIndex += 1
				if glassIndex % 3 == 0 then
					p:SetAttribute("NightGlass", true)
				end
			end
		end
		mergeBlockTrim(render)
		task.wait()
	end
	for _, row in layout.cluster.sites do
		assemble(row, true)
	end
	for _, row in layout.cluster.infill do
		assemble(row, false)
	end
	-- Finish the selected broad classical hall with a rectangular clock tower.
	local station = registry.Sites.Station
	local tower = place(
		"ClockTower",
		buildings.Station,
		station.Frame * CFrame.new(0, station.Size.Y - 3, 0),
		1.2
	)
	local towerBB, towerSize = tower:GetBoundingBox()
	local tip = towerBB.Position + Vector3.new(0, towerSize.Y / 2, 0)
	for _, p in tower:GetChildren() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Plastic then
			p:Destroy()
		end
	end
	for _, side in { -1, 1 } do
		local roof = Instance.new("WedgePart")
		roof.Name, roof.Size = "HallRoof", Vector3.new(station.Size.X + 1, 7, station.Size.Z / 2)
		roof.CFrame = station.Frame
			* CFrame.new(0, 30.5, side * station.Size.Z / 4)
			* CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
		roof.Anchored, roof.CanCollide, roof.CanQuery, roof.CanTouch = true, false, false, false
		roof.Color, roof.Material, roof.Parent = navy, Enum.Material.Metal, buildings.Station
	end
	for _, side in { -1, 1 } do
		local cf = CFrame.new(tip + Vector3.new(0, -5, side * (towerSize.Z / 2 + 0.1)))
			* CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
		local bezel = part(
			tower,
			"ClockBezel",
			Vector3.new(0.25, 8.5, 8.5),
			cf * CFrame.Angles(0, math.pi / 2, 0),
			Color3.fromRGB(194, 174, 112),
			Enum.Material.Metal
		)
		bezel.Shape = Enum.PartType.Cylinder
		local clock = part(
			tower,
			"ClockFace",
			Vector3.new(0.12, 7.8, 7.8),
			cf * CFrame.new(0, 0, -0.21) * CFrame.Angles(0, math.pi / 2, 0),
			Color3.fromRGB(255, 239, 199),
			Enum.Material.Neon
		)
		clock.Shape = Enum.PartType.Cylinder
		for i = 0, 11 do
			local angle = i * math.pi / 6
			part(
				tower,
				"ClockTick",
				Vector3.new(0.18, 0.52, 0.06),
				cf
					* CFrame.new(math.sin(angle) * 3.2, math.cos(angle) * 3.2, -0.31)
					* CFrame.Angles(0, 0, -angle),
				navy
			)
		end
		part(tower, "MinuteHand", Vector3.new(0.2, 2.7, 0.08), cf * CFrame.new(0, 1.2, -0.4), navy)
		part(tower, "HourHand", Vector3.new(2.1, 0.25, 0.08), cf * CFrame.new(0.9, 0, -0.51), navy)
	end
	local roof = part(
		tower,
		"TowerRoof",
		Vector3.new(towerSize.X + 1, 0.8, towerSize.Z + 1),
		CFrame.new(tip + Vector3.new(0, 0.4, 0)),
		navy,
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "SpireRoof"
		wedge.Size = Vector3.new(towerSize.X, 10, towerSize.Z / 2)
		wedge.CFrame = CFrame.new(tip + Vector3.new(0, 5, side * towerSize.Z / 4))
			* CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.Material = Enum.Material.Metal
		wedge.Color = navy
		wedge.Parent = tower
	end
	part(
		tower,
		"Spire",
		Vector3.new(0.45, 13, 0.45),
		CFrame.new(tip + Vector3.new(0, 15, 0)),
		Color3.fromRGB(194, 174, 112),
		Enum.Material.Metal
	)
	roof.CastShadow = true
	-- CivicService's original mechanics and prompts are transferred unchanged.
	local temp = Instance.new("Model")
	temp.Name = "CivicTransferSource"
	temp.Parent = workspace
	local origins = {
		Passport = Vector3.new(-3, 1, 391),
		Bank = Vector3.new(-45, 1, 119),
		PhoneShop = Vector3.new(403, 1, 99),
	}
	local dummy: any = { model = temp, locations = origins, prompts = {} }
	for id in origins do
		local p = Instance.new("ProximityPrompt")
		p.Parent = temp
		dummy.prompts[id] = p
	end
	local scene = require(game.ServerScriptService.Server.world.CivicScenes).create(dummy)
	local function transfer(object: Model, id: string)
		local site = registry.Sites[id]
		-- CivicScenes updates the shared origins table to the display's +17
		-- datum. Subtracting that offset again would move the prompt 17 studs.
		local target = site.Desk
		local delta = CFrame.new(target) * site.Frame.Rotation * CFrame.new(-origins[id])
		object:PivotTo(delta * object:GetPivot())
		object.Parent = buildings[id]
	end
	for name, id in
		{
			PassportStudio = "Passport",
			BankService = "Bank",
			BankReception = "Bank",
			StreetATM = "Bank",
			PhoneStoreDisplay = "PhoneShop",
		}
	do
		local object = scene.Root:FindFirstChild(name)
		if object and object:IsA("Model") then
			transfer(object, id)
		end
	end
	for _, visual in scene.Root:GetChildren() do
		if visual.Name == "CivicTerminal" and visual:IsA("Model") then
			local bb = visual:GetBoundingBox()
			local oldBank, oldATM = origins.Bank, origins.Bank + Vector3.new(-11, 0, -14)
			local isATM = (bb.Position - oldATM).Magnitude < (bb.Position - oldBank).Magnitude
			local target = if isATM
				then registry.Sites.Bank.Frame:PointToWorldSpace(Vector3.new(-24, 0, -28))
				else registry.Sites.Bank.Desk
			visual:PivotTo(
				CFrame.new(target)
					* registry.Sites.Bank.Frame.Rotation
					* CFrame.new(-(if isATM then oldATM else oldBank))
					* visual:GetPivot()
			)
			visual.Name = if isATM then "ATMVisual" else "TicketTerminalVisual"
			visual.Parent = buildings.Bank
		end
	end
	local atm = buildings.Bank:FindFirstChild("StreetATM") :: Model?
	if atm then
		local body = atm:FindFirstChild("ATMBody") :: BasePart
		atm:PivotTo(
			atm:GetPivot()
				+ (
					registry.Sites.Bank.Frame:PointToWorldSpace(Vector3.new(-24, 2.2, -28))
					- body.Position
				)
		)
	end
	for _, p in buildings.Passport.PassportStudio:GetDescendants() do
		if p:IsA("BasePart") then
			if p.Name == "PassportConsole" or p.Name == "PassportScreen" then
				p.Transparency = 1
				p.CanCollide = false
				for _, g in p:GetChildren() do
					if g:IsA("SurfaceGui") then
						g.Enabled = false
					end
				end
			elseif p.Name == "PhotoBackdrop" then
				p.Material = Enum.Material.Fabric
				p.Color = Color3.fromRGB(177, 206, 213)
			elseif p.Name == "BackdropLeg" or p.Name == "BackdropRail" then
				p.Color = Color3.fromRGB(48, 57, 64)
				p.Material = Enum.Material.Metal
				if p.Name == "BackdropLeg" then
					local localPosition =
						registry.Sites.Passport.Frame:PointToObjectSpace(p.Position)
					p.Position += registry.Sites.Passport.Frame:VectorToWorldSpace(
						Vector3.new(if localPosition.X > 0 then 0.15 else -0.15, 0, 0)
					)
				end
			elseif p.Name == "CameraLens" then
				p.Material = Enum.Material.Glass
				p.Color = Color3.fromRGB(29, 42, 54)
			end
		end
	end
	for _, p in buildings.Bank:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Counter" or p.Name == "CounterTop") then
			p.Transparency = 1
		end
	end
	local phones = game.ReplicatedStorage:FindFirstChild("CivicPhoneModels")
	if phones then
		phones.Parent = storage
	end
	temp:Destroy()
	-- Fully furnished, walkable civic rooms. Clear central corridors remain >=6.
	for _, id in { "Passport", "Bank" } do
		local site, m = registry.Sites[id], buildings[id]
		local frame, size = site.Frame, site.Size
		-- Back-office workstation and a rug leave the centre aisle open.
		place(
			"BankReception",
			m,
			frame * CFrame.new(-8, 0.2, size.Z / 2 - 7) * CFrame.Angles(0, math.pi / 2, 0),
			1
		)
		place("PaddedChair", m, frame * CFrame.new(-8, 0.2, size.Z / 2 - 3), 1)
		place("DoorMat", m, frame * CFrame.new(-8, 0.21, size.Z / 2 - 9), 2)
		for _, side in { -1, 1 } do
			part(
				m,
				"WallSkirting",
				Vector3.new(0.12, 2, size.Z - 1),
				frame * CFrame.new(side * (size.X / 2 - 0.55), 1, 0),
				Color3.fromRGB(99, 128, 131),
				Enum.Material.Wood
			)
		end
		for _, z in { -size.Z / 2 + 8, -3, 8 } do
			place(
				"WaitingBench",
				m,
				frame * CFrame.new(size.X / 2 - 3, 0.2, z) * CFrame.Angles(0, -math.pi / 2, 0),
				1.1
			)
		end
		for _, z in { -size.Z / 2 + 6, size.Z / 2 - 5 } do
			place("Potted_Planter_A", m, frame * CFrame.new(-size.X / 2 + 3, 0.2, z), 0.9)
		end
		sign(
			m,
			"ИНФОРМАЦИЯ\nДокументы · помощь · вопросы",
			frame * CFrame.new(9, 7, size.Z / 2 - 0.6),
			10,
			5
		)
		for _, z in { -size.Z / 4, size.Z / 4 } do
			local fixture = part(
				m,
				"CeilingFixture",
				Vector3.new(8, 0.15, 2.2),
				frame * CFrame.new(0, 13.15, z),
				Color3.fromRGB(255, 247, 220),
				Enum.Material.Neon
			)
			localLight(m, fixture.CFrame - Vector3.new(0, 0.4, 0), 36, 0.55, true)
		end
		local cooler = frame * CFrame.new(-size.X / 2 + 3, 0.2, -size.Z / 2 + 20)
		part(
			m,
			"WaterCooler",
			Vector3.new(2, 3.5, 2),
			cooler * CFrame.new(0, 1.75, 0),
			Color3.fromRGB(218, 224, 224),
			Enum.Material.Metal,
			true
		)
		local bottle = part(
			m,
			"CoolerBottle",
			Vector3.new(1.5, 2.4, 1.5),
			cooler * CFrame.new(0, 4.7, 0),
			Color3.fromRGB(108, 173, 208),
			Enum.Material.Glass
		)
		bottle.Shape = Enum.PartType.Cylinder
		bottle.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
		bottle.Transparency = 0.25
		part(
			m,
			"CoolerTap",
			Vector3.new(0.15, 0.25, 0.35),
			cooler * CFrame.new(0.4, 2, -1.1),
			blue,
			Enum.Material.Metal
		)
		local poster = frame
			* CFrame.new(-size.X / 2 + 0.7, 7, size.Z / 2 - 10)
			* CFrame.Angles(0, -math.pi / 2, 0)
		sign(
			m,
			if id == "Passport"
				then "ТВОЯ НОВАЯ ЖИЗНЬ\nПаспорт · фото · готово"
				else "БЕРЕГ\nКарта для твоих планов",
			poster,
			8,
			6,
			blue
		)
	end
	local pass = registry.Sites.Passport
	place(
		"BankReception",
		buildings.Passport,
		pass.Frame * CFrame.new(-10, 0.2, -1) * CFrame.Angles(0, math.pi, 0),
		0.8
	)
	sign(
		buildings.Passport,
		"ПРИЁМ ДОКУМЕНТОВ",
		pass.Frame * CFrame.new(-10, 8, 3),
		13,
		1.6
	)
	for _, side in { -1, 1 } do
		local softbox = pass.Frame * CFrame.new(side * 5, 6, 1)
		part(
			buildings.Passport,
			"PhotoSoftbox",
			Vector3.new(2.5, 3.5, 0.5),
			softbox,
			navy,
			Enum.Material.Metal
		)
		part(
			buildings.Passport,
			"PhotoDiffuser",
			Vector3.new(2.2, 3.2, 0.08),
			softbox * CFrame.new(0, 0, -0.3),
			Color3.fromRGB(255, 251, 236),
			Enum.Material.Neon
		)
		part(
			buildings.Passport,
			"SoftboxStand",
			Vector3.new(0.15, 5, 0.15),
			softbox * CFrame.new(0, -2.5, 0),
			navy,
			Enum.Material.Metal
		)
		localLight(buildings.Passport, softbox, 14, 0.35, true)
	end
	local bank = registry.Sites.Bank
	local partition = part(
		buildings.Bank,
		"PrivacyPartition",
		Vector3.new(0.15, 6, 9),
		bank.Frame * CFrame.new(5, 3, 8),
		Color3.fromRGB(156, 199, 200),
		Enum.Material.Glass
	)
	partition.Transparency = 0.45
	place(
		"PaddedChair",
		buildings.Bank,
		bank.Frame * CFrame.new(1, 0.2, 9) * CFrame.Angles(0, math.pi / 2, 0),
		1
	)
	-- Courier counter is a real fitted shop counter, with the existing prompt.
	local depot, df = buildings.Depot, registry.Sites.Depot.Frame
	local desk = registry.Sites.Depot.Desk
	place("BankReception", depot, CFrame.new(desk) * df.Rotation, 0.8)
	local pickup = part(
		depot,
		"PickupCounter",
		Vector3.new(10, 3, 3),
		CFrame.new(desk + Vector3.new(0, 1.5, 0)) * df.Rotation,
		Color3.fromRGB(184, 86, 53),
		Enum.Material.Wood,
		true
	)
	pickup.Transparency = 1
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Depot"
	prompt.ActionText = "Устроиться курьером"
	prompt.ObjectText = "Дудо Пицца"
	prompt.KeyboardKeyCode = Enum.KeyCode.F
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = pickup
	for i = 1, 3 do
		part(
			depot,
			"PizzaBox",
			Vector3.new(2, 0.3, 2),
			CFrame.new(desk) * df.Rotation * CFrame.new(-3 + i * 2, 3.5, 0),
			Color3.fromRGB(221, 182, 127),
			Enum.Material.Cardboard
		)
	end
	sign(
		depot,
		"ГОРЯЧАЯ ПИЦЦА\nКурьеры — сюда",
		df * CFrame.new(12, 7, 8),
		10,
		5,
		Color3.fromRGB(171, 71, 43)
	)
	for _, id in { "PhoneShop", "Depot" } do
		local site = registry.Sites[id]
		localLight(buildings[id], site.Frame * CFrame.new(0, 12, 0), 35, 2.1, true)
	end
	-- Street fixtures are real mesh lamps. Only their lights are budgeted locally.
	for _, coords in
		{
			{ -733, -627 },
			{ -657, -627 },
			{ -733, -573 },
			{ -657, -573 },
			{ -977, -716 },
			{ -977, -638 },
			{ -977, -558 },
			{ -977, -485 },
			{ -526, -716 },
			{ -526, -638 },
			{ -526, -558 },
			{ -526, -485 },
			{ -700, -750 },
			{ -850, -750 },
			{ -600, -750 },
			{ -700, -475 },
			{ -850, -475 },
			{ -600, -475 },
		}
	do
		local x, z = table.unpack(coords)
		local lamp = place("RoadLamp", root, CFrame.new(x, 1.8, z), 0.55)
		localLight(lamp, CFrame.new(x, 20, z), 60, 3, false)
	end
	for _, side in { -1, 1 } do
		localLight(
			buildings.Station,
			station.Frame * CFrame.new(side * 50, 8, -station.Size.Z / 2 - 2),
			60,
			3,
			false
		)
	end
	for _, coords in { { -745, -619 }, { -650, -612 }, { -745, -578 }, { -650, -578 } } do
		local x, z = table.unpack(coords)
		place("ParkBench", root, CFrame.new(x, 1.8, z) * CFrame.Angles(0, math.pi / 2, 0), 0.65)
		place("GarbageBin", root, CFrame.new(x, 1.8, z + 4), 0.12)
	end
	for _, x in { -717, -671 } do
		place("StreetTree14", root, CFrame.new(x, 1.8, -602), 0.45)
		for _, z in { -610, -600, -590 } do
			place("Potted_Planter_A", root, CFrame.new(x, 1.8, z), 1.1)
		end
	end
	for _, coords in { { -878, -532 }, { -839, -532 }, { -611, -541 }, { -595, -541 } } do
		place("StreetTree14", root, CFrame.new(coords[1], 1.8, coords[2]), 0.65)
	end
	place("BusShelter", root, CFrame.new(-972, 1.8, -508) * CFrame.Angles(0, math.pi / 2, 0), 1.5)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "ClusterSpawn"
	spawn.Size = Vector3.new(6, 0.2, 6)
	spawn.CFrame = CFrame.lookAt(registry.Spawn, registry.LookAt)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = root
	local cells = baseline.SizeInCells
	for _, m in root:GetDescendants() do
		if
			m:IsA("Model")
			and (
				m.Name == "TicketTerminalVisual"
				or m.Name == "ATMVisual"
				or m.Name:match("^Display_")
			)
		then
			mergeBlockTrim(m)
		end
	end
	local region = workspace.Terrain:CopyRegion(
		Region3int16.new(
			Vector3int16.new(min.X, min.Y, min.Z),
			Vector3int16.new(min.X + cells.X - 1, min.Y + cells.Y - 1, min.Z + cells.Z - 1)
		)
	)
	region.Name = "CityV2TerrainRegion"
	region:SetAttribute("MinCell", min)
	region:SetAttribute("Revision", layout.revision)
	return { model = root, phones = phones, terrain = region }
end
return Baker
