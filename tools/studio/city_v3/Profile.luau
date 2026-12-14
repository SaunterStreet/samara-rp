--!strict
-- QA-only ModuleScript. Run on the Play CLIENT: require(module).run()
-- Camera and streaming only; no player teleport, server action or persistent write.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Content = game:GetService("ContentProvider")
local Http = game:GetService("HttpService")
local Profile = {}
-- Use the same six district views and the busiest tram junction in each local run.
local views = {
	{ "Intersection", Vector3.new(1000, 6.3, -641), Vector3.new(1040, 6, -697) },
	{ "Workshop", Vector3.new(-635, 5.5, 158), Vector3.new(-635, 6, 179) },
	{ "Station", Vector3.new(-798, 6, -78), Vector3.new(-750, 11, -167) },
	{ "Historic", Vector3.new(427, 5.5, -260), Vector3.new(357, 9, -324) },
	{ "Business", Vector3.new(1074, 5.5, -371), Vector3.new(1186, 8, -421) },
	{ "Residential", Vector3.new(909, 5.5, 1047), Vector3.new(873, 8, 1102) },
	{ "Embankment", Vector3.new(188, 5.5, -1213), Vector3.new(34, 6, -1255) },
}

local function routeGroup(p: MeshPart, city: Instance): string
	local node: Instance? = p
	while node and node ~= city do
		local palette = node:GetAttribute("PaletteSource") or node:GetAttribute("SourceAsset")
		if type(palette) == "string" then
			return palette
		end
		if node.Parent == city then
			return node.Name
		end
		node = node.Parent
	end
	return city.Name
end

-- An oriented box remains a conservative bound for the render mesh. No artificial
-- far cutoff: the streaming target radius does not define the renderer's far plane.
local function sampleGeometry(
	camera: Camera,
	city: Instance,
	detailed: boolean?
): (number, number, any)
	local center = camera.CFrame.Position
	local viewport = camera.ViewportSize
	-- Corner rays also work for diagonal / max-axis FOV settings.
	local function ray(x: number, y: number): Vector3
		return camera:ViewportPointToRay(x, y).Direction
	end
	local corners =
		{ ray(0, 0), ray(viewport.X, 0), ray(viewport.X, viewport.Y), ray(0, viewport.Y) }
	local normals = {}
	for i, a in corners do
		local n = a:Cross(corners[i % 4 + 1]).Unit
		normals[i] = if n:Dot(camera.CFrame.LookVector) < 0 then -n else n
	end
	local forward = camera.CFrame.LookVector
	local near = math.abs(camera.NearPlaneZ)
	local nearby, candidates, boxes = 0, 0, 0
	local depthBins = { 0, 0, 0, 0, 0 }
	local groups: { [string]: number } = {}
	for _, p in city:GetDescendants() do
		if
			not p:IsA("MeshPart")
			or not p.Anchored
			or p.Transparency >= 1
			or p.LocalTransparencyModifier >= 1
		then
			continue
		end
		local delta, radius = p.Position - center, p.Size.Magnitude * 0.5
		if delta.Magnitude - radius <= 165 then
			nearby += 1
		end
		local inView = delta:Dot(camera.CFrame.LookVector) >= -radius
		for _, normal in normals do
			if delta:Dot(normal) < -radius then
				inView = false
				break
			end
		end
		if not inView then
			continue
		end
		candidates += 1
		if not detailed then
			continue
		end
		local frame, half = p.CFrame, p.Size * 0.5
		local function reach(n: Vector3): number
			return half.X * math.abs(n:Dot(frame.RightVector))
				+ half.Y * math.abs(n:Dot(frame.UpVector))
				+ half.Z * math.abs(n:Dot(frame.LookVector))
		end
		local depth = delta:Dot(forward)
		if depth + reach(forward) < near then
			continue
		end
		for _, normal in normals do
			if delta:Dot(normal) < -reach(normal) then
				inView = false
				break
			end
		end
		if inView then
			boxes += 1
			local bin = if depth < 200
				then 1
				elseif depth < 500 then 2
				elseif depth < 1000 then 3
				elseif depth < 2000 then 4
				else 5
			depthBins[bin] += 1
			local name = routeGroup(p, city)
			groups[name] = (groups[name] or 0) + 1
		end
	end
	if not detailed then
		return nearby, candidates, nil
	end
	local ranked = {}
	for name, count in groups do
		table.insert(ranked, { name = name, count = count })
	end
	table.sort(ranked, function(a, b)
		if a.count == b.count then
			return a.name < b.name
		end
		return a.count > b.count
	end)
	while #ranked > 10 do
		table.remove(ranked)
	end
	return nearby,
		candidates,
		{
			count = boxes,
			-- View-axis depth of the mesh center. All five bins are retained in count.
			depth0_200_500_1000_2000 = depthBins,
			topSources = ranked,
		}
end

