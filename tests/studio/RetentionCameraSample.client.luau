--!strict
-- Installed by scripts/qa/retention_performance.py only in a local running PlayerGui.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Stats = game:GetService("Stats")
local player = Players.LocalPlayer
if not Run:IsStudio() or not Run:IsClient() or game.GameId ~= 0 then
	return
end

local folder = game.ReplicatedStorage:WaitForChild(script.Name, 8)
assert(folder, "Missing test folder")
local read = folder:WaitForChild("Read") :: RemoteFunction
local ready = folder:WaitForChild("Ready") :: RemoteEvent
local probe = require(folder:WaitForChild("PerformanceProbe") :: ModuleScript)
local camera = assert(workspace.CurrentCamera, "Camera must be ready")
local oldType, oldPose, oldFocus, oldFOV =
	camera.CameraType, camera.CFrame, camera.Focus, camera.FieldOfView
local pose: CFrame? = nil
local saved: { [Instance]: number } = {}
local soak: { any } = {}
local running = true

local function memory()
	local tags: { [string]: number } = {}
	for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
		tags[tag.Name] = Stats:GetMemoryUsageMbForTag(tag)
	end
	return {
		time = workspace:GetServerTimeNow(),
		ProcessMemoryMB = Stats:GetTotalMemoryUsageMb(),
		MemoryMB = tags,
		screen = tostring(camera.ViewportSize),
		eye = tostring(camera.CFrame.Position),
		quality = UserSettings().GameSettings.SavedQualityLevel.Name,
		touch = game:GetService("UserInputService").TouchEnabled,
		players = #Players:GetPlayers(),
	}
end

local function stage(eye: { number }, target: { number })
	pose = CFrame.lookAt(
		Vector3.new(eye[1], eye[2], eye[3]),
		Vector3.new(target[1], target[2], target[3])
	)
	for _, item in assert(player.Character, "Character must be spawned"):GetDescendants() do
		if saved[item] == nil then
			if item:IsA("BasePart") then
				saved[item] = item.LocalTransparencyModifier
			elseif item:IsA("Decal") then
				saved[item] = item.Transparency
			end
		end
	end
end

Run:BindToRenderStep(script.Name, Enum.RenderPriority.Last.Value, function()
	if pose then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame, camera.Focus, camera.FieldOfView = pose, pose * CFrame.new(0, 0, -90), 70
		for part in saved do
			if part.Parent and part:IsA("BasePart") then
				part.LocalTransparencyModifier = 1
			elseif part.Parent and part:IsA("Decal") then
				part.Transparency = 1
			end
		end
	end
end)

local function settle()
	local checks = {}
	local previous, stable = -100, 0
	for _ = 1, 28 do
		local count = 0
		for _, item in workspace.City:GetDescendants() do
			if
				item:IsA("MeshPart")
				and item.Anchored
				and item.Transparency < 1
				and (item.Position - assert(pose, "Stage the camera first").Position).Magnitude
					<= 250
			then
				count += 1
			end
		end
		table.insert(checks, count)
		stable = if math.abs(count - previous) <= 1 then stable + 1 else 0
		previous = count
		if stable >= 3 then
			break
		end
		task.wait(0.36)
	end
	return { counts = checks, stable = stable >= 3, nearby = previous }
end

local function sample()
	local frameTime, triangles = {}, {}
	local seconds = 0
	local start = workspace:GetServerTimeNow()
	for _ = 1, 90 do
		local dt = Run.RenderStepped:Wait()
		seconds += dt
		table.insert(frameTime, dt)
		table.insert(triangles, Stats.SceneTriangleCount)
	end
	local finish = workspace:GetServerTimeNow()
	table.sort(frameTime)
	table.sort(triangles)
	local visible = 0
	for _, item in assert(player.Character, "Character must be spawned"):GetDescendants() do
		if
			item:IsA("BasePart")
			and item.Transparency < 1
			and item.LocalTransparencyModifier < 0.999
		then
			visible += 1
		end
	end
	local cf = assert(pose, "Stage the camera first")
	local row: any = memory()
	row.start, row.finish, row.frames = start, finish, #frameTime
	row.fps, row.onePercentLow, row.p95ms =
		#frameTime / seconds, 1 / frameTime[90], frameTime[86] * 1000
	row.SceneTrianglePeak, row.medianTriangles = triangles[90], triangles[45]
	row.Frustum = probe.frustum(camera)
	row.visibleAvatarParts = visible
	row.aligned = (camera.CFrame.Position - cf.Position).Magnitude < 0.1
		and camera.CFrame.LookVector:Dot(cf.LookVector) > 0.999
	row.fov = camera.FieldOfView
	return row
end

read.OnClientInvoke = function(op: string, eye: { number }?, target: { number }?)
	if op == "stage" then
		stage(assert(eye, "Missing camera position"), assert(target, "Missing look target"))
	elseif op == "settle" then
		return settle()
	elseif op == "sample" then
		return sample()
	elseif op == "soak" then
		assert(#soak == 0, "Soak already started")
		table.insert(soak, memory())
		task.spawn(function()
			repeat
				task.wait(15)
				if running then
					table.insert(soak, memory())
				end
			until not running or soak[#soak].time - soak[1].time >= 900
		end)
	elseif op == "soakRows" then
		return soak
	elseif op == "stop" then
		running, pose = false, nil
		Run:UnbindFromRenderStep(script.Name)
		for item, value in saved do
			if item.Parent and item:IsA("BasePart") then
				item.LocalTransparencyModifier = value
			elseif item.Parent and item:IsA("Decal") then
				item.Transparency = value
			end
		end
		camera.CameraType, camera.CFrame, camera.Focus, camera.FieldOfView =
			oldType, oldPose, oldFocus, oldFOV
	else
		error("Unknown benchmark command")
	end
	return true
end

ready:FireServer()
