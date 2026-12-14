--!strict
-- Finite edge columns only. Both rays must hit inside the same four-stud column.
local Border = {}
local Terrain = workspace.Terrain
local Storage = game:GetService("ServerStorage")
local Run = game:GetService("RunService")
local V = Vector3.new
local cap = 80 / 255
local archiveName = "SouthernPavementEdgeVoxels"

local function region(x: number, z: number): Region3
	return Region3.new(V(x, -4, z), V(x + 4, 0, z + 4))
end

local function include(objects: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = objects
	params.RespectCanCollide = true
	return params
end

local function intersectsGrass(
	x: number,
	z: number,
	paved: RaycastParams,
	grass: RaycastParams
): boolean
	for _, offsetX in { 0.18, 0.9, 2, 3.1, 3.82 } do
		for _, offsetZ in { 0.18, 0.9, 2, 3.1, 3.82 } do
			local origin = V(x + offsetX, 6, z + offsetZ)
			local down = V(0, -10, 0)
			local pavement = workspace:Raycast(origin, down, paved)
			if pavement then
				local soil = workspace:Raycast(origin, down, grass)
				if
					soil
					and soil.Material == Enum.Material.Grass
					and soil.Position.Y > pavement.Position.Y + 0.025
				then
					return true
				end
			end
		end
	end
	return false
end

function Border.plan(city: Instance, candidates: { { number } }): any
	local roads = city.Roads
	local surface = roads.CityV3
	local paved = include({ surface.Asphalt, surface.Sidewalk, surface.EnvironmentSurfaces })
	local grass = include({ Terrain })
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = {
		Terrain,
		surface.Asphalt,
		surface.Sidewalk,
		surface.EnvironmentSurfaces,
		city.Markers,
		city.Doors,
		roads.OrderEquipment.Paint,
	}
	local cells, protected = {}, {}
	for index, cell in candidates do
		local x, z = cell[1], cell[2]
		if intersectsGrass(x, z, paved, grass) then
			local ch = Terrain:ReadVoxelChannels(
				region(x, z),
				4,
				{ "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
			)
			local occupancy = ch.SolidOccupancy[1][1][1]
			if
				ch.SolidMaterial[1][1][1] == Enum.Material.Grass
				and occupancy > 0.51
				and ch.LiquidOccupancy[1][1][1] == 0
			then
				local obstruction = nil
				-- Include the interpolation fringe; a near house, porch or grounded prop
				-- wins over shaving a sliver of grass beside its original foundation.
				for _, part in
					workspace:GetPartBoundsInBox(
						CFrame.new(x + 2, 2, z + 2),
						V(6.2, 5, 6.2),
						overlap
					)
				do
					if
						part:IsDescendantOf(city) and (part.CanCollide or part.Transparency < 0.99)
					then
						obstruction = part:GetFullName()
						break
					end
				end
				if obstruction then
					table.insert(protected, { x, z, obstruction })
				else
					table.insert(cells, { x, z, occupancy })
				end
			end
		end
		if index % 60 == 0 then
			task.wait()
		end
	end
	return { cells = cells, protected = protected }
end

function Border.install(city: Instance, candidates: { { number } }): any
	assert(not Run:IsRunning(), "Только в Edit")
	local plan = Border.plan(city, candidates)
	local archive = Storage:FindFirstChild("_archive") or Instance.new("Folder")
	archive.Name, archive.Parent = "_archive", Storage
	local backup = archive:FindFirstChild(archiveName) or Instance.new("Folder")
	backup.Name, backup.Parent = archiveName, archive
	for _, row in plan.cells do
		local x, z, old = row[1], row[2], row[3]
		local key = string.format("%d_%d", x, z)
		if not backup:FindFirstChild(key) then
			local entry = Instance.new("NumberValue")
			entry.Name, entry.Value = key, old
			entry.Parent = backup
		end
		Terrain:WriteVoxelChannels(region(x, z), 4, {
			SolidMaterial = { { { Enum.Material.Grass } } },
			SolidOccupancy = { { { cap } } },
		})
	end
	return { changed = #plan.cells, protected = plan.protected, backup = backup:GetFullName() }
end

function Border.restore(): number
	assert(not Run:IsRunning(), "Только в Edit")
	local archive = Storage:FindFirstChild("_archive")
	local backup = archive and archive:FindFirstChild(archiveName)
	if not backup then
		return 0
	end
	local restored = 0
	for _, entry in backup:GetChildren() do
		local sx, sz = string.match(entry.Name, "^(-?%d+)_(-?%d+)$")
		local x, z = tonumber(sx), tonumber(sz)
		if not x or not z or not entry:IsA("NumberValue") then
			continue
		end
		local bounds = region(x, z)
		local state = Terrain:ReadVoxelChannels(
			bounds,
			4,
			{ "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
		)
		if
			state.SolidMaterial[1][1][1] == Enum.Material.Grass
			and math.abs(state.SolidOccupancy[1][1][1] - cap) < 0.002
			and state.LiquidOccupancy[1][1][1] == 0
		then
			Terrain:WriteVoxelChannels(bounds, 4, {
				SolidMaterial = state.SolidMaterial,
				SolidOccupancy = { { { entry.Value } } },
			})
			restored += 1
		end
	end
	return restored
end

return Border
