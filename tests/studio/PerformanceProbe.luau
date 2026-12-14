--!strict
-- Read-only benchmark helper, outside Rojo. Not gameplay acceptance.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local Probe = {}

-- Counts oriented MeshPart bounds intersecting the client camera frustum.
-- The renderer can occlude or LOD these candidates; this is an upper estimate.
function Probe.frustum(camera: Camera): any
	local viewport, eye, look =
		camera.ViewportSize, camera.CFrame.Position, camera.CFrame.LookVector
	local corners = {
		camera:ViewportPointToRay(0, 0).Direction,
		camera:ViewportPointToRay(viewport.X, 0).Direction,
		camera:ViewportPointToRay(viewport.X, viewport.Y).Direction,
		camera:ViewportPointToRay(0, viewport.Y).Direction,
	}
	local planes = { look }
	for i, ray in corners do
		local normal = ray:Cross(corners[i % 4 + 1]).Unit
		table.insert(planes, if normal:Dot(look) > 0 then normal else -normal)
	end
	local loaded, intersecting, primitiveCandidates = 0, 0, 0
	local started = os.clock()
	for _, part in workspace:GetDescendants() do
		if
			not part:IsA("BasePart")
			or part:IsA("Terrain")
			or part.Transparency >= 1
			or part.LocalTransparencyModifier >= 1
		then
			continue
		end
		local mesh = part:IsA("MeshPart")
		if mesh then
			loaded += 1
		end
		local cf, half = part.CFrame, part.Size * 0.5
		local delta = cf.Position - eye
		local visible = true
		for i, plane in planes do
			local support = half.X * math.abs(cf.RightVector:Dot(plane))
				+ half.Y * math.abs(cf.UpVector:Dot(plane))
				+ half.Z * math.abs(cf.LookVector:Dot(plane))
			local distance = if i == 1 then -camera.NearPlaneZ else 0
			if delta:Dot(plane) + support < distance then
				visible = false
				break
			end
		end
		if visible then
			if mesh then
				intersecting += 1
			else
				primitiveCandidates += 1
			end
		end
	end
	return {
		Candidates = intersecting,
		OtherBasePartCandidates = primitiveCandidates,
		LoadedVisibleMeshParts = loaded,
		CPUSeconds = os.clock() - started,
		Camera = tostring(eye),
		Viewport = tostring(viewport),
	}
end

function Probe.sample(seconds: number?): any
	assert(RunService:IsRunning(), "Run in Play, separately on client and server")
	local network = Stats:FindFirstChild("Network")
	local sendStat = network and network:FindFirstChild("Send kBps", true) :: StatsItem?
	local receiveStat = network and network:FindFirstChild("Receive kBps", true) :: StatsItem?
	local frames: { number } = {}
	local sum, send, receive, physics = 0, 0, 0, 0
	local scenePeak = 0
	local start = os.clock()
	local duration = math.clamp(seconds or 30, 1, 60)
	local signal = if RunService:IsClient() then RunService.RenderStepped else RunService.Heartbeat
	repeat
		local dt = signal:Wait()
		table.insert(frames, dt)
		sum += dt
		send += if sendStat then sendStat:GetValue() else Stats.DataSendKbps
		receive += if receiveStat then receiveStat:GetValue() else Stats.DataReceiveKbps
		physics += Stats.PhysicsStepTimeMs
		if RunService:IsClient() then
			scenePeak = math.max(scenePeak, Stats.SceneTriangleCount)
		end
	until os.clock() - start >= duration
	table.sort(frames, function(a, b)
		return a > b
	end)
	local slowCount, slowSum = math.max(1, math.ceil(#frames * 0.01)), 0
	for i = 1, slowCount do
		slowSum += frames[i]
	end
	local memory: { [string]: number } = {}
	for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
		memory[tag.Name] = Stats:GetMemoryUsageMbForTag(tag)
	end
	local counts = { Instances = 0, BaseParts = 0, MeshParts = 0, Lights = 0, ShadowLights = 0 }
	for _, object in workspace:GetDescendants() do
		counts.Instances += 1
		if object:IsA("BasePart") then
			counts.BaseParts += 1
		end
		if object:IsA("MeshPart") then
			counts.MeshParts += 1
		end
		if object:IsA("Light") then
			counts.Lights += 1
			if object.Shadows then
				counts.ShadowLights += 1
			end
		end
	end
	return {
		Context = if RunService:IsClient() then "Client" else "Server",
		Frustum = if RunService:IsClient() and workspace.CurrentCamera
			then Probe.frustum(workspace.CurrentCamera)
			else nil,
		Seconds = os.clock() - start,
		Samples = #frames,
		FPS = if RunService:IsClient() then #frames / sum else nil,
		OnePercentLow = if RunService:IsClient() then slowCount / slowSum else nil,
		HeartbeatMs = if RunService:IsServer() then sum / #frames * 1000 else nil,
		PhysicsMs = physics / #frames,
		SendKBps = send / #frames,
		ReceiveKBps = receive / #frames,
		ProcessMemoryMB = Stats:GetTotalMemoryUsageMb(),
		LuaVMKB = gcinfo(),
		SceneTrianglePeak = if RunService:IsClient() then scenePeak else nil,
		MemoryMB = memory,
		Counts = counts,
	}
end

-- Snapshot separately from frame timing. The tree includes engine and game scripts.
function Probe.scriptMemory(limit: number?): any
	assert(RunService:IsStudio() and RunService:IsClient(), "Use the local Play client")
	local root = (game:GetService("SceneAnalysisService") :: any):GetScriptMemoryAsync()
	local rows = {}
	local function collect(node: any)
		if node.Children then
			for _, child in node.Children do
				collect(child)
			end
		else
			table.insert(rows, { Name = node.Name, Bytes = node.Size })
		end
	end
	collect(root)
	table.sort(rows, function(a, b)
		return a.Bytes > b.Bytes
	end)
	local top = {}
	for i = 1, math.clamp(math.floor(limit or 25), 0, #rows) do
		table.insert(top, rows[i])
	end
	return { TotalBytes = root.Size, Top = top, VMKilobytes = gcinfo() }
end

return Probe
