--!strict
-- Run in the client of a local Studio Play. Call AudioPassSample:Invoke() to read the observations.
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local existing = gui:FindFirstChild("AudioPassSample")
if existing then
	return "already watching"
end
local storage = game:GetService("SoundService")
local stats = game:GetService("Stats")
local start = os.clock()
local sample = Instance.new("BindableFunction")
sample.Name, sample.Parent = "AudioPassSample", gui
local sounds: { [Sound]: boolean } = {}
local function add(obj: Instance)
	if obj:IsA("Sound") then
		sounds[obj] = true
	end
end
for _, obj in game:GetDescendants() do
	add(obj)
end
local added = game.DescendantAdded:Connect(add)
local removed = game.DescendantRemoving:Connect(function(obj)
	if obj:IsA("Sound") then
		sounds[obj] = nil
	end
end)
local keys: { [string]: any } = {}
local timeline = {}
local peakAll, peakProject = 0, 0
local first = -60
local function tick()
	local total, managed, active, outside = 0, 0, 0, 0
	local master = storage:FindFirstChild("Master")
	for source in sounds do
		total += 1
		local ours = source:GetAttribute("SamaraAudioVoice") == true
		if ours then
			managed += 1
			if source.IsPlaying then
				active += 1
				local rec = keys[source.Name]
					or { frames = 0, loud = 0, peak = 0, first = os.clock() - start, position = 0 }
				rec.frames += 1
				rec.peak = math.max(rec.peak, source.PlaybackLoudness)
				if
					source.PlaybackLoudness > 0
					and source.Volume > 0
					and source.SoundGroup.Volume > 0
					and master:IsA("SoundGroup")
					and master.Volume > 0
				then
					rec.loud += 1
				end
				rec.position = math.max(rec.position, source.TimePosition)
				keys[source.Name] = rec
			end
		elseif source.IsPlaying then
			outside += 1
		end
	end
	peakProject, peakAll = math.max(peakProject, active), math.max(peakAll, active + outside)
	if os.clock() - start - first >= 15 then
		first = os.clock() - start
		table.insert(timeline, {
			t = first,
			total = total,
			managed = managed,
			active = active,
			otherPlaying = outside,
			memory = stats:GetTotalMemoryUsageMb(),
			audioMemory = stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Sounds),
			pose = tostring(workspace.CurrentCamera.CFrame.Position),
			touch = game:GetService("UserInputService").TouchEnabled,
		})
	end
end
sample.OnInvoke = function()
	return game:GetService("HttpService"):JSONEncode({
		seconds = os.clock() - start,
		projectPeak = peakProject,
		allPeak = peakAll,
		timeline = timeline,
		keys = keys,
	})
end
task.spawn(function()
	while sample.Parent do
		tick()
		task.wait(0.095)
	end
	added:Disconnect()
	removed:Disconnect()
end)
return "monitoring"
