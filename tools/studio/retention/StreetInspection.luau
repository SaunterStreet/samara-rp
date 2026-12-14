--!strict
-- Audit connections on the actual City object. Bounding-box neighbours are candidates;
-- a detached painted mesh is only moved after a survey of its actual location.
local Inspect = {}
local function pathName(n: string): boolean
	local s = n:lower()
	return s:find("curb", 1, true) ~= nil
		or s:find("kerb", 1, true) ~= nil
		or s:find("sidewalk", 1, true) ~= nil
		or n == "Footpath"
		or n == "ParkingFootpath"
		or n == "YardWalk"
		or n == "Тротуар"
		or n == "Бордюр"
end
local function lower(p: BasePart): number
	local f, s = p.CFrame, p.Size
	return p.Position.Y
		- 0.5
			* (math.abs(f.RightVector.Y) * s.X + math.abs(f.UpVector.Y) * s.Y + math.abs(
				f.LookVector.Y
			) * s.Z)
end
local function sample(list: { any }, p: BasePart, gap: number?)
	if #list < 60 then
		table.insert(
			list,
			{
				name = p:GetFullName(),
				x = math.round(p.Position.X),
				z = math.round(p.Position.Z),
				gap = gap and math.round(gap * 100) / 100,
			}
		)
	end
end
function Inspect.run(city: Instance): any
	local areas = {}
	local furniture = {}
	for _, p in city:GetDescendants() do
		if not p:IsA("BasePart") then
			continue
		end
		if pathName(p.Name) and p.Transparency < 0.97 and p.Size.Magnitude > 1 then
			table.insert(areas, p)
		end
		if
			p.Name == "TimetablePost"
			or p.Name == "Mast"
			or p.Name == "SharedMast"
			or p.Name == "TrolleyPole"
			or p.Name == "ShelterPost"
		then
			table.insert(furniture, p)
		end
	end
	local report = {
		pavement = #areas,
		supports = #furniture,
		isolatedCount = 0,
		floatingCount = 0,
		isolated = {},
		floating = {},
	}
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, areas
	params.MaxParts = 4
	for _, p in areas do
		local others =
			workspace:GetPartBoundsInBox(p.CFrame, p.Size + Vector3.new(1.3, 1.6, 1.3), params)
		local linked = false
		for _, other in others do
			if other ~= p then
				linked = true
				break
			end
		end
		if not linked then
			report.isolatedCount += 1
			sample(report.isolated, p)
		end
	end
	local road = city.Roads
	local rays = RaycastParams.new()
	rays.FilterType, rays.FilterDescendantsInstances, rays.RespectCanCollide =
		Enum.RaycastFilterType.Include,
		{ workspace.Terrain, road.CityV3, road.Baked_Stage1, city.TransitNetwork.Stops },
		true
	for _, p in furniture do
		local bottom = lower(p)
		local hit = workspace:Raycast(
			Vector3.new(p.Position.X, bottom + 0.45, p.Position.Z),
			Vector3.new(0, -24, 0),
			rays
		)
		if not hit or bottom - hit.Position.Y > 0.82 then
			report.floatingCount += 1
			sample(report.floating, p, if hit then bottom - hit.Position.Y else nil)
		end
	end
	return report
end
return Inspect
