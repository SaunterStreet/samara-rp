--!strict
-- Link the existing opening in the street pavement to the brick house's rendered steps.
local TheatreWalk = {}
local up = Vector3.yAxis

local function triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, like: BasePart)
	if (c - a).Magnitude > (b - a).Magnitude then
		b, c = c, b
	end
	if (c - b).Magnitude > (a - b).Magnitude then
		a, c = c, a
	end
	local line = (b - a).Unit
	local foot = a + line * (c - a):Dot(line)
	local rise = c - foot
	for _, tip in { a, b } do
		local edge = tip - foot
		if edge.Magnitude < 0.025 then
			continue
		end
		local y, z = rise.Unit, -edge.Unit
		local x = y:Cross(z)
		local topNormal = if x.Y >= 0 then x else -x
		local w = Instance.new("WedgePart")
		w.Name = "Покрытие"
		w.Size = Vector3.new(1.6, rise.Magnitude, edge.Magnitude)
		w.CFrame = CFrame.fromMatrix(foot + (rise + edge) / 2 - topNormal * 0.8, x, y, z)
		w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch = true, true, true, false
		w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		w.Material, w.Color = like.Material, like.Color
		w.Parent = parent
	end
end

local function curb(roads: Instance, oldLip: Vector3, z: number): Vector3
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { roads, workspace.Terrain }
	local function cast(x: number): RaycastResult
		return assert(
			workspace:Raycast(Vector3.new(x, 12, z), -up * 48, rp),
			"Нет земли у тротуара"
		)
	end
	local lo, hi = oldLip.X - 2, oldLip.X + 2
	assert(
		cast(lo).Instance.Name == "Sidewalk" and cast(hi).Instance == workspace.Terrain,
		"Сместилась кромка тротуара"
	)
	for _ = 1, 16 do
		local x = (lo + hi) / 2
		if cast(x).Instance.Name == "Sidewalk" then
			lo = x
		else
			hi = x
		end
	end
	return Vector3.new((lo + hi) / 2, cast(lo - 0.1).Position.Y, z)
end

function TheatreWalk.apply(city: Instance): any
	assert(
		game:GetService("RunService"):IsStudio() and not game:GetService("RunService"):IsRunning(),
		"Требуется Edit"
	)
	assert(
		city == workspace:FindFirstChild("City"),
		"Требуется открытый город"
	)
	local history = assert(game:GetService("ServerStorage"):FindFirstChild("_archive"))
	local fix = assert(city:FindFirstChild("EnvironmentFixes"))
	local home = assert(
		assert(assert(fix:FindFirstChild("Places")):FindFirstChild("Theatre")):FindFirstChild(
			"Театральный дом"
		)
	)
	if home:FindFirstChild("Дорожка к ступеням") then
		return { installed = true }
	end
	local apron = assert(home:FindFirstChild("Подход")) :: BasePart
	local steps = assert(home:FindFirstChild("F_03_00")) :: MeshPart
	assert(
		steps.MeshId == "rbxassetid://113131989022694",
		"У частного дома изменились ступени"
	)
	local bin = assert(
		assert(assert(city:FindFirstChild("Historic")):FindFirstChild("CityV3")):FindFirstChild(
			"Night_soviet_bin_431"
		)
	)
	assert(
		bin:GetAttribute("PaletteSource") == "Night_soviet_bin",
		"У тротуара другой объект"
	)
	local road = assert(city:FindFirstChild("Roads"))
	local lip = apron.Position - apron.CFrame.LookVector * apron.Size.Z / 2
	-- Imported render triangle on the lowest tread of F_03_00 in normalized mesh space.
	local function tread(s: number): Vector3
		return steps.CFrame:PointToWorldSpace(steps.Size * Vector3.new(s, -0.45606, 0.5))
			- up * 0.31
	end
	local left, right = curb(road, lip, lip.Z - 3), curb(road, lip, lip.Z + 3)
	local a = (left + right) / 2
	local lastLeft, lastRight = tread(0.273), tread(0.414)
	local b = (lastLeft + lastRight) / 2
	local c1 = a + Vector3.new(5, 0, 0)
	local c2 = b - Vector3.new(5, 0, 0)
	local stage = Instance.new("Folder")
	stage.Name = "Дорожка к ступеням"
	local samples = {}
	for i = 1, 6 do
		local t = i / 6
		local s = 1 - t
		local center = a * s ^ 3 + c1 * (3 * s ^ 2 * t) + c2 * (3 * s * t ^ 2) + b * t ^ 3
		-- Smooth the ramp grade at both the pavement and the first step.
		local tangent = (c1 - a) * (3 * s ^ 2) + (c2 - c1) * (6 * s * t) + (b - c2) * (3 * t ^ 2)
		local axis = Vector3.new(-tangent.Z, 0, tangent.X).Unit
		local l = if i == 6 then lastLeft else center - axis * 3
		local r = if i == 6 then lastRight else center + axis * 3
		triangle(stage, left, right, l, apron)
		triangle(stage, right, r, l, apron)
		for _, f in { 0.14, 0.5, 0.86 } do
			local p = left:Lerp(right, f)
			local q = l:Lerp(r, f)
			for _, at in { 0.15, 0.52, 0.86 } do
				table.insert(samples, p:Lerp(q, at))
			end
		end
		left, right = l, r
	end
	local old = Instance.new("Folder")
	old.Name = "TheatreApproachBeforeFix_" .. os.time()
	old.Parent = history
	apron.Parent = old
	stage.Parent = home
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { stage, road, workspace.Terrain }
	rp.RespectCanCollide = true
	for _, p in samples do
		local hit = workspace:Raycast(p + up * 5, -up * 12, rp)
		if
			not hit
			or not hit.Instance:IsDescendantOf(stage)
			or math.abs(hit.Position.Y - p.Y) > 0.13
		then
			stage.Parent = old
			apron.Parent = home
			error("Дорожка не прошла проверку у " .. tostring(p))
		end
	end
	local tint = Color3.fromRGB(78, 85, 83)
	for _, p in bin:GetDescendants() do
		if p:IsA("SurfaceAppearance") or p:IsA("MeshPart") then
			p.Color = tint
		end
	end
	return {
		rays = #samples,
		curb = { a.X, a.Y, a.Z },
		stepFoot = { b.X, b.Y, b.Z },
		bin = bin.Name,
		paving = #stage:GetChildren(),
	}
end
return TheatreWalk
