--!strict
-- Edit authoring only. Uses existing audited render donors, never donor code.
local Baker = {}
function Baker.build(layout: any, registry: any): any
	assert(
		game.RunService:IsStudio() and not game.RunService:IsRunning() and game.GameId == 0,
		"Unpublished Edit authoring only"
	)
	local server = game.ServerScriptService.Server
	local templates = game.ServerStorage.CreatorStoreTemplates
	local old = workspace:FindFirstChild("CityV2Cluster")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Model")
	root.Name, root.Parent = "CityV2Cluster", workspace
	root:SetAttribute("LayoutRevision", layout.revision)
	local function part(
		parent: Instance,
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material?,
		collide: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch =
			true, collide == true, collide == true, false
		p.TopSurface, p.BottomSurface, p.Parent =
			Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth, parent
		return p
	end
	local function sign(parent: Instance, value: string, cf: CFrame, width: number, color: Color3)
		local p = part(parent, "Sign", Vector3.new(width, 2.5, 0.18), cf, color)
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.PixelsPerStud, gui.SizingMode, gui.Active =
			Enum.NormalId.Front, 50, Enum.SurfaceGuiSizingMode.PixelsPerStud, false
		gui.Parent = p
		local text = Instance.new("TextLabel")
		text.Size, text.BackgroundTransparency, text.Text, text.TextScaled =
			UDim2.fromScale(1, 1), 1, value, true
		text.TextColor3, text.FontFace =
			Color3.fromRGB(255, 249, 229),
			Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
		text.Parent = gui
		return text
	end
	local function donor(name: string, parent: Instance, cf: CFrame, factor: number): Model
		local source = templates:FindFirstChild(name) :: Model
		assert(source, name)
		local clone = source:Clone()
		clone:ScaleTo(source:GetScale() * factor)
		clone:PivotTo(cf)
		for _, p in clone:GetDescendants() do
			if
				p:IsA("LuaSourceContainer")
				or p:IsA("Tool")
				or p:IsA("Light")
				or p:IsA("SurfaceGui")
				or p:IsA("BillboardGui")
				or p:IsA("PackageLink")
			then
				p:Destroy()
			elseif p:IsA("BasePart") then
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			end
		end
		clone.Parent = parent
		return clone
	end
	local function solidRender(skin: Model)
		-- Remove internal/coplanar donor brick faces while preserving face
		-- colours. Textured mesh donors keep their audited UVs and materials.
		local groups: { [string]: { BasePart } } = {}
		for _, p in skin:GetChildren() do
			if
				p:IsA("BasePart")
				and not p:IsA("MeshPart")
				and not p:FindFirstChildOfClass("SpecialMesh")
			then
				local key = p.Material.Name .. ":" .. tostring(p.Transparency)
				groups[key] = groups[key] or {}
				table.insert(groups[key], p)
			end
		end
		local solids: { BasePart } = {}
		local keys: { string } = {}
		for key in groups do
			table.insert(keys, key)
		end
		table.sort(keys)
		for _, key in keys do
			local members = groups[key]
			if #members < 2 then
				table.insert(solids, members[1])
				continue
			end
			local first = table.remove(members, 1)
			local result = game.GeometryService:UnionAsync(first, members, {
				SplitApart = false,
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
			local color, material, transparency = first.Color, first.Material, first.Transparency
			first:Destroy()
			for _, p in members do
				p:Destroy()
			end
			for _, p in result do
				p.Name = "FacadeSolid"
				p.UsePartColor = false
				p.Material, p.Transparency, p.Color = material, transparency, color
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
				p:SetAttribute("CompiledFacadeSolid", true)
				p.Parent = skin
				table.insert(solids, p)
			end
			task.wait()
		end
		-- Opaque frames own intersections with glazing. No transparent sheet
		-- shares the visible plane of the overlaid frame.
		local opaque: { BasePart } = {}
		for i = #solids, 1, -1 do
			local p = solids[i]
			if p.Transparency >= 0.01 then
				continue
			end
			if #opaque == 0 then
				table.insert(opaque, p)
				continue
			end
			local material, transparency = p.Material, p.Transparency
			local results = game.GeometryService:SubtractAsync(p, opaque, {
				SplitApart = false,
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
			p:Destroy()
			for _, q in results do
				q.Name, q.UsePartColor = "FacadePartition", false
				q.Material, q.Transparency = material, transparency
				q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch = true, false, false, false
				q:SetAttribute("CompiledFacadeSolid", true)
				q.Parent = skin
				table.insert(opaque, q)
			end
		end
		for _, p in solids do
			if p.Transparency > 0.01 and #opaque > 0 then
				local results = game.GeometryService:SubtractAsync(p, opaque, {
					SplitApart = false,
					CollisionFidelity = Enum.CollisionFidelity.Box,
					RenderFidelity = Enum.RenderFidelity.Automatic,
				})
				local material, transparency = p.Material, p.Transparency
				p:Destroy()
				for _, q in results do
					q.Name, q.UsePartColor = "FacadeGlazing", false
					q.Material, q.Transparency = material, transparency
					q.Anchored, q.CanCollide, q.CanQuery, q.CanTouch = true, false, false, false
					q:SetAttribute("CompiledFacadeSolid", true)
					q.Parent = skin
				end
			end
		end
	end
	local buildings: { [string]: Model } = {}
	for _, definition in layout.cluster.sites do
		local site = registry.Sites[definition.id]
		local model = Instance.new("Model")
		model.Name, model.Parent, model.ModelStreamingMode =
			site.Id, root, Enum.ModelStreamingMode.Atomic
		model:SetAttribute("CityPlaceId", site.Id)
		model:SetAttribute("SourceTemplate", site.Template)
		buildings[site.Id] = model
		local frame, size = site.Frame, site.Size
		local color = Color3.fromRGB(definition.color[1], definition.color[2], definition.color[3])
		local temporary: Model? = nil
		local source = templates:FindFirstChild(site.Template) :: Model
		if site.Id == "Station" then
			-- Keep the accepted glass station silhouette from its uploaded native
			-- template. This reuses an existing asset; no new Blender model.
			temporary = require(server.world.MeshLibrary).place(
				site.Template,
				game.ServerStorage,
				CFrame.identity
			)
			source = temporary
		end
		local bb, extent = source:GetBoundingBox()
		local upperSize = if site.Id == "Station"
			then Vector3.new(38, size.Y - 14.2, 38)
			else Vector3.new(size.X, size.Y - 14.2, size.Z)
		local scale = upperSize / extent
		local skin = Instance.new("Model")
		skin.Name, skin.Parent = "Render", model
		local rejected, retained = 0, 0
		for _, original in source:GetDescendants() do
			if not original:IsA("BasePart") then
				continue
			end
			local relative = bb:ToObjectSpace(original.CFrame)
			local center = relative.Position * scale + Vector3.new(0, 14.2 + upperSize.Y / 2, 0)
			local rotation = relative.Rotation
			local function axis(v: Vector3): number
				return Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z)):Dot(scale)
			end
			local dimensions = original.Size
				* Vector3.new(
					axis(rotation.XVector),
					axis(rotation.YVector),
					axis(rotation.ZVector)
				)
			-- Preserve whole donor window/roof meshes above the accessible ground
			-- floor. Cutting by mesh centres tore out entire long facade meshes.
			if dimensions.X * dimensions.Y * dimensions.Z < 0.025 then
				rejected += 1
				continue
			end
			local p = original:Clone()
			p.Size, p.CFrame = dimensions, frame * CFrame.new(center) * rotation
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
			if p:IsA("MeshPart") then
				p.RenderFidelity, p.CollisionFidelity =
					Enum.RenderFidelity.Automatic, Enum.CollisionFidelity.Box
			end
			p.Parent = skin
			retained += 1
		end
		if temporary then
			temporary:Destroy()
		end
		solidRender(skin)
		skin:SetAttribute("RetainedParts", retained)
		skin:SetAttribute("OmittedParts", rejected)
		local function box(
			name: string,
			dimensions: Vector3,
			at: Vector3,
			c: Color3,
			material: Enum.Material?,
			collide: boolean?
		): Part
			return part(model, name, dimensions, frame * CFrame.new(at), c, material, collide)
		end
		box(
			"Floor",
			Vector3.new(size.X - 1, 0.3, size.Z - 1),
			Vector3.new(0, 0.05, 0),
			Color3.fromRGB(223, 216, 202),
			Enum.Material.Marble,
			true
		)
		box(
			"Ceiling",
			Vector3.new(size.X - 1, 0.4, size.Z - 1),
			Vector3.new(0, 14, 0),
			Color3.fromRGB(235, 228, 209),
			Enum.Material.Concrete,
			true
		)
		box(
			"RearWall",
			Vector3.new(size.X - 1, 13.8, 0.5),
			Vector3.new(0, 6.9, size.Z / 2 - 0.25),
			color,
			Enum.Material.Concrete,
			true
		)
		for _, side in { -1, 1 } do
			box(
				"SideWall",
				Vector3.new(0.5, 13.8, size.Z),
				Vector3.new(side * (size.X / 2 - 0.25), 6.9, 0),
				color,
				Enum.Material.Concrete,
				true
			)
			local w = size.X / 2 - 6 - 0.5
			box(
				"WindowSill",
				Vector3.new(w, 1.5, 0.5),
				Vector3.new(side * (6 + w / 2), 0.75, -size.Z / 2 + 0.25),
				color,
				Enum.Material.Concrete,
				true
			)
			local glass = box(
				"ShopWindow",
				Vector3.new(w, 8.8, 0.22),
				Vector3.new(side * (6 + w / 2), 5.9, -size.Z / 2 + 0.25),
				Color3.fromRGB(124, 176, 193),
				Enum.Material.Glass,
				true
			)
			glass.Transparency, glass.Reflectance = 0.55, 0.12
			box(
				"WindowHeader",
				Vector3.new(w, 3.5, 0.5),
				Vector3.new(side * (6 + w / 2), 12.05, -size.Z / 2 + 0.25),
				color,
				Enum.Material.Concrete,
				true
			)
			box(
				"DoorPost",
				Vector3.new(0.3, 10, 0.6),
				Vector3.new(side * 5.85, 5.2, -size.Z / 2),
				Color3.fromRGB(69, 81, 85),
				Enum.Material.Metal,
				true
			)
			-- Open leaves outside the clear 11.4-stud collision opening.
			local doorFrame = frame
				* CFrame.new(side * 6, 0, -size.Z / 2 - 0.5)
				* CFrame.Angles(0, side * math.rad(82), 0)
				* CFrame.new(-side * 2.5, 5, 0)
			local leaf = part(
				model,
				"OpenDoor",
				Vector3.new(5, 9.8, 0.18),
				doorFrame,
				Color3.fromRGB(114, 156, 169),
				Enum.Material.Glass,
				false
			)
			leaf.Transparency = 0.45
			part(
				model,
				"DoorHandle",
				Vector3.new(0.12, 1.3, 0.18),
				doorFrame * CFrame.new(-side * 1.8, 0, -0.2),
				Color3.fromRGB(220, 218, 202),
				Enum.Material.Metal
			)
		end
		box(
			"EntranceLintel",
			Vector3.new(12, 3.6, 0.5),
			Vector3.new(0, 12, -size.Z / 2 + 0.25),
			color,
			Enum.Material.Concrete,
			true
		)
		box(
			"Porch",
			Vector3.new(15, 0.2, 6),
			Vector3.new(0, 0.1, -size.Z / 2 - 3),
			Color3.fromRGB(195, 190, 174),
			Enum.Material.Concrete,
			true
		)
		sign(
			model,
			site.Title,
			frame * CFrame.new(0, 11.7, -size.Z / 2 - 0.3),
			math.min(size.X - 4, 34),
			if site.Id == "Depot" then Color3.fromRGB(196, 89, 55) else Color3.fromRGB(40, 67, 84)
		)
		box(
			"Canopy",
			Vector3.new(17, 0.3, 5),
			Vector3.new(0, 10.4, -size.Z / 2 - 1.7),
			Color3.fromRGB(69, 88, 97),
			Enum.Material.Metal
		)
		local upper = box(
			"UpperCollision",
			Vector3.new(size.X - 1, math.max(0.2, size.Y - 14.4), size.Z - 1),
			Vector3.new(0, (size.Y + 14.4) / 2, 0),
			color,
			Enum.Material.Concrete,
			true
		)
		upper.Transparency = 1
		local lightAnchor =
			box("RoomLight", Vector3.one * 0.15, Vector3.new(0, 12, 0), Color3.new(1, 1, 1))
		lightAnchor.Transparency = 1
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Shadows, light.Color, light.Parent =
			36, 0.85, false, Color3.fromRGB(255, 229, 189), lightAnchor
		donor("GarbageBin", model, frame * CFrame.new(size.X / 2 - 4, 0, -size.Z / 2 - 3), 0.16)
		donor(
			"AirConditioner",
			model,
			frame * CFrame.new(size.X / 2 + 0.6, 7, 5) * CFrame.Angles(0, -math.pi / 2, 0),
			0.55
		)
		if site.Id == "Station" then
			box(
				"Spire",
				Vector3.new(0.6, 32, 0.6),
				Vector3.new(0, size.Y + 8, 0),
				Color3.fromRGB(180, 196, 201),
				Enum.Material.Metal
			)
		end
		task.wait()
	end
	-- Transfer the existing authored passport/photo, bank ticket/operator and
	-- handset props through rigid transforms; no new passport/bank game rules.
	local temp = Instance.new("Model")
	temp.Name, temp.Parent = "CivicTransferSource", workspace
	local dummy: any = {
		model = temp,
		locations = {
			Passport = Vector3.new(-3, 1, 391),
			Bank = Vector3.new(-45, 1, 119),
			PhoneShop = Vector3.new(403, 1, 99),
		},
		prompts = {},
	}
	for _, id in { "Passport", "Bank", "PhoneShop" } do
		local p = Instance.new("ProximityPrompt")
		p.Parent = temp
		dummy.prompts[id] = p
	end
	local scene = require(server.world.CivicScenes).create(dummy)
	local origins = {
		Passport = Vector3.new(-3, 1, 391),
		Bank = Vector3.new(-45, 1, 119),
		PhoneShop = Vector3.new(403, 1, 99),
	}
	local function transfer(name: string, id: string)
		local object = scene.Root:FindFirstChild(name) :: Model
		if not object then
			return
		end
		local site = registry.Sites[id]
		local target = if id == "PhoneShop"
			then site.Desk - site.Frame:VectorToWorldSpace(Vector3.new(0, 0, 17))
			else site.Desk
		local delta = CFrame.new(target) * site.Frame.Rotation * CFrame.new(-origins[id])
		object:PivotTo(delta * object:GetPivot())
		object.Parent = buildings[id]
	end
	transfer("PassportStudio", "Passport")
	for _, p in buildings.Passport.PassportStudio:GetChildren() do
		if p:IsA("BasePart") and p.Name == "BackdropLeg" then
			p.Size += Vector3.new(0, 0.2, 0)
			p.CFrame -= Vector3.new(0, 0.1, 0)
		end
	end
	for _, name in { "BankService", "BankReception", "StreetATM" } do
		transfer(name, "Bank")
	end
	-- CreatorWorld.services parents both kiosk visuals beside the service
	-- models. Transfer these siblings as well as their prompt/screen parents.
	for _, visual in scene.Root:GetChildren() do
		if visual.Name ~= "CivicTerminal" or not visual:IsA("Model") then
			continue
		end
		local cf = visual:GetBoundingBox()
		local oldBank, oldATM = origins.Bank, origins.Bank + Vector3.new(-11, 0, -14)
		local isATM = (cf.Position - oldATM).Magnitude < (cf.Position - oldBank).Magnitude
		local target = if isATM
			then registry.Sites.Bank.Frame:PointToWorldSpace(Vector3.new(-24, 0, -28))
			else registry.Sites.Bank.Desk
		local delta = CFrame.new(target)
			* registry.Sites.Bank.Frame.Rotation
			* CFrame.new(-(if isATM then oldATM else oldBank))
		visual:PivotTo(delta * visual:GetPivot())
		visual.Name = if isATM then "ATMVisual" else "TicketTerminalVisual"
		visual.Parent = buildings.Bank
		solidRender(visual)
	end
	for _, site in { buildings.Passport, buildings.Bank } do
		for _, p in site:GetDescendants() do
			if
				p:IsA("BasePart")
				and (
					p.Name == "PassportConsole"
					or p.Name == "QueueTerminal"
					or p.Name == "ATMBody"
				)
			then
				p.CanCollide, p.CanQuery = true, true
			end
		end
	end
	transfer("PhoneStoreDisplay", "PhoneShop")
	-- Move ATM outside, so it cannot block the terminal-to-counter walkway.
	local atm = buildings.Bank:FindFirstChild("StreetATM") :: Model
	if atm then
		local body = atm:FindFirstChild("ATMBody") :: BasePart
		local destination = registry.Sites.Bank.Frame:PointToWorldSpace(Vector3.new(-24, 2.2, -28))
		atm:PivotTo(atm:GetPivot() + (destination - body.Position))
	end
	local phones = game.ReplicatedStorage:FindFirstChild("CivicPhoneModels")
	if phones then
		phones.Parent = game.ServerStorage
	end
	temp:Destroy()
	local depot = buildings.Depot
	local df = registry.Sites.Depot.Frame
	part(
		depot,
		"PickupCounter",
		Vector3.new(10, 3, 3),
		CFrame.new(registry.Sites.Depot.Desk + Vector3.new(0, 1.5, 0)) * df.Rotation,
		Color3.fromRGB(195, 91, 57),
		Enum.Material.Wood,
		true
	)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText, prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight =
		"Depot",
		"Устроиться курьером",
		"Дудо Пицца",
		Enum.KeyCode.F,
		12,
		false
	prompt.Parent = depot.PickupCounter
	for i = 1, 3 do
		part(
			depot,
			"PizzaBox",
			Vector3.new(2, 0.35, 2),
			CFrame.new(registry.Sites.Depot.Desk) * df.Rotation * CFrame.new(-3 + i * 2, 3.2, 0),
			Color3.fromRGB(225, 189, 134)
		)
	end
	-- Green islands occupy holes in the plaza, not a second coplanar pavement.
	for _, x in { -717, -671 } do
		part(
			root,
			"GardenSoil",
			Vector3.new(14, 0.5, 30),
			CFrame.new(x, 0.65, -600),
			Color3.fromRGB(93, 113, 65),
			Enum.Material.Grass,
			true
		)
		for i = 1, 3 do
			donor("Potted_Planter_A", root, CFrame.new(x, 0.9, -619 + i * 9), 0.65)
			for _, dx in { -2.5, 2.5 } do
				local flower = part(
					root,
					"Flowers",
					Vector3.new(1.2, 0.7, 1.2),
					CFrame.new(x + dx, 1.6, -619 + i * 9),
					if i % 2 == 0
						then Color3.fromRGB(255, 199, 83)
						else Color3.fromRGB(218, 111, 136),
					Enum.Material.SmoothPlastic
				)
				flower.Shape = Enum.PartType.Ball
				part(
					root,
					"FlowerStem",
					Vector3.new(0.1, 0.7, 0.1),
					CFrame.new(x + dx, 1.2, -619 + i * 9),
					Color3.fromRGB(78, 113, 57)
				)
			end
		end
	end
	for _, x in { -748, -650 } do
		for _, z in { -631, -568 } do
			donor("StreetTree14", root, CFrame.new(x, 0.8, z), 0.85)
			donor(
				"ParkBench",
				root,
				CFrame.new(x, 0.8, z + 5) * CFrame.Angles(0, math.pi / 2, 0),
				0.7
			)
		end
	end
	for _, x in { -756, -644 } do
		for _, z in { -638, -562 } do
			local lamp = donor("StreetLamp", root, CFrame.new(x, 0.8, z), 0.6)
			local anchor = part(
				lamp,
				"LampLight",
				Vector3.one * 0.1,
				CFrame.new(x, 11, z),
				Color3.new(1, 1, 1)
			)
			anchor.Transparency = 1
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Shadows, light.Color, light.Parent =
				25, 1.1, false, Color3.fromRGB(255, 222, 174), anchor
		end
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name, spawn.Size, spawn.CFrame, spawn.Anchored, spawn.CanCollide, spawn.Transparency, spawn.Neutral, spawn.Duration =
		"ClusterSpawn",
		Vector3.new(6, 0.2, 6),
		CFrame.lookAt(registry.Spawn, registry.LookAt),
		true,
		false,
		1,
		true,
		0
	spawn.Parent = root
	return { model = root, phones = phones }
end
return Baker
