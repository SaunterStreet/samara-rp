--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Library: any = require(Replicated.Shared.audio.SoundLibrary)
local Budget = require(Replicated.Shared.audio.VoiceBudget)
type Emitter = Instance | Vector3
type Voice = {
	sound: Sound,
	filter: EqualizerSoundEffect?,
	anchor: BasePart?,
	owner: any,
	key: string?,
	emitter: Emitter?,
	priority: number,
	started: number,
	gain: number,
	pitch: number,
	stopping: boolean,
	awaitingLoad: boolean,
}
local Avatar = require(script.Parent.AvatarAudio)
local stopAvatars: (() -> ())? = nil
local Audio = {}
local levels: { [string]: number } =
	{ Master = 100, Ambient = 100, Vehicles = 100, World = 100, UI = 100, Notifications = 100 }
local priorities = { Ambient = 1, Vehicles = 3, World = 2, UI = 4, Notifications = 6 }
local groups: { [string]: SoundGroup } = {}
local voices: { Voice } = {}
local plays: { [string]: number } = {}
local muted, inside = true, false
local duckUntil, peak = 0, 0
local update: RBXScriptConnection?
local anchors: Folder?
local eq: EqualizerSoundEffect?
local reverb: ReverbSoundEffect?

local function position(emitter: Emitter?): Vector3?
	if typeof(emitter) == "Vector3" then
		return emitter
	end
	if not emitter or not emitter:IsDescendantOf(workspace) then
		return nil
	end
	if emitter:IsA("BasePart") then
		local vehicle = emitter.Parent
		if emitter.Name == "Chassis" and vehicle and vehicle:GetAttribute("VehicleKind") then
			local character = Players.LocalPlayer.Character
			local human = character and character:FindFirstChildOfClass("Humanoid")
			local seat = human and human.SeatPart
			local camera = workspace.CurrentCamera
			if camera and seat and seat:IsDescendantOf(vehicle) then
				-- A chase camera can be outside the entire door-sound radius.
				-- Preserve the source direction and distance from the seated listener.
				local head = character and character:FindFirstChild("Head")
				local ears = if head and head:IsA("BasePart") then head.Position else seat.Position
				return camera.CFrame.Position + (emitter.Position - ears)
			end
		end
		return emitter.Position
	elseif emitter:IsA("Attachment") then
		return emitter.WorldPosition
	elseif emitter:IsA("Model") then
		return emitter:GetPivot().Position
	end
	return nil
end

local function nearby(at: Vector3?, radius: number): boolean
	local camera = workspace.CurrentCamera
	return at ~= nil and camera ~= nil and (camera.CFrame.Position - at).Magnitude <= radius
end

local function release(v: Voice)
	v.sound:Stop()
	v.sound.Volume = 0
	v.sound.Parent = SoundService
	v.key, v.owner, v.emitter, v.stopping = nil, nil, nil, false
	v.awaitingLoad = false
end

local function playLoaded(v: Voice, key: string)
	local def = Library[key]
	local start = def.Start or 0
	-- A recycled slot can retain the old region's cursor until the new ID loads.
	v.sound.TimePosition = start
	v.sound:Play()
	v.sound.TimePosition = start
	v.awaitingLoad = false
	plays[key] = (plays[key] or 0) + 1
	if def.Group == "Notifications" then
		duckUntil = math.max(duckUntil, os.clock() + 1)
	end
end

