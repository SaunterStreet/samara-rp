--!strict

-- EDIT authoring only. Input polygons/height columns are compiled from JSON by
-- Python. Neither this module nor HTTP/CSG construction runs in a game server.
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local GeometryService = game:GetService("GeometryService")
local Baker = {}

local function prismTriangle(a: Vector3, b: Vector3, c: Vector3, depth: number): { BasePart }
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then
		c, a = a, c
	elseif ac:Dot(ac) > bc:Dot(bc) then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right, back = ac:Cross(ab).Unit, bc.Unit
	local up = back:Cross(right).Unit
	local height = math.abs(ab:Dot(up))
	local result = {}
	for _, spec in
		{
			{ (a + b) / 2, right, back, math.abs(ab:Dot(back)) },
			{ (a + c) / 2, -right, -back, math.abs(ac:Dot(back)) },
		}
	do
		if height > 0.002 and spec[4] > 0.002 then
			local p = Instance.new("WedgePart")
			p.Size = Vector3.new(depth, height, spec[4])
			p.CFrame = CFrame.fromMatrix(spec[1], spec[2], up, spec[3])
			p.Anchored = true
			table.insert(result, p)
		end
	end
	return result
end

function Baker.start(baseUrl: string): any
	assert(
		RunService:IsStudio() and not RunService:IsRunning() and game.GameId == 0,
		"Offline baker requires Studio Edit"
	)
	assert(string.match(baseUrl, "^http://127%.0%.0%.1:%d+/$"), "Authoring input must be local")
	local state: any = { phase = "Loading", progress = 0, total = 0, done = false }
	task.spawn(function()
		local ok, problem = pcall(function()
			local scene = HttpService:JSONDecode(HttpService:GetAsync(baseUrl .. "scene.json"))
			local columns = buffer.fromstring(HttpService:GetAsync(baseUrl .. "columns.bin"))
			local old = workspace:FindFirstChild(scene.name)
			if old then
				old:Destroy()
			end
			local root = Instance.new("Model")
			root.Name = scene.name
			root:SetAttribute("Revision", scene.revision)
			root:SetAttribute("LayoutHash", scene.sourceHash)
			root:SetAttribute("GeneratorHash", scene.generatorHash)
			root.Parent = workspace
			state.model = root
			state.total = #scene.chunks
			state.phase = "Surfaces"
			local tiles: { [string]: Model } = {}
			for i, item in scene.chunks do
				local key = tostring(item.tile[1]) .. ":" .. tostring(item.tile[2])
				local tile = tiles[key]
				if not tile then
					tile = Instance.new("Model")
					tile.Name = "Tile_" .. key
					tile.ModelStreamingMode = Enum.ModelStreamingMode.Default
					tile.Parent = root
					tiles[key] = tile
				end
				local parts: { BasePart } = {}
				for _, t in item.triangles do
					local pts = {}
					for _, p in t do
						table.insert(pts, Vector3.new(p[1], item.top - item.depth / 2, p[2]))
					end
					for _, p in prismTriangle(pts[1], pts[2], pts[3], item.depth) do
						table.insert(parts, p)
					end
				end
				assert(#parts > 0, item.id)
				-- Axis-aligned seed lies wholly inside the prism. It gives the fused
				-- part world-aligned Top UVs without moving geometry after union.
				local seed = Instance.new("Part")
				seed.Anchored, seed.Size = true, Vector3.new(0.01, 0.01, 0.01)
				seed.CFrame = CFrame.new(item.seed[1], item.top - item.depth / 2, item.seed[2])
				local fused = GeometryService:UnionAsync(seed, parts, {
					SplitApart = false,
					CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
					RenderFidelity = Enum.RenderFidelity.Automatic,
				})
				seed:Destroy()
				for _, p in parts do
					p:Destroy()
				end
				assert(#fused == 1, "Unexpected split: " .. item.id)
				local p = fused[1] :: PartOperation
				p.Name = if string.sub(item.id, 1, 4) == "Curb"
					then "Curb"
					else string.match(item.id, "^[^/]+") :: string
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, true, true, false
				if p.Name == "TramRail" or p.Name == "R01Rail" or p.Name == "R01ApproachRail" then
					p.CanCollide, p.CanQuery = false, false
				end
				p.UsePartColor = true
				p.Material = Enum.Material[item.material]
				p.MaterialVariant = item.variant or ""
				p.Color = Color3.fromRGB(item.color[1], item.color[2], item.color[3])
				p:SetAttribute("SurfaceId", item.id)
				p:SetAttribute("SurfaceTop", item.top)
				p:SetAttribute("SourceTriangles", #item.triangles)
				p.Parent = tile
				if item.paintAtlas then
					local a = item.paintAtlas
					local d = Instance.new("Decal")
					d.Name, d.Face, d.Texture = "RoadPaint", Enum.NormalId.Top, a.assetId
					local bounds = p.ExtentsCFrame.Position
					local x1 = bounds.X + p.ExtentsSize.X / 2
					local z1 = bounds.Z + p.ExtentsSize.Z / 2
					d.UVScale = Vector2.new(p.Size.X, p.Size.Z) * (a.inner / a.tileSize / a.res)
					d.UVOffset = Vector2.new(
						(
							a.col * a.cell
							+ a.pad
							+ (a.min[1] + a.tileSize - x1) / a.tileSize * a.inner
						) / a.res,
						(
							a.row * a.cell
							+ a.pad
							+ (a.min[2] + a.tileSize - z1) / a.tileSize * a.inner
						) / a.res
					)
					d.Parent = p
				end
				state.progress = i
				task.wait()
			end
			state.phase = "Fixtures"
			for i, item in scene.primitives do
				local p = Instance.new("Part")
				p.Name, p.Anchored = item.name, true
				p.Size = Vector3.new(item.size[1], item.size[2], item.size[3])
				p.CFrame = CFrame.new(item.position[1], item.position[2], item.position[3])
					* CFrame.Angles(0, item.yaw or 0, 0)
					* CFrame.Angles(item.pitch or 0, 0, 0)
				local upright = item.name:find("Pole")
					or item.name:find("Post")
					or item.name:find("Signal")
					or item.name:find("Lamp")
					or item.name == "StopPlate"
				if upright then
					assert(not item.pitch or math.abs(item.pitch) < 0.001, "Tilted upright fixture")
					local yaw = item.yaw or 0
					p.CFrame = CFrame.lookAt(
						p.Position,
						p.Position + Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)),
						Vector3.yAxis
					)
					p:SetAttribute("RoadUpright", true)
				end
				p.Shape = Enum.PartType[item.shape or "Block"]
				p.Material = Enum.Material[item.material]
				p.Color = Color3.fromRGB(item.color[1], item.color[2], item.color[3])
				p.CanCollide, p.CanQuery, p.CanTouch = item.collide, item.collide, false
				p.CastShadow = item.collide
				p:SetAttribute("SurfaceId", "Fixture/" .. i)
				if item.stopId then
					p:SetAttribute("StopId", item.stopId)
				end
				if item.axis then
					p:SetAttribute("Axis", item.axis)
				end
				if item.junction then
					p:SetAttribute("Junction", item.junction)
					p:SetAttribute("PhaseGroup", item.phaseGroup)
					p:SetAttribute("PhaseCount", item.phaseCount)
				end
				p.Parent = root
				if i % 100 == 0 then
					task.wait()
				end
			end
			local spawn = Instance.new("SpawnLocation")
			spawn.Name, spawn.Size = "PrototypeSpawn", Vector3.new(8, 1, 8)
			spawn.CFrame = CFrame.new(scene.spawn[1], scene.spawn[2] + 0.5, scene.spawn[3])
			spawn.Anchored, spawn.CanCollide, spawn.CanTouch, spawn.Transparency, spawn.Neutral, spawn.Duration =
				true, false, false, 1, true, 0
			spawn.Parent = root
			state.phase = "Terrain"
			local terrain = workspace.Terrain
			terrain:Clear()
			local info = scene.terrain
			local mn, mx = info.min, info.max
			local materials = {
				Enum.Material.Grass,
				Enum.Material.Ground,
				Enum.Material.Mud,
				Enum.Material.Sand,
				Enum.Material.Rock,
			}
			state.total = math.ceil(info.nx / 64) * math.ceil(info.nz / 64)
			state.progress = 0
			for cx = 0, info.nx - 1, 64 do
				for cz = 0, info.nz - 1, 64 do
					local nx, nz = math.min(64, info.nx - cx), math.min(64, info.nz - cz)
					local mat, solid, liquid = {}, {}, {}
					for x = 1, nx do
						mat[x], solid[x], liquid[x] = {}, {}, {}
						for y = 1, mx[2] - mn[2] do
							mat[x][y], solid[x][y], liquid[x][y] = {}, {}, {}
							local low = (mn[2] + y - 1) * 4
							for z = 1, nz do
								local offset = ((cx + x - 1) * info.nz + cz + z - 1) * 4
								local height = buffer.readi16(columns, offset) / 256
								local code = buffer.readu8(columns, offset + 2)
								local water = buffer.readu8(columns, offset + 3)
								local occupancy = math.clamp((height - low) / 4, 0, 1)
								mat[x][y][z] = if occupancy > 0
									then materials[code]
									else Enum.Material.Air
								solid[x][y][z] = occupancy
								liquid[x][y][z] = if water == 255 or occupancy >= 1
									then 0
									else math.clamp((water / 4 - 32 - low) / 4, 0, 1)
							end
						end
					end
					terrain:WriteVoxelChannels(
						Region3.new(
							Vector3.new((mn[1] + cx) * 4, mn[2] * 4, (mn[3] + cz) * 4),
							Vector3.new((mn[1] + cx + nx) * 4, mx[2] * 4, (mn[3] + cz + nz) * 4)
						),
						4,
						{ SolidMaterial = mat, SolidOccupancy = solid, LiquidOccupancy = liquid }
					)
					state.progress += 1
					task.wait()
				end
			end
			local region = terrain:CopyRegion(
				Region3int16.new(
					Vector3int16.new(mn[1], mn[2], mn[3]),
					Vector3int16.new(mx[1], mx[2], mx[3])
				)
			)
			region.Name = "CityV2TerrainRegion"
			region:SetAttribute("MinCell", Vector3.new(mn[1], mn[2], mn[3]))
			region:SetAttribute("Revision", scene.revision)
			state.region, state.scene, state.phase = region, scene, "Done"
			state.done = true
		end)
		if not ok then
			state.error, state.done, state.phase = tostring(problem), true, "Failed"
		end
	end)
	return state
end

return Baker
