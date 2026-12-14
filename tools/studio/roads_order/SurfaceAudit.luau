--!strict
-- Read-only, works in Edit or on the Play server. Walking/driving still require player input.
local Audit = {}
local V = Vector3.new
function Audit.run(city: Instance): any
	local roads = city.Roads
	local v3 = roads.CityV3
	local roadParts: { Instance } = { v3.Asphalt }
	for _, group in { v3.EnvironmentSurfaces, v3.VolgaBridge, roads.Baked_Stage1 } do
		for _, p in group:GetDescendants() do
			if p:IsA("BasePart") and (p.Name:match("^Asphalt") or p.Name == "BridgeDeck") then
				table.insert(roadParts, p)
			end
		end
	end
	local road, soil = RaycastParams.new(), RaycastParams.new()
	road.FilterType, road.FilterDescendantsInstances, road.RespectCanCollide =
		Enum.RaycastFilterType.Include, roadParts, true
	soil.FilterType, soil.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, { workspace.Terrain }
	local report = { samples = 0, missing = 0, grade = 0, vegetation = 0, examples = {} :: { any } }
	local function mark(why: string, p: BasePart, at: Vector3, delta: number)
		if #report.examples < 40 then
			table.insert(report.examples, {
				why,
				p.Name,
				math.round(at.X * 100) / 100,
				math.round(at.Z * 100) / 100,
				math.round(delta * 100) / 100,
			})
		end
	end
	for _, p in roads.OrderEquipment.Paint:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		for _, f in { -0.47, 0, 0.47 } do
			local at = p.Position + p.CFrame.LookVector * p.Size.Z * f
			local start = V(at.X, 80, at.Z)
			local ground = workspace:Raycast(start, V(0, -160, 0), road)
			if ground and ground.Instance.Name == "AsphaltSubgrade" then
				-- A join can be narrower than a millimetre. Measure the visible crown on
				-- either side as well as the existence of the recessed physical support.
				for _, d in { { 0, 0.04 }, { 0.04, 0 }, { 0, -0.04 }, { -0.04, 0 } } do
					local neighbour =
						workspace:Raycast(start + V(d[1], 0, d[2]), V(0, -160, 0), road)
					if neighbour and neighbour.Instance.Name ~= "AsphaltSubgrade" then
						ground = neighbour
						break
					end
				end
			end
			local grass = workspace:Raycast(start, V(0, -160, 0), soil)
			report.samples += 1
			if not ground then
				report.missing += 1
				mark("Missing", p, at, 0)
				continue
			end
			local delta = at.Y - ground.Position.Y
			if math.abs(delta - 0.034) > 0.065 then
				report.grade += 1
				mark("Grade", p, at, delta)
			end
			if grass and grass.Position.Y > ground.Position.Y + 0.045 then
				report.vegetation += 1
				mark("Terrain", p, at, grass.Position.Y - ground.Position.Y)
			end
		end
	end
	return report
end
return Audit