local function percentile(samples: { number }, p: number): number?
	if #samples == 0 then
		return nil
	end
	table.sort(samples)
	return math.round(samples[math.clamp(math.ceil(#samples * p), 1, #samples)] * 100) / 100
end

local function measure(
	camera: Camera,
	city: Instance,
	name: string,
	position: Vector3,
	target: Vector3
): any
	camera.CFrame, camera.Focus = CFrame.lookAt(position, target), CFrame.new(target)
	local streamOK = true
	if workspace.StreamingEnabled then
		streamOK = pcall(function()
			Players.LocalPlayer:RequestStreamAroundAsync(position, 5)
		end)
	end
	local loaded, before, stable = 0, -1, 0
	local began = os.clock()
	repeat
		task.wait(0.5)
		loaded = sampleGeometry(camera, city)
		if loaded > 0 and math.abs(loaded - before) <= 1 and Content.RequestQueueSize == 0 then
			stable += 1
		else
			stable = 0
		end
		before = loaded
	until stable >= 3 or os.clock() - began > 12
	local samples: { [string]: { number } } =
		{ frameMs = {}, cpuMs = {}, gpuMs = {}, triangles = {}, draws = {} }
	local getters: { [string]: () -> number } = {
		frameMs = function()
			return Stats.FrameTime * 1000
		end,
		cpuMs = function()
			return Stats.RenderCPUFrameTime * 1000
		end,
		gpuMs = function()
			return Stats.RenderGPUFrameTime * 1000
		end,
		triangles = function()
			return Stats.SceneTriangleCount
		end,
		draws = function()
			return Stats.SceneDrawcallCount
		end,
	}
	local disabled: { [string]: boolean } = {}
	local frames, dtTotal = 0, 0
	began = os.clock()
	repeat
		local dt = Run.RenderStepped:Wait()
		dtTotal += dt
		frames += 1
		for key, read in getters do
			if disabled[key] then
				continue
			end
			local ok, v = pcall(read)
			if not ok then
				disabled[key] = true
			elseif type(v) == "number" and v > 0 then
				table.insert(samples[key], v)
			end
		end
	until (frames >= 60 and os.clock() - began >= 2) or os.clock() - began >= 6
	local nearby, candidates, oriented = sampleGeometry(camera, city, true)
	local positionError = (camera.CFrame.Position - position).Magnitude
	local viewAlignment = (target - position).Unit:Dot(camera.CFrame.LookVector)
	local report: any = {
		name = name,
		positionError = positionError,
		viewAlignment = viewAlignment,
		position = { position.X, position.Y, position.Z },
		frames = frames,
		streamRequestOK = streamOK,
		settled = stable >= 3,
		streamedNearbyMeshParts = nearby,
		frustumMeshCandidates = candidates,
		frustumMeshOrientedBounds = oriented,
		fps = math.round(100 * frames / dtTotal) / 100,
		memoryMB = math.round(Stats:GetTotalMemoryUsageMb()),
		sceneTrianglePeak = percentile(samples.triangles, 1),
		sceneTrianglesP95 = percentile(samples.triangles, 0.95),
		drawcallsP95 = percentile(samples.draws, 0.95),
		frameMsP95 = percentile(samples.frameMs, 0.95),
		cpuMsP95 = percentile(samples.cpuMs, 0.95),
		gpuMsP95 = percentile(samples.gpuMs, 0.95),
	}
	-- The detailed composition and frame Stats count different rendering passes.
	local compositionOK, parts = pcall(function()
		return (game:GetService("SceneAnalysisService") :: any):GetTriangleCompositionAsync()
	end)
	if compositionOK and parts and parts.Children then
		local categories = {}
		local total = 0
		for _, child in parts.Children do
			local triangles = child.Sizes and child.Sizes.Triangles
			if type(triangles) == "number" then
				categories[child.Name] = triangles
				if not string.find(string.lower(child.Name), "shadow") then
					total += triangles
				end
			end
		end
		report.composition = categories
		report.compositionExcludingShadows = total
	end
	report.usable = streamOK
		and report.settled
		and nearby > 0
		and report.sceneTrianglePeak ~= nil
		and positionError < 0.15
		and viewAlignment > 0.999
	print("[CityV3 Profile] " .. Http:JSONEncode(report))
	return report
end

local function runViews(cameras: { any }, only: string?): any
	assert(
		Run:IsStudio() and Run:IsClient() and Players.LocalPlayer,
		"Run Profile on the Studio Play client"
	)
	local camera = assert(workspace.CurrentCamera, "Client scene has no camera")
	local city = assert(workspace:FindFirstChild("City"), "Workspace.City has not streamed in")
	local previous = { camera.CameraType, camera.CameraSubject, camera.CFrame, camera.Focus }
	local report: any = {
		streaming = workspace.StreamingEnabled,
		viewport = { camera.ViewportSize.X, camera.ViewportSize.Y },
		quality = UserSettings():GetService("UserGameSettings").SavedQualityLevel.Name,
		views = {},
	}
	camera.CameraType = Enum.CameraType.Scriptable
	local ok, err = pcall(function()
		for _, view in cameras do
			if not only or view[1] == only then
				table.insert(report.views, measure(camera, city, view[1], view[2], view[3]))
			end
		end
	end)
	camera.CameraType, camera.CameraSubject, camera.CFrame, camera.Focus =
		table.unpack(previous, 1, 4)
	assert(ok, err)
	assert(#report.views > 0, "Unknown profile location")
	return report
end
function Profile.run(only: string?): any
	return runViews(views, only)
end

-- Reproduce a camera pose recorded during driving with the same sampling and cleanup.
function Profile.at(name: string, position: Vector3, target: Vector3): any
	return runViews({ { name, position, target } }, nil)
end

return Profile
