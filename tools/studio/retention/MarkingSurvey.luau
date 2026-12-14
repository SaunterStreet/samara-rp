--!strict
local Survey = {}
local V = Vector3.new
local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end
local function inside(p: Vector3, shape: any): boolean
	if math.abs(p.X - shape.x) > 145 or math.abs(p.Z - shape.z) > 145 then
		return false
	end
	local hit = false
	local last = shape.points[#shape.points]
	for _, curr in shape.points do
		if
			(curr[2] > p.Z) ~= (last[2] > p.Z)
			and p.X < (last[1] - curr[1]) * (p.Z - curr[2]) / (last[2] - curr[2]) + curr[1]
		then
			hit = not hit
		end
		last = curr
	end
	return hit
end
local function inConflict(p: Vector3, areas: any): boolean
	for _, area in areas do
		if inside(p, area) then
			return true
		end
	end
	return false
end
local function conflict(part: BasePart, delta: Vector3, areas: any): boolean
	for _, i in { -0.48, 0, 0.48 } do
		for _, j in { -0.48, 0.48 } do
			if
				inConflict(
					part.CFrame:PointToWorldSpace(V(part.Size.X * j, 0, part.Size.Z * i)) + delta,
					areas
				)
			then
				return true
			end
		end
	end
	return false
end
local function buildRays(roads: Instance): RaycastParams
	local v = roads.CityV3
	local include =
		{ v.Asphalt, v.Sidewalk, v.Median, v.VolgaBridge, v.EnvironmentSurfaces, workspace.Terrain }
	local early = roads:FindFirstChild("Baked_Stage1")
	if early then
		table.insert(include, early)
	end
	for _, name in
		{ "Roadbed", "TurnCurbs", "PavementBorder", "VergePaving", "RoadBed", "PlatformFootings" }
	do
		local p = roads:FindFirstChild(name, true)
		if p then
			table.insert(include, p)
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, include, true
	return ray
end
local function pavement(at: Vector3, params: RaycastParams): number?
	local hit = workspace:Raycast(at + V(0, 7, 0), V(0, -18, 0), params)
	if not hit then
		return nil
	end
	local k = hit.Instance.Name:lower()
	if
		hit.Material == Enum.Material.Asphalt
		or k:find("asphalt", 1, true)
		or k == "bridgedeck"
		or k == "roadlane"
		or k == "roaddeck"
	then
		return hit.Position.Y
	end
	return nil
end
local function surfaceAt(part: BasePart, t: number, delta: Vector3, ray: RaycastParams): boolean
	local at = part.CFrame * V(0, 0, t) + delta
	local right = part.CFrame.RightVector * part.Size.X * 0.46
	return pavement(at, ray) ~= nil
		and pavement(at - right, ray) ~= nil
		and pavement(at + right, ray) ~= nil
end
local function supported(part: BasePart, offset: Vector3, ray: RaycastParams): boolean
	for _, t in { -0.48, 0, 0.48 } do
		if not surfaceAt(part, t * part.Size.Z, offset, ray) then
			return false
		end
	end
	return true
end
local function trim(part: BasePart, archive: Instance, ray: RaycastParams, report: any)
	local length = part.Size.Z
	local n = math.max(3, math.ceil(length / 0.32))
	local longest, first, run = 0, 0, 0
	for i = 0, n do
		local at = -length / 2 + length * (i + 0.5) / (n + 1)
		if surfaceAt(part, at, Vector3.zero, ray) then
			run += 1
			if run > longest then
				longest, first = run, i - run + 1
			end
		else
			run = 0
		end
	end
	local step = length / (n + 1)
	-- Only retain paint wholly on the road. Limit extremely short fragments.
	if longest * step < 0.8 then
		part.Parent = archive
		report.archived += 1
		return
	end
	local mid = -length / 2 + (first + longest / 2) * step
	part.CFrame = part.CFrame * CFrame.new(0, 0, mid)
	part.Size = V(part.Size.X, part.Size.Y, math.max(0.4, longest * step - 0.15))
	if supported(part, Vector3.zero, ray) then
		report.trimmed += 1
	else
		part.Parent = archive
		report.archived += 1
	end
end
local function safePaint(
	eq: Instance,
	city: Instance,
	archive: Instance,
	ray: RaycastParams,
	report: any
): { BasePart }
	local cross = {}
	local stopGroups = {}
	local plan = game.HttpService:JSONDecode(city.TransitNetwork.ServicePlan.Value)
	for id, stop in plan.stops do
		local foot, road = V(stop.at[1], 0, stop.at[2]), V(stop.road[1], 0, stop.road[2])
		if (foot - road).Magnitude > 0.1 then
			stopGroups[id] = { at = foot, dir = (road - foot).Unit, paint = {} }
		end
	end
	for _, p in eq.Paint:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "Crosswalk" then
			report.crosswalkStripes += 1
			if not supported(p, Vector3.zero, ray) then
				trim(p, archive, ray, report)
			end
			if p.Parent == eq.Paint then
				table.insert(cross, p)
			end
		elseif p.Name == "BusBay" then
			report.stopZigzags += 1
			local nearest = nil
			local distance = math.huge
			for _, s in stopGroups do
				local d = (flat(p.Position) - s.at).Magnitude
				if d < distance then
					nearest, distance = s, d
				end
			end
			if nearest then
				table.insert(nearest.paint, p)
			end
		end
	end
	for _, s in stopGroups do
		if #s.paint == 0 then
			continue
		end
		local function fits(delta: Vector3): boolean
			for _, p in s.paint do
				if not supported(p, delta, ray) or not supported(p, delta - s.dir * 0.95, ray) then
					return false
				end
			end
			return true
		end
		if fits(Vector3.zero) then
			continue
		end
		local offset = nil
		for i = 1, 12 do
			if fits(s.dir * i * 0.35) then
				offset = s.dir * i * 0.35
				break
			end
		end
		if offset then
			for _, p in s.paint do
				p.CFrame += offset
			end
			report.baysShifted += 1
		else
			for _, p in s.paint do
				if not supported(p, Vector3.zero, ray) then
					trim(p, archive, ray, report)
				end
			end
		end
	end
	return cross
end
local function crossingMargin(sensor: BasePart, stripes: { BasePart }): number
	local ahead, side = sensor.CFrame.LookVector, sensor.CFrame.RightVector
	local gap = math.huge
	for _, stripe in stripes do
		local diff = flat(stripe.Position - sensor.Position)
		local along = diff:Dot(ahead)
		if
			along > -15
			and along < 35
			and math.abs(diff:Dot(side)) < sensor.Size.X * 0.5 + 1
			and math.abs(stripe.CFrame.LookVector:Dot(ahead)) > 0.83
		then
			gap = math.min(gap, along - stripe.Size.Z * 0.5)
		end
	end
	return gap
end
local function stopAndArrows(
	eq: Instance,
	areas: any,
	cross: { BasePart },
	ray: RaycastParams,
	report: any
)
	local stopPaint = {}
	for _, p in eq.Paint:GetChildren() do
		if p.Name == "StopLine" and p:IsA("BasePart") then
			table.insert(stopPaint, p)
		end
	end
	local handled = {}
	for _, sensor in eq.StopLines:GetChildren() do
		if not sensor:IsA("BasePart") or sensor:GetAttribute("Mode") ~= "Road" then
			continue
		end
		local forward = sensor.CFrame.LookVector
		local strips = {}
		for _, p in stopPaint do
			local diff = flat(sensor.Position - p.Position)
			if
				math.abs(diff:Dot(forward)) < 1.2
				and math.abs(diff:Dot(sensor.CFrame.RightVector)) < sensor.Size.X / 2 + 1
				and math.abs(p.CFrame.LookVector:Dot(forward)) < 0.25
			then
				table.insert(strips, p)
				handled[p] = true
			end
		end
		local oldGap = crossingMargin(sensor, cross)
		local shift = math.max(0, 4 - oldGap)
		for _, p in strips do
			while shift < 35 and conflict(p, -forward * shift, areas) do
				shift += 1
			end
		end
		if shift > 0.05 and #strips > 0 then
			assert(shift < 35, sensor.Name .. " excessive stop line move")
			for _, p in strips do
				local at = p.Position - forward * shift
				local ground = assert(pavement(at, ray), p.Name .. " off road")
				p.CFrame += V(
					at.X - p.Position.X,
					ground + 0.034 - p.Position.Y,
					at.Z - p.Position.Z
				)
				report.linesMoved += 1
			end
			-- Use the same real stop position for the enforcement camera.
			sensor.CFrame -= forward * shift
		end
		report.sensors += 1
		local finalGap = crossingMargin(sensor, cross)
		if finalGap ~= math.huge then
			report.clearance = math.min(report.clearance, finalGap)
		end
	end
	for _, p in stopPaint do
		report.stopStripes += 1
		if conflict(p, Vector3.zero, areas) then
			assert(not handled[p], "Regulated stop line inside junction after layout")
			local nearest = nil
			local distance = math.huge
			for _, a in areas do
				local d = (flat(p.Position) - V(a.x, 0, a.z)).Magnitude
				if d < distance then
					nearest, distance = a, d
				end
			end
			local away = (flat(p.Position) - V(nearest.x, 0, nearest.z)).Unit
			local amount = 0
			while amount < 35 and conflict(p, away * amount, areas) do
				amount += 1
			end
			assert(
				amount < 35 and supported(p, away * amount, ray),
				"Unregulated stop line needs manual adjustment"
			)
			p.CFrame += away * amount
			report.linesMoved += 1
		end
	end
	for _, m in eq.LaneArrows:GetChildren() do
		if not m:IsA("Model") then
			continue
		end
		local base = m.Name:match("^(J_.-_%d+)%a+$")
		local s = base and eq.StopLines:FindFirstChild(base)
		if not s or not s:IsA("BasePart") then
			continue
		end
		local forward = s.CFrame.LookVector
		local parts = {}
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				table.insert(parts, p)
			end
		end
		local function clear(distance: number): boolean
			for _, p in parts do
				if conflict(p, -forward * distance, areas) then
					return false
				end
				for _, i in { -1, 1 } do
					for _, j in { -1, 1 } do
						local endPoint =
							p.CFrame:PointToWorldSpace(V(i * p.Size.X / 2, 0, j * p.Size.Z / 2))
						if (endPoint - s.Position):Dot(forward) - distance > -3 then
							return false
						end
					end
				end
			end
			return true
		end
		local distance = 0
		while distance < 44 and not clear(distance) do
			distance += 1
		end
		assert(distance < 44, "Arrow in conflict area: " .. m.Name)
		if distance > 0 then
			for _, p in parts do
				assert(
					pavement(p.Position - forward * distance, ray),
					"Arrow outside road " .. m.Name
				)
			end
			m:PivotTo(m:GetPivot() - forward * distance)
			report.arrowsMoved += 1
		end
		report.arrows += 1
	end
end
function Survey.install(city: Instance, areas: any, archive: Instance): any
	local eq = city.Roads.OrderEquipment
	local report = {
		crosswalkStripes = 0,
		stopZigzags = 0,
		baysShifted = 0,
		trimmed = 0,
		archived = 0,
		linesMoved = 0,
		arrowsMoved = 0,
		sensors = 0,
		stopStripes = 0,
		arrows = 0,
		clearance = 1000,
	}
	local ray = buildRays(city.Roads)
	local cross = safePaint(eq, city, archive, ray, report)
	report.crossingEnds = require(script.Parent.CrosswalkEnds).extend(
		eq,
		city,
		cross,
		function(p, delta)
			return supported(p, delta, ray)
		end,
		function(at)
			return pavement(at, ray)
		end,
		areas,
		conflict
	)
	stopAndArrows(eq, areas, cross, ray, report)
	return report
end
return Survey