local function step(dt: number)
	local now = os.clock()
	local smoothing = 1 - math.exp(-dt * 9)
	for name, group in groups do
		local volume = levels[name] / 100
		if name == "Master" and muted then
			volume = 0
		elseif name == "Ambient" then
			volume *= (if inside then 0.38 else 1) * (if now < duckUntil then 0.52 else 1)
		elseif name == "Vehicles" and (inside or now < duckUntil) then
			volume *= if inside then 0.55 else 0.8
		end
		group.Volume += (volume - group.Volume) * smoothing
	end
	if eq then
		eq.HighGain += ((if inside then -11 else 0) - eq.HighGain) * smoothing
	end
	if reverb then
		reverb.WetLevel += ((if inside then -18 else -80) - reverb.WetLevel) * smoothing
	end
	local active = 0
	for _, v in voices do
		if not v.key then
			continue
		end
		local def = Library[v.key]
		local sound = v.sound
		local at = position(v.emitter)
		if v.emitter and not nearby(at, def.Radius) then
			release(v)
			continue
		end
		if at and v.anchor then
			v.anchor.Position = at
		end
		if v.awaitingLoad then
			if v.stopping or now - v.started > 8 then
				release(v)
				continue
			elseif not sound.IsLoaded then
				continue
			end
			playLoaded(v, v.key)
		end
		if not sound.IsPlaying or (v.stopping and sound.Volume < 0.003) then
			release(v)
			continue
		end
		if
			not v.owner
			and def.Window
			and sound.TimePosition >= (def.Start or 0) + def.Window - 0.10
		then
			v.stopping = true
		end
		sound.Volume += ((if v.stopping then 0 else v.gain) - sound.Volume) * (if v.stopping
			then 1 - math.exp(-dt * 26)
			else smoothing)
		sound.PlaybackSpeed += (v.pitch - sound.PlaybackSpeed) * smoothing
		active += 1
	end
	peak = math.max(peak, active)
end

function Audio.start(): () -> ()
	if not update then
		local master = Instance.new("SoundGroup")
		master.Name, master.Volume, master.Parent =
			"Master", if muted then 0 else levels.Master / 100, SoundService
		groups.Master = master
		for name in priorities do
			local child = Instance.new("SoundGroup")
			child.Name, child.Parent = name, master
			groups[name] = child
		end
		stopAvatars = Avatar.start(groups.World)
		local filter = Instance.new("EqualizerSoundEffect")
		filter.Name, filter.Parent = "StreetInRoom", groups.Ambient
		eq = filter
		local room = Instance.new("ReverbSoundEffect")
		room.Name, room.DecayTime, room.WetLevel, room.DryLevel, room.Parent =
			"RoomReflections", 0.48, -80, 0, groups.World
		reverb = room
		local folder = Instance.new("Folder")
		folder.Name, folder.Parent = "SamaraAudioEmitters", workspace
		anchors = folder
		for index = 1, Budget.Limit do
			local sound = Instance.new("Sound")
			sound.Name, sound.Volume, sound.Parent = "SamaraVoice", 0, SoundService
			sound:SetAttribute("SamaraAudioVoice", true)
			voices[index] = {
				sound = sound,
				filter = nil,
				owner = nil,
				key = nil,
				emitter = nil,
				anchor = nil,
				priority = 0,
				gain = 0,
				pitch = 1,
				started = 0,
				stopping = false,
				awaitingLoad = false,
			}
		end
		local elapsed = 0
		update = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed >= 0.05 then
				step(elapsed)
				elapsed = 0
			end
		end)
	end
	return Audio.destroy
end

local function rank(v: Voice): (number?, number)
	return if v.key then (if v.stopping then 0 else v.priority) else nil, v.started
