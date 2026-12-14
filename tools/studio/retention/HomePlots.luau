--!strict
-- Survey authored houses and driveways. Attachments carry world coordinates without
-- replicating extra parts for an empty plot. The original entry remains walkable.
local Module = {}
local F, V = CFrame.new, Vector3.new
local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
local function attachment(parent: BasePart, name: string, cf: CFrame)
	local a = Instance.new("Attachment")
	a.Name, a.CFrame, a.Parent = name, parent.CFrame:ToObjectSpace(cf), parent
end
function Module.survey(city: Instance, palette: Instance): any
	local private = assert(city:FindFirstChild("Private")):FindFirstChild("CityV3") :: Instance
	local decor = assert(city:FindFirstChild("WaterfrontVillage")):FindFirstChild(
		"Частные участки"
	) :: Instance
	local results, homes = {}, {}
	local fixed = { private, city:FindFirstChild("Roads") :: Instance }
	local solid = OverlapParams.new()
	solid.FilterType = Enum.RaycastFilterType.Include
	solid.FilterDescendantsInstances = fixed
	local added = OverlapParams.new()
	added.FilterType = Enum.RaycastFilterType.Include
	added.FilterDescendantsInstances = { decor }
	local roadParts = OverlapParams.new()
	roadParts.FilterType = Enum.RaycastFilterType.Include
	roadParts.FilterDescendantsInstances = { assert(city:FindFirstChild("Roads")) }
	local function overPublicRoad(cf: CFrame, width: number, depth: number): boolean
		for _, part in workspace:GetPartBoundsInBox(cf, V(width, 5, depth), roadParts) do
			if part.CanCollide then
				return true
			end
		end
		return false
	end
	local chosen: { any } = {}
	local function occupied(
		cf: CFrame,
		w: number,
		d: number,
		own: Instance,
		skipFloor: boolean?
	): boolean
		for _, b in workspace:GetPartBoundsInBox(cf * F(0, 2.4, 0), V(w, 4.72, d), solid) do
			if b.CanCollide and (not skipFloor or b.Size.Y > 1) then
				return true
			end
		end
		for _, b in workspace:GetPartBoundsInBox(cf * F(0, 2.4, 0), V(w, 4.72, d), added) do
			if not b:IsDescendantOf(own) and (b.CanCollide or b:IsA("MeshPart")) then
				return true
			end
		end
		for _, r in chosen do
			local localPos = r[1]:PointToObjectSpace(cf.Position)
			if
				math.abs(localPos.X) < (r[2] + w) / 2 + 0.8
				and math.abs(localPos.Z) < (r[3] + d) / 2 + 0.8
			then
				return true
			end
		end
		return false
	end
	for _, h in private:GetChildren() do
		if h:IsA("Model") and h:GetAttribute("CityBuilding") then
			table.insert(homes, h)
		end
	end
	table.sort(homes, function(a, b)
		return a.Name < b.Name
	end)
	local sourceSizes = {}
	for _, h in homes do
		local way = h:FindFirstChild("Подход")
		local lot = decor:FindFirstChild(h.Name)
		if not lot or not way or not way:IsA("BasePart") then
			continue
		end
		local n = tonumber(h.Name:match("_(%d+)$"))
		-- The turning area at 042 reaches neighbour 043 and the public footway.
		if not n or n == 42 then
			continue
		end
		local src = h:GetAttribute("PaletteSource")
		if not sourceSizes[src] then
			local m = palette:FindFirstChild(src, true)
				or game.ServerStorage.Palette:FindFirstChild(src, true)
			if not m or not m:IsA("Model") then
				continue
			end
			local bounds, size = m:GetBoundingBox()
			-- The Studio palette contains scaled models. Normalize the footprint and pivot
			-- offset once before applying the actual street house's absolute scale.
			sourceSizes[src] = {
				size = size / m:GetScale(),
				offset = m:GetPivot():PointToObjectSpace(bounds.Position) / m:GetScale(),
			}
		end
		local sz = sourceSizes[src].size * h:GetScale()
		local offset = sourceSizes[src].offset * h:GetScale()
		local cf = h:GetPivot() * F(offset.X, 0, offset.Z)
		local half = sz.X / 2
		local path = cf:PointToObjectSpace(way.Position)
		local road = path.Z + way.Size.Z / 2 - 1.2
		local approach = cf * F(path.X, 0, math.max(sz.Z / 2 + 2, path.Z - way.Size.Z / 2 + 2))
		if occupied(approach, 2.2, 2.3, lot, true) then
			continue
		end
		local garden, garage, drive, driveDepth = nil, nil, nil, 0
		for _, side in { if n % 2 == 0 then 1 else -1, if n % 2 == 0 then -1 else 1 } do
			for _, off in { 8.1, 9.3, 10.8, 12.1 } do
				for _, front in { -5.5, -9, -1.3, -13.3, 2.5 } do
					local x = side * (half + off)
					local candidate = cf * F(x, 0, front)
					local depth = road - (front + 10.4)
					if depth < 22 or depth > 70 then
						continue
					end
					local lane = cf * F(x, 0, road - depth / 2)
					if
						occupied(candidate, 13.8, 22.3, lot)
						or overPublicRoad(candidate, 13.8, 22.3)
						or overPublicRoad(candidate * F(0, 0, 24.5), 11, 22)
						or occupied(lane, 9.8, depth, lot, true)
					then
						continue
					end
					for _, spot in
						{
							V(-side * (half + 6), 0, -3),
							V(side * 4, 0, -sz.Z / 2 - 7.4),
							V(-side * (half + 7), 0, 6),
							V(-side * (half + 6), 0, -11),
							V(side * 9, 0, -sz.Z / 2 - 10),
						}
					do
						local g = cf * F(spot)
						if not occupied(g, 9.1, 13.3, lot) and not overPublicRoad(g, 9.1, 13.3) then
							garden, garage, drive, driveDepth = g, candidate, lane, depth
							break
						end
					end
					if garden then
						break
					end
				end
				if garden then
					break
				end
			end
			if garden then
				break
			end
		end
		if garden and garage and drive then
			for _, r in
				{ { garage, 13.8, 22.3 }, { garden, 9.1, 13.3 }, { drive, 9.8, driveDepth } }
			do
				table.insert(chosen, r)
			end
			table.insert(results, {
				id = ("Garden%03d"):format(n),
				house = h,
				lot = lot,
				garage = garage,
				garden = garden,
				lane = drive,
				depth = driveDepth,
				approach = approach,
				bay = garage * F(0, 0, 24.5) * CFrame.Angles(0, math.pi, 0),
			})
		end
	end
	return results
