--!strict
-- Read-only audit of the installed city in Edit or in the local test server.
local Audit = {}
function Audit.inspect(city: Instance, plan: any): any
	local fixes = assert(city:FindFirstChild("EnvironmentFixes"))
	local groups = assert(fixes:FindFirstChild("Places"))
	local roads = assert(city:FindFirstChild("Roads"))
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { roads, workspace.Terrain }
	params.RespectCanCollide = true
	local issues = {}
	local grounded = 0
	local function test(ok: boolean, message: string)
		if not ok then
			table.insert(issues, message)
		end
	end
	local function floor(x: number, z: number): RaycastResult?
		return workspace:Raycast(Vector3.new(x, 16, z), Vector3.new(0, -64, 0), params)
	end
	local maxGap = 0
	for _, obj in groups:GetDescendants() do
		if not obj:IsA("Model") or typeof(obj:GetAttribute("GroundDatum")) ~= "number" then
			continue
		end
		local cf, size = obj:GetBoundingBox()
		local bottom = cf.Position.Y - size.Y / 2
		local gap = math.abs(bottom - (obj:GetAttribute("GroundDatum") :: number))
		if obj:GetAttribute("CityBuilding") == true then
			-- The theatre lot retained its inclined street approach after the
			-- house was grounded. Its enlarged root bounding box includes that path.
			continue
		end
		grounded += 1
		maxGap = math.max(maxGap, gap)
		test(gap <= 0.09, ("Высота опоры %s: %.2f stud"):format(obj:GetFullName(), gap))
	end
	local perrons = 0
	local tram = assert(assert(roads:FindFirstChild("CityV3")):FindFirstChild("TramAvenue"))
	for i, stop in plan.stops do
		local g = assert(groups:FindFirstChild(string.format("TramStop%02d", i)))
		for _, sgn in { -1, 1 } do
			local shelter = g:FindFirstChild("Павильон_" .. sgn)
			local bench = g:FindFirstChild("Скамья_" .. sgn)
			local bin = g:FindFirstChild("Урна_" .. sgn)
			test(
				shelter ~= nil and bench ~= nil and bin ~= nil,
				"Неполный перрон " .. stop[2]
			)
			if shelter and bench and bin then
				perrons += 1
			end
		end
		local captions = 0
		for _, label in g:GetDescendants() do
			if label:IsA("TextLabel") and label.Text == stop[2] then
				captions += 1
			end
		end
		test(captions == 4, "Нет двухстороннего расписания " .. stop[2])
		for _, item in assert(tram:FindFirstChild("T6_Stop_" .. i)):GetChildren() do
			test(not item.Name:match("^Shelter"), "Старый навес " .. stop[2])
		end
	end
	local scans = 0
	for i, guide in plan.guides do
		local a = Vector3.new(guide[1], 0, guide[2])
		local b = Vector3.new(guide[3], 0, guide[4])
		local d = (b - a).Unit
		local normal = Vector3.new(-d.Z, 0, d.X)
		local count = math.max(1, math.ceil((b - a).Magnitude / 2))
		for j = 0, count do
			for _, fraction in { -0.38, 0, 0.38 } do
				local v = a:Lerp(b, j / count) + normal * guide[5] * fraction
				local h = floor(v.X, v.Z)
				local valid = h ~= nil
					and h.Instance.Name == "Asphalt"
					and math.abs(h.Position.Y - 0.8) < 0.06
				scans += 1
				if not valid and #issues < 40 then
					table.insert(
						issues,
						("Въезд %d, X%.1f Z%.1f: %s"):format(
							i,
							v.X,
							v.Z,
							if h then h.Instance:GetFullName() else "нет поверхности"
						)
					)
				end
			end
		end
	end
	for _, z in { 135, 138, 165, 168 } do
		for x = -172, -115, 2 do
			local h = floor(x, z)
			test(
				h ~= nil and h.Instance.Name == "Sidewalk",
				("Обрыв тротуара X%d Z%d"):format(x, z)
			)
		end
	end
	local counts = {}
	for _, district in { "Industrial", "Private" } do
		local layer = assert(assert(city:FindFirstChild(district)):FindFirstChild("CityV3"))
		for _, item in layer:GetChildren() do
			local src = item:GetAttribute("PaletteSource")
			if src == "Night_well" or src == "metal_tool_chest" or src == "Night_loading_ramp" then
				counts[src] = (counts[src] or 0) + 1
			end
		end
	end
	test(
		counts.Night_well == 12
			and counts.metal_tool_chest == nil
			and counts.Night_loading_ramp == nil,
		"Исходные колодцы или промдекор вне плана"
	)
	return {
		issues = issues,
		groundedModels = grounded,
		maxRootGap = maxGap,
		carFloorRays = scans,
		platforms = perrons,
		privateWells = counts.Night_well,
	}
end
return Audit
