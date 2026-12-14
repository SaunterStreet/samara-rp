--!strict
-- Edit-only. Preserve parked originals, their pivots and the folder to which they belong.
local Fleet = {}
local groups = {
	{ "ClaudeFix/VokzalParking", 5 },
	{ "ClaudeFix/VokzalParkingE", 2 },
	{ "ClaudeFix/Impound", 3 },
	{ "Nature/CourtyardLife", 2 },
	{ "EnvironmentFixes/Places/LilacYard", 2 },
	{ "EnvironmentFixes/Places/PoplarYard", 2 },
	{ "EnvironmentFixes/Places/NewEstateYard", 2 },
	{ "EnvironmentFixes/Places/DachaPlots", 4 },
}

local function locate(root: Instance, path: string): Instance?
	local node: Instance? = root
	for name in path:gmatch("[^/]+") do
		node = node and node:FindFirstChild(name)
	end
	return node
end

local function folder(parent: Instance, name: string): Instance
	local node = parent:FindFirstChild(name) or Instance.new("Folder")
	node.Name, node.Parent = name, parent
	return node
end

local function parked(model: Instance, catalog: Instance): boolean
	if not model:IsA("Model") then
		return false
	end
	local source = model:GetAttribute("PaletteSource")
	if not catalog:FindFirstChild(if type(source) == "string" then source else model.Name) then
		return false
	end
	local visible = false
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			if not child.Anchored then
				return false
			end
			visible = visible or child.Transparency < 1
		end
	end
	return visible
end

local function spread(cars: { Model }, count: number): { [Model]: boolean }
	-- Pick varied silhouettes, then spread them through the existing parking bays.
	table.sort(cars, function(a, b)
		local p, q = a:GetPivot().Position, b:GetPivot().Position
		return if p.X == q.X then p.Z < q.Z else p.X < q.X
	end)
	local kept: { [Model]: boolean } = {}
	local seen: { [string]: boolean } = {}
	for _ = 1, math.min(count, #cars) do
		local best: Model? = nil
		local bestScore = -1
		for _, car in cars do
			if kept[car] then
				continue
			end
			local source = car:GetAttribute("PaletteSource") or car.Name
			local distance = 0
			if next(kept) then
				distance = math.huge
				for other in kept do
					distance = math.min(
						distance,
						(car:GetPivot().Position - other:GetPivot().Position).Magnitude
					)
				end
			end
			local score = distance + (if seen[source] then 0 else 18)
			if score > bestScore then
				best, bestScore = car, score
			end
		end
		if best then
			kept[best] = true
			seen[best:GetAttribute("PaletteSource") or best.Name] = true
		end
	end
	return kept
end

function Fleet.install(city: Instance, palette: Instance): any
	assert(not game:GetService("RunService"):IsRunning(), "Edit only")
	local catalog = assert(palette:FindFirstChild("Vehicles"))
	local yard = assert(locate(city, "Industrial/CityV3/Construction_008/RoadOrderYard"))
	local archived =
		folder(folder(game:GetService("ServerStorage"), "_archive"), "ParkedBeforeRoadOrder")
	local moved = 0
	local inventory = {}
	for _, group: any in groups do
		local parent = locate(city, group[1])
		if not parent then
			continue
		end
		local cars: { Model } = {}
		for _, car in parent:GetChildren() do
			if car:IsA("Model") and parked(car, catalog) then
				table.insert(cars, car)
			end
		end
		local kept = spread(cars, group[2])
		for _, car in cars do
			if not kept[car] then
				local target = folder(archived, group[1]:gsub("/", "_"))
				if not target:FindFirstChild("OriginalParent") then
					local origin = Instance.new("ObjectValue")
					origin.Name, origin.Value, origin.Parent = "OriginalParent", parent, target
				end
				car.Parent = target
				moved += 1
			end
		end
		inventory[group[1]] = math.min(#cars, group[2])
	end
	local pad = assert(yard:FindFirstChild("GravelPad")) :: BasePart
	if not yard:FindFirstChild("CrewVanApproach") then
		local approach = pad:Clone()
		approach.Name = "CrewVanApproach"
		approach.Size = Vector3.new(16, pad.Size.Y, 6)
		approach.CFrame = CFrame.new(1650, pad.Position.Y, -341)
		approach.Parent = yard
	end
	local existing = yard:FindFirstChild("SiteCrewVan")
	local van: Model
	if existing then
		assert(existing:IsA("Model"))
		van = existing
	else
		local source = assert(catalog:FindFirstChild("Kosulya_Next"))
		assert(source:IsA("Model"))
		van = source:Clone()
		for _, part in van:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored, part.CanTouch = true, false
			end
		end
		van.Name = "SiteCrewVan"
		van:SetAttribute("PaletteSource", "Kosulya_Next")
	end
	if not van:GetAttribute("ParkedByGate") then
		local bounds, size = van:GetBoundingBox()
		local center = Vector3.new(1650, pad.Position.Y + pad.Size.Y / 2 + size.Y / 2, -352)
		local angle = if size.Z > size.X then math.pi else math.pi / 2
		van:PivotTo(
			CFrame.new(center) * CFrame.Angles(0, angle, 0) * bounds:ToObjectSpace(van:GetPivot())
		)
		van:SetAttribute("ParkedByGate", true)
	end
	van.Parent = yard
	return { moved = moved, kept = inventory, siteTransport = true }
end
return Fleet
