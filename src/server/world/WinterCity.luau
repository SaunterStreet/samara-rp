--!strict
local Calendar = require(game:GetService("ReplicatedStorage").Shared.world.WeekendCalendar)
local Season = require(game.ReplicatedStorage.Shared.world.SeasonCalendar)
local Garlands = require(script.Parent.WinterGarlands)
local Gifts = require(script.Parent.Parent.game.SeasonGiftService)
local Winter = {}
local white = Color3.fromRGB(222, 234, 239)
local function shape(
	model: Instance,
	name: string,
	size: Vector3,
	pos: Vector3,
	color: Color3,
	kind: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name, p.Shape, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch =
		name, kind or Enum.PartType.Block, true, false, false, false
	p.Size, p.Position, p.Color, p.Material, p.Parent =
		size, pos, color, Enum.Material.SmoothPlastic, model
	return p
end
local function tree(model: Instance, ground: Vector3): BasePart
	shape(
		model,
		"Trunk",
		Vector3.new(1.4, 8, 1.4),
		ground + Vector3.yAxis * 4,
		Color3.fromRGB(108, 77, 57)
	)
	for i = 1, 5 do
		local radius = 4.5 - i * 0.65
		local y = 2.2 + i * 1.6
		for j = 1, 7 do
			local angle = j * math.pi * 2 / 7 + i * 0.48
			local center = ground
				+ Vector3.new(math.cos(angle) * radius * 0.48, y, math.sin(angle) * radius * 0.48)
			local branch = shape(
				model,
				"PineBranch",
				Vector3.new(radius * 1.35, 2.7, radius),
				center,
				Color3.fromRGB(45 + i * 2, 91 + i * 3, 75 + i * 2),
				Enum.PartType.Ball
			)
			branch.Orientation = Vector3.new(0, -math.deg(angle), -16)
			if j % 2 == 0 then
				local ornament = shape(
					model,
					"Bauble",
					Vector3.one * 0.62,
					center
						+ Vector3.new(
							math.cos(angle) * radius * 0.57,
							-0.5,
							math.sin(angle) * radius * 0.57
						),
					if j == 2 then Color3.fromRGB(219, 111, 83) else Color3.fromRGB(249, 211, 105),
					Enum.PartType.Ball
				)
				ornament.Material = Enum.Material.Neon
			end
		end
	end
	local peak = ground + Vector3.yAxis * 11.5
	for i = 0, 4 do
		local angle = math.rad(i * 72)
		local star = shape(
			model,
			"Crown",
			Vector3.new(0.32, 0.97, 0.28),
			peak + Vector3.new(-math.sin(angle) * 0.32, math.cos(angle) * 0.32, 0),
			Color3.fromRGB(251, 206, 109)
		)
		star.CFrame = CFrame.new(star.Position) * CFrame.Angles(0, 0, angle)
		star.Material = Enum.Material.Neon
	end
	local present: BasePart? = nil
	for i, c in
		{
			Color3.fromRGB(185, 100, 78),
			Color3.fromRGB(109, 162, 169),
			Color3.fromRGB(225, 180, 109),
		}
	do
		local base = ground + Vector3.new(i * 1.1 - 2.8, 0.55, 2.1 + i % 2)
		local box = shape(model, "Parcel", Vector3.new(1.3, 1.1, 1.25), base, c)
		if i == 3 then
			present = box
		end
		shape(model, "Ribbon", Vector3.new(0.19, 1.12, 1.27), base, white)
	end
	return present :: BasePart
end
local roofSamples = {
	Vector3.zero,
	Vector3.new(-1, 0, -1),
	Vector3.new(1, 0, -1),
	Vector3.new(-1, 0, 1),
	Vector3.new(1, 0, 1),
}
local function coverRoof(building: Model, decor: Instance, params: RaycastParams): boolean
	local cf, size = building:GetBoundingBox()
	if size.Y < 12 or size.X < 15 or size.Z < 15 or math.max(size.X, size.Z) > 300 then
		return false
	end
	params.FilterDescendantsInstances = { building }
	for _, offset in roofSamples do
		local origin = cf:PointToWorldSpace(offset * size * 0.2) + Vector3.yAxis * (size.Y / 2 + 4)
		local hit = workspace:Raycast(origin, -Vector3.yAxis * (size.Y * 0.45 + 6), params)
		if not hit or hit.Normal.Y < 0.65 then
			continue
		end
		local along = cf.LookVector - hit.Normal * cf.LookVector:Dot(hit.Normal)
		if along.Magnitude < 0.05 then
			continue
		end
		local face = CFrame.lookAt(hit.Position, hit.Position + along, hit.Normal)
		for _, ratio in { 0.44, 0.22 } do
			local width = math.clamp(math.min(size.X, size.Z) * ratio, 3, 24)
			local supported = true
			for _, corner in roofSamples do
				local expected = face:PointToWorldSpace(corner * width * 0.5)
				local check =
					workspace:Raycast(expected + Vector3.yAxis * 1.2, -Vector3.yAxis * 2.5, params)
				if
					not check
					or check.Normal:Dot(hit.Normal) < 0.97
					or math.abs(check.Position.Y - expected.Y) > 0.18
				then
					supported = false
					break
				end
			end
			if supported then
				local patch = shape(
					decor,
					"RoofSnow",
					Vector3.new(width, 0.36, width * 0.82),
					hit.Position + Vector3.yAxis * 0.04,
					white,
					Enum.PartType.Ball
				)
				patch.CFrame, patch.Material = face * CFrame.new(0, 0.04, 0), Enum.Material.Snow
				return true
			end
		end
	end
	return false
end
local function roofs(world: Instance, decor: Instance)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	local total = 0
	for _, district in world:GetChildren() do
		if total >= 240 then
			break
		end
		local nested = district:FindFirstChild("CityV3")
		if not nested and district.Name ~= "Center" then
			continue
		end
		local buildings = district:GetChildren()
		if nested then
			for _, candidate in nested:GetChildren() do
				if candidate:GetAttribute("CityBuilding") then
					table.insert(buildings, candidate)
				end
			end
		end
		local covered = 0
		for _, building in buildings do
			if covered >= 30 or total >= 240 then
				break
			end
			if building:IsA("Model") and coverRoof(building, decor, params) then
				total += 1
				covered += 1
			end
		end
	end
end
local function fountainGround(world: Instance): Vector3?
	local fix = world:FindFirstChild("ClaudeFix")
	local square = fix and fix:FindFirstChild("Vokzal")
	local fountain = square and square:FindFirstChild("Fountain")
	local basin = fountain and fountain:FindFirstChild("Basin")
	if not basin or not basin:IsA("BasePart") then
		return nil
	end
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	local box = OverlapParams.new()
	box.RespectCanCollide = true
	local offsets = { Vector3.new(0, 0, 32) }
	for _, radius in { 26, 32, 38, 44 } do
		for i = 0, 15 do
			local a = 2 * math.pi * i / 16
			table.insert(offsets, Vector3.new(radius * math.cos(a), 0, radius * math.sin(a)))
		end
	end
	for _, v in offsets do
		local hit =
			workspace:Raycast(basin.Position + v + Vector3.yAxis * 9, -Vector3.yAxis * 19, ray)
		if
			not hit
			or hit.Normal.Y < 0.93
			or hit.Material == Enum.Material.Water
			or math.abs(hit.Position.Y - basin.Position.Y) > 4
		then
			continue
		end
		local clear = workspace:GetPartBoundsInBox(
			CFrame.new(hit.Position + Vector3.yAxis * 5.9),
			Vector3.new(10, 11.2, 10),
			box
		)
		if #clear == 0 then
			return hit.Position
		end
	end
	return nil
end
local function snowTrees(world: Instance, snow: Instance)
	local count = 0
	local crowns = {}
	for _, p in world:GetDescendants() do
		if not p:IsA("BasePart") or p.Transparency > 0.55 then
			continue
		end
		local name = string.lower(p.Name)
		if
			not (
				name:find("foliage", 1, true)
				or name:find("canopy", 1, true)
				or name:find("leaves", 1, true)
			) or p.Size.Y < 1.7
		then
			continue
		end
		local m = p:FindFirstAncestorWhichIsA("Model")
		if m and (not crowns[m] or crowns[m].Position.Y < p.Position.Y) then
			crowns[m] = p
		end
	end
	local groups = {}
	for model, canopy in crowns do
		local district: Instance = model
		while district.Parent and district.Parent ~= world do
			district = district.Parent
		end
		local rows = groups[district] or {}
		groups[district] = rows
		table.insert(rows, canopy)
	end
	for _, rows in groups do
		table.sort(rows, function(a, b)
			return a.Position.X < b.Position.X
		end)
		for i = 1, math.min(#rows, 18) do
			if count >= 160 then
				break
			end
			local crown = rows[1 + math.floor((i - 1) * #rows / math.min(18, #rows))]
			local cf, size = crown.CFrame, crown.Size
			local radius = math.max(0.8, math.min(size.X, size.Z) * 0.31)
			local top = size.Y * 0.5 * math.abs(cf.UpVector.Y)
				+ size.X * 0.5 * math.abs(cf.RightVector.Y)
				+ size.Z * 0.5 * math.abs(cf.LookVector.Y)
			local pos = crown.Position + Vector3.yAxis * (top * 0.78)
			local cap = shape(
				snow,
				"CrownSnow",
				Vector3.new(radius * 1.7, math.max(0.27, radius * 0.31), radius * 1.45),
				pos,
				white,
				Enum.PartType.Ball
			)
			cap.Material, cap.CastShadow = Enum.Material.Snow, false
			count += 1
		end
	end
	snow:SetAttribute("SnowyCrowns", count)
end
function Winter.festival(world: Instance, city: any, profiles: any, publish: any): Model?
	local previous = city.model:FindFirstChild("WinterSquare")
	if previous and previous:IsA("Model") then
		return previous
	end
	local ground = fountainGround(world)
	if ground then
		local decor = Instance.new("Model")
		decor.Name = "WinterSquare"
		local gift = tree(decor, ground)
		gift.Name = "DailyTreePresent"
		Gifts.bind(gift, profiles, publish)
		decor:SetAttribute("WindowGarlands", Garlands.windows(world, decor, ground))
		decor:SetAttribute("StreetGarlands", Garlands.streets(world, decor, ground))
		decor.Parent = city.model
		return decor
	end
	return nil
end
function Winter.start(city: any, profiles: any, publish: any)
	local world = workspace:FindFirstChild("City")
	if not world then
		return
	end
	local snow: Folder? = nil
	local holiday: Model? = nil
	local originals = {}
	local colours = {}
	local terrain = workspace.Terrain
	local function setSnow(enabled: boolean)
		if enabled == (snow ~= nil) then
			return
		end
		if not enabled then
			if snow then
				snow:Destroy()
			end
			snow = nil
			for base, v in originals do
				if base.Parent then
					base.Material, base.MaterialVariant, base.Color = v[1], v[2], v[3]
				end
			end
			for mat, c in colours do
				terrain:SetMaterialColor(mat, c)
			end
			table.clear(originals)
			table.clear(colours)
			return
		end
		local decor = Instance.new("Folder")
		decor.Name, decor.Parent = "WinterSnow", city.model
		snow = decor
		for _, mat in { Enum.Material.Grass, Enum.Material.LeafyGrass, Enum.Material.Ground } do
			colours[mat] = terrain:GetMaterialColor(mat)
			terrain:SetMaterialColor(mat, white)
		end
		local grounds = 0
		for _, p in world:GetDescendants() do
			if
				p:IsA("BasePart")
				and p.Size.X > 4
				and p.Size.Z > 4
				and p.Size.Y < 3
				and (
					p.Material == Enum.Material.Grass
					or p.Material == Enum.Material.LeafyGrass
					or p.Material == Enum.Material.Ground
				)
			then
				originals[p] = { p.Material, p.MaterialVariant, p.Color }
				p.Material, p.MaterialVariant, p.Color = Enum.Material.Snow, "", white
				grounds += 1
			end
		end
		decor:SetAttribute("SnowGrounds", grounds)
		roofs(world, decor)
		snowTrees(world, decor)
	end
	local function update()
		if not world.Parent then
			return
		end
		local s = Season.at(Calendar.now(), world:GetAttribute("WinterMode"))
		setSnow(s.Snow)
		if s.GiftDay == 0 and holiday then
			holiday:Destroy()
			holiday = nil
		end
		if s.GiftDay > 0 and not holiday then
			holiday = Winter.festival(world, city, profiles, publish)
		end
		local rs = game.ReplicatedStorage
		rs:SetAttribute("CitySeason", s.Period)
		rs:SetAttribute("SeasonalNewsDay", s.GiftDay)
	end
	update()
	world:GetAttributeChangedSignal("WinterMode"):Connect(update)
	workspace:GetAttributeChangedSignal("WeekendPreviewUTC"):Connect(update)
	task.spawn(function()
		while world.Parent do
			task.wait(60)
			if world.Parent then
				update()
			end
		end
	end)
end
return Winter