end
function Module.install(city: Instance, palette: Instance): any
	assert(not game.RunService:IsRunning(), "Edit only")
	local markers = assert(city:FindFirstChild("Markers"))
	local previous = markers:FindFirstChild("HomePlots")
	if previous and previous:GetAttribute("Edition") == 3 then
		previous:SetAttribute("RuralRoadOrigin", F(380, 0.035, -2560))
		return { sites = #previous:GetChildren(), reused = true }
	end
	local rows = Module.survey(city, palette)
	assert(
		#rows >= 8,
		"Недостаточно свободных участков с отдельным въездом"
	)
	local staged = Instance.new("Folder")
	staged.Name = "HomePlots"
	staged:SetAttribute("Edition", 3)
	staged:SetAttribute("RuralRoadOrigin", F(380, 0.035, -2560))
	local donor = palette:FindFirstChild("In_Metal_Garage_02", true)
		or game.ServerStorage.Palette:FindFirstChild("In_Metal_Garage_02", true)
	assert(donor and donor:IsA("Model"), "Нет гаража в палитре")
	for _, r in rows do
		local m = Instance.new("Part")
		m.Name = r.id
		m.Size = V(0.25, 0.25, 0.25)
		m.Anchored, m.CanCollide, m.CanTouch, m.CanQuery, m.CastShadow, m.Transparency =
			true, false, false, false, false, 1
		m.CFrame = r.approach
		m:SetAttribute("LotModel", r.lot.Name)
		m:SetAttribute("LaneDepth", r.depth)
		attachment(m, "Garage", r.garage)
		attachment(m, "VehicleBay", r.bay)
		attachment(m, "Garden", r.garden)
		attachment(m, "Drive", r.lane)
		m.Parent = staged
	end
	local art = game.ServerStorage:FindFirstChild("EstateGarageSource")
	if not art then
		local model = donor:Clone()
		model.Name = "EstateGarageSource"
		model:ScaleTo(model:GetScale() * 0.79)
		for _, v in model:GetDescendants() do
			if
				v:IsA("BaseScript")
				or v:IsA("ModuleScript")
				or v:IsA("ProximityPrompt")
				or v:IsA("Decal")
			then
				v:Destroy()
			elseif v:IsA("BasePart") then
				v.Anchored, v.CanTouch = true, false
				if v:IsA("MeshPart") then
					-- A neutral sheet-metal finish also keeps the driveway's exterior
					-- free of source photographs, marks, stickers or advertising.
					v.TextureID = ""
					for _, l in v:GetChildren() do
						if l:IsA("SurfaceAppearance") then
							l:Destroy()
						end
					end
					v.Material = Enum.Material.Metal
					v.Color = if v.Name == "F_00_00"
						then Color3.fromRGB(111, 137, 123)
						else Color3.fromRGB(119, 131, 125)
				end
			end
		end
		model.Parent = game.ServerStorage
	end
	if previous then
		local archive = game.ServerStorage:FindFirstChild("_archive")
			or folder(game.ServerStorage, "_archive")
		previous.Name = "HomePlots_" .. game.HttpService:GenerateGUID(false)
		previous.Parent = archive
	end
	staged.Parent = markers
	return { sites = #rows, first = rows[1].id, last = rows[#rows].id }
end
return Module