end
local function emit(owner: any, key: string, emitter: Emitter?, gain: number?, pitch: number?)
	local def = Library[key]
	if not def then
		return
	end
	local at = position(emitter)
	if
		(emitter and not nearby(at, def.Radius))
		or muted
		or levels.Master == 0
		or levels[def.Group] == 0
	then
		if owner then
			Audio.stop(owner)
		end
		return
	end
	if not update then
		Audio.start()
	end
	local volume = def.Volume * math.clamp(gain or 1, 0, 2)
	local speed = math.clamp((pitch or 1) * (def.Pitch or 1), 0.35, 2.5)
	if owner then
		for _, v in voices do
			if v.owner == owner and v.key == key then
				v.emitter, v.gain, v.pitch, v.stopping = emitter, volume, speed, false
				return
			elseif v.owner == owner then
				v.owner, v.stopping = nil, true
			end
		end
	end
	local priority = def.Priority or priorities[def.Group]
	local index = Budget.acquire(voices, priority, rank)
	if not index then
		return
	end

	local v = voices[index]
	if v.key then
		release(v)
	end
	v.owner, v.key, v.emitter, v.priority, v.started = owner, key, emitter, priority, os.clock()
	v.gain, v.pitch, v.stopping = volume, speed, false
	local parent: Instance = SoundService
	if at then
		local anchor = v.anchor
		if not anchor then
			anchor = Instance.new("Part")
			anchor.Name, anchor.Size, anchor.Anchored, anchor.Transparency =
				"Emitter", Vector3.one * 0.05, true, 1
			anchor.CanCollide, anchor.CanQuery, anchor.CanTouch, anchor.CastShadow =
				false, false, false, false
			v.anchor = anchor
		end
		anchor.Position, anchor.Parent = at, anchors
		parent = anchor
	end
	local sound = v.sound
	sound.Name, sound.SoundGroup, sound.Looped = key, groups[def.Group], owner ~= nil
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance, sound.RollOffMaxDistance = def.Min or 5, math.max(6, def.Radius)
	sound.SoundId, sound.PlaybackSpeed, sound.Volume =
		"rbxassetid://" .. def.Id, speed, if owner then 0 else volume
	sound.Parent = parent
	local start = def.Start or 0
	local finish = if owner then def.LoopEnd else if def.Window then start + def.Window else nil
	sound.PlaybackRegionsEnabled = finish ~= nil
	if finish then
		sound.PlaybackRegion = NumberRange.new(start, finish)
		sound.LoopRegion = sound.PlaybackRegion
	end
	if def.Muffled and not v.filter then
		local filter = Instance.new("EqualizerSoundEffect")
		filter.MidGain, filter.HighGain, filter.Parent = -17, -24, sound
		v.filter = filter
	end
	if v.filter then
		v.filter.Enabled = def.Muffled == true
	end
	v.awaitingLoad = not sound.IsLoaded
	if not v.awaitingLoad then
		playLoaded(v, key)
	end
end

function Audio.play(key: string, emitter: Emitter?, gain: number?, pitch: number?)
	emit(nil, key, emitter, gain, pitch)
end
function Audio.loop(owner: any, key: string, emitter: Emitter?, gain: number, pitch: number?)
	if owner == nil then
		return
	end
	if gain <= 0 then
		Audio.stop(owner)
	else
		emit(owner, key, emitter, gain, pitch)
	end
end
function Audio.stop(owner: any)
	for _, v in voices do
		if owner ~= nil and v.owner == owner then
			v.stopping = true
		end
	end
end
function Audio.setInterior(value: boolean)
	inside = value
end
function Audio.setMix(settings: any)
	if type(settings) ~= "table" then
		return
	end
	for name in levels do
		local value = settings[name]
		if type(value) == "number" and value == value then
			levels[name] = math.clamp(value, 0, 100)
		end
	end
	muted = settings.Muted == true
end
function Audio.snapshot()
	local active = 0
	for _, v in voices do
		if v.key then
			active += 1
		end
	end
	return {
		slots = #voices,
		active = active,
		peak = peak,
		played = table.clone(plays),
		inside = inside,
		muted = muted,
	}
end
function Audio.destroy()
	if stopAvatars then
		stopAvatars()
		stopAvatars = nil
	end
	if update then
		update:Disconnect()
		update = nil
	end
	for _, v in voices do
		v.sound:Destroy()
	end
	table.clear(voices)
	if groups.Master then
		groups.Master:Destroy()
	end
	table.clear(groups)
	if anchors then
		anchors:Destroy()
		anchors = nil
	end
	eq, reverb = nil, nil
end
return Audio
