--!strict
-- Edit/Studio diagnostic only; checks actual saved collision geometry and Terrain.
local Audit = {}
function Audit.start(root: Model, source: any): any
	assert(game:GetService("RunService"):IsStudio(), "Studio audit only")
	local result: any = {
		done = false,
		samples = 0,
		tilted = {},
		terrainHits = {},
		missingRoad = {},
		clearanceViolations = {},
		minimumTerrainGap = 1000000,
		checkedUprights = 0,
	}
	task.spawn(function()
		local ok, err = pcall(function()
			local roads: { Instance } = { workspace.Terrain }
			for _, p in root:GetDescendants() do
				if not p:IsA("BasePart") then
					continue
				end
				if p.Name == "Asphalt" then
					table.insert(roads, p)
				end
				if
					p:GetAttribute("RoadUpright")
					or p.Name:find("Pole")
					or p.Name:find("Post")
					or p.Name == "StopPlate"
				then
					result.checkedUprights += 1
					local angle =
						math.deg(math.acos(math.clamp(p.CFrame.UpVector:Dot(Vector3.yAxis), -1, 1)))
					if angle > 2 then
						table.insert(
							result.tilted,
							{ id = p:GetAttribute("SurfaceId"), degrees = angle }
						)
					end
				end
				if p.Name == "Asphalt" then
					assert(
						p.Material == Enum.Material.Asphalt
							and p.MaterialVariant == "SamaraAsphaltB2",
						"Different junction material"
					)
					assert(
						p.Color.R > 0.999 and p.Color.G > 0.999 and p.Color.B > 0.999,
						"Different junction tint"
					)
				end
			end
			local params = RaycastParams.new()
			params.FilterType, params.FilterDescendantsInstances =
				Enum.RaycastFilterType.Include, roads
			local terrainOnly = RaycastParams.new()
			terrainOnly.FilterType, terrainOnly.FilterDescendantsInstances =
				Enum.RaycastFilterType.Include, { workspace.Terrain }
			local seen: { [string]: boolean } = {}
			local function cross(a: any, b: any, x: number, z: number): number
				return (b[1] - a[1]) * (z - a[2]) - (b[2] - a[2]) * (x - a[1])
			end
			for ci, chunk in source.chunks do
				if not chunk.id:match("^Asphalt/") then
					continue
				end
				for _, tri in chunk.triangles do
					local a, b, c = tri[1], tri[2], tri[3]
					local x1, x2 =
						math.ceil((math.min(a[1], b[1], c[1]) - 0.25) / 4) * 4 + 0.25,
						math.max(a[1], b[1], c[1])
					local z1, z2 =
						math.ceil((math.min(a[2], b[2], c[2]) - 0.25) / 4) * 4 + 0.25,
						math.max(a[2], b[2], c[2])
					for x = x1, x2, 4 do
						for z = z1, z2, 4 do
							local u, v, w = cross(a, b, x, z), cross(b, c, x, z), cross(c, a, x, z)
							if
								not (
									(u >= -0.0001 and v >= -0.0001 and w >= -0.0001)
									or (u <= 0.0001 and v <= 0.0001 and w <= 0.0001)
								)
							then
								continue
							end
							local key = tostring(x) .. ":" .. tostring(z)
							if seen[key] then
								continue
							end
							seen[key] = true
							local hit = workspace:Raycast(
								Vector3.new(x, chunk.top + 64, z),
								Vector3.new(0, -96, 0),
								params
							)
							result.samples += 1
							local ground = workspace:Raycast(
								Vector3.new(x, chunk.top + 64, z),
								Vector3.new(0, -96, 0),
								terrainOnly
							)
							if ground then
								local gap = chunk.top - ground.Position.Y
								result.minimumTerrainGap = math.min(result.minimumTerrainGap, gap)
								if gap < 4 then
									table.insert(
										result.clearanceViolations,
										{ x = x, z = z, gap = gap }
									)
								end
							end
							if hit and hit.Instance == workspace.Terrain then
								table.insert(
									result.terrainHits,
									{ x = x, z = z, y = hit.Position.Y }
								)
							elseif not hit then
								table.insert(result.missingRoad, { x = x, z = z })
							end
						end
					end
				end
				if ci % 8 == 0 then
					task.wait()
				end
			end
		end)
		if not ok then
			result.error = tostring(err)
		end
		result.done = true
	end)
	return result
end
return Audit
