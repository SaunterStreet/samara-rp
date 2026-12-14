--!strict
-- Ground-level details for the built streets. Placements must fit the existing city.
local Art = {}
local City = workspace.City
local Palette = workspace.Palette
local function ground(p: Vector3): RaycastResult?
	local r = RaycastParams.new()
	r.FilterType, r.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, { workspace.Terrain, City }
	r.RespectCanCollide = true
	return workspace:Raycast(p + Vector3.yAxis * 4, -Vector3.yAxis * 10, r)
end
local function roomAt(cf: CFrame, size: Vector3, params: OverlapParams): boolean
	for _, obstacle in workspace:GetPartBoundsInBox(cf, size, params) do
		if obstacle.Transparency < 0.98 or obstacle.CanCollide then
			return false
		end
	end
	return true
end
function Art.apply(sourceData: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Edit required")
	assert(not City.Nature:FindFirstChild("CourtyardLife"), "CourtyardLife already present")
	local parent = Instance.new("Folder")
	parent.Name = "CourtyardLife"
	parent.Parent = City.Nature
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { City }
	local trees =
		{ "Tree_Poplar", "Tree_Birch", "Tree_Maple", "Bush_Spreading", "shrub_02", "tree_small_02" }
	local rand = Random.new(1683)
	local total = { gardens = 0, vehicles = 0, seating = 0, ramps = 0 }
	local function set(
		name: string,
		x: number,
		z: number,
		yaw: number,
		scale: number,
		margin: number
	): boolean
		local input = Palette.Street:FindFirstChild(name)
			or Palette.Interior:FindFirstChild(name)
			or Palette.Vehicles:FindFirstChild(name)
		if not input or not input:IsA("Model") then
			return false
		end
		local hit = ground(Vector3.new(x, 0, z))
		if not hit or hit.Material == Enum.Material.Water or hit.Position.Y > 1.55 then
			return false
		end
		local isCar = input.Parent == Palette.Vehicles
		if hit.Instance:IsDescendantOf(City.Roads) then
			return false
		end
		local box, size = input:GetBoundingBox()
		size *= scale
		local cf = CFrame.new(x, hit.Position.Y + size.Y / 2 + 0.025, z) * CFrame.Angles(0, yaw, 0)
		local high = if isCar then 1.25 else 0.85
		local testSize = Vector3.new(size.X + margin, math.max(0.6, size.Y - high), size.Z + margin)
		if not roomAt(cf + Vector3.yAxis * (high * 0.5), testSize, params) then
			return false
		end
		local m = input:Clone()
		if math.abs(scale - 1) > 0.001 then
			m:ScaleTo(m:GetScale() * scale)
		end
		box, size = m:GetBoundingBox()
		m:PivotTo(cf * box:ToObjectSpace(m:GetPivot()))
		for _, v in m:GetDescendants() do
			if v:IsA("BasePart") then
				v.Anchored = true
				if v:IsA("MeshPart") and v.TextureID ~= "" then
					local surface = v:FindFirstChildWhichIsA("SurfaceAppearance")
					if surface and surface.ColorMap ~= "" then
						v.TextureID = ""
					end
				end
			elseif v:IsA("BaseScript") or v:IsA("ProximityPrompt") then
				v:Destroy()
			end
		end
		m:SetAttribute("PaletteSource", name)
		m.Parent = parent
		return true
	end
	-- Groups of trees define the interiors of blocks and keep views across the river.
	for _, area in
		{
			{ -1350, 1050, 530, 320, 8 },
			{ -1790, 785, 270, 210, 4 },
			{ 393, -472, 380, 240, 5 },
			{ 485, 221, 280, 160, 4 },
			{ 984, 214, 420, 215, 6 },
			{ 360, 735, 160, 120, 4 },
			{ 855, 998, 165, 110, 4 },
			{ 1540, 1000, 180, 140, 4 },
			{ -615, -1240, 550, 27, 4 },
			{ 304, -1213, 420, 26, 3 },
			{ 678, -2630, 100, 63, 3 },
			{ -1140, -595, 210, 36, 4 },
		}
	do
		for _ = 1, area[5] do
			local cx = area[1] + rand:NextNumber(-0.5, 0.5) * area[3]
			local cz = area[2] + rand:NextNumber(-0.5, 0.5) * area[4]
			for _ = 1, 9 do
				if
					set(
						trees[rand:NextInteger(1, #trees)],
						cx + rand:NextNumber(-40, 40),
						cz + rand:NextNumber(-28, 28),
						rand:NextNumber(-math.pi, math.pi),
						rand:NextNumber(0.83, 1.26),
						2
					)
				then
					total.gardens += 1
				end
			end
		end
	end
	-- Café tables, shelter by the river and active yards belong to identifiable places.
	for _, patch in
		{ { 495, -240 }, { 440, 826 }, { 875, 988 }, { 1538, 992 }, { 185, -1201 }, { 1749, -1190 }, {
			367,
			-274,
		} }
	do
		for i = 1, 15 do
			local names = {
				"round_wooden_table_01",
				"Night_bench_park",
				"Night_bench_wood",
				"Night_soviet_bin",
				"planter_box_03",
				"Bush_Round",
			}
			local a = rand:NextNumber(-math.pi, math.pi)
			if
				set(
					names[(i - 1) % #names + 1],
					patch[1] + math.cos(a) * rand:NextNumber(8, 42),
					patch[2] + math.sin(a) * rand:NextNumber(8, 42),
					a,
					1,
					1.5
				)
			then
				total.seating += 1
			end
		end
	end
	-- Park against the side of the building, never at the player's service vehicle spawn.
	local portals = City.Doors:GetChildren()
	for _, district in sourceData.districts do
		for i, o in district.objects do
			if not o.corners or i % 8 ~= 3 then
				continue
			end
			local x, z = o.at[1], o.at[2]
			local nx, nz = o.face[1], o.face[2]
			local a, b = o.corners[1], o.corners[2]
			local w = math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
			local px, pz = x + nz * (w / 2 + 9), z - nx * (w / 2 + 9)
			local blocked = false
			for _, d in portals do
				if d:IsA("BasePart") and (d.Position - Vector3.new(px, 2, pz)).Magnitude < 18 then
					blocked = true
					break
				end
			end
			if not blocked then
				local models = if district.id == "Industrial"
					then { "Bulka", "Kosulya_Next" }
					else { "Voz_2101", "Voz_2106", "Volzhanka_21", "Ladya_Niva" }
				if set(models[i % #models + 1], px, pz, math.atan2(nx, nz), 1, 2) then
					total.vehicles += 1
				end
			end
		end
	end
	for _, v in City:GetDescendants() do
		if
			not v:IsA("Part")
			or v.Name ~= "Подход" and v.Name ~= "Площадь управы"
		then
			continue
		end
		-- The positive end of this part meets the 1.4 stud pavement.
		local length = v.Size.Z
		local toward = v.CFrame.LookVector
		local pos = v.Position
		local sidewalkPoint = pos - toward * (length / 2)
		local buildingPoint = pos + toward * (length / 2)
		local a = Vector3.new(sidewalkPoint.X, 1.4 - 0.11, sidewalkPoint.Z)
		local b = Vector3.new(buildingPoint.X, 0.24 - 0.11, buildingPoint.Z)
		if length > 3 then
			v.Size = Vector3.new(v.Size.X, 0.22, (a - b).Magnitude)
			v.CFrame = CFrame.lookAt((a + b) * 0.5, b)
			total.ramps += 1
		end
	end
	return total
end
return Art
