--!strict
-- Require and invoke from a temporary LocalScript in PlayerScripts of an unmuted local Play.
-- The Studio Command Bar can have a separate module cache. This test needs the running game mixer.
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

return function()
	assert(
		Run:IsStudio() and Run:IsClient() and Run:IsRunning(),
		"Use the local Studio Play client"
	)
	local client = Players.LocalPlayer.PlayerScripts:FindFirstChild("Client")
	assert(client, "The game client must already be running")
	local audio = require((client :: any).audio.AudioController)
	local library = require(Replicated.Shared.audio.SoundLibrary)
	local state = audio.snapshot()
	assert(state.slots > 0 and not state.muted, "Require the running, unmuted game mixer")
	local pool: { Sound } = {}
	for _, container in { SoundService, workspace:FindFirstChild("SamaraAudioEmitters") } do
		if container then
			for _, item in container:GetDescendants() do
				if item:IsA("Sound") and item:GetAttribute("SamaraAudioVoice") == true then
					table.insert(pool, item)
				end
			end
		end
	end
	assert(#pool == state.slots, "The running mixer must own the observed pool")
	local close = library.UIClose
	local message: { Id: number, Start: number?, Window: number } = library.PhoneMessage
	local first = message.Start or 0
	local finish = first + message.Window
	assert(close.Start > finish, "The previous cursor must exceed the entire short clip")
	local messageId = "rbxassetid://" .. message.Id

	for attempt = 1, 5 do
		local busy = {}
		for _, slot in pool do
			if slot.Name == "UIClose" and slot.Volume > 0 then
				busy[slot] = true
			end
		end
		audio.play("UIClose")
		local previous: Sound? = nil
		local deadline = os.clock() + 9
		repeat
			for _, slot in pool do
				if
					not busy[slot]
					and slot.Name == "UIClose"
					and slot.IsLoaded
					and slot.IsPlaying
					and slot.TimePosition >= close.Start
				then
					previous = slot
					break
				end
			end
			if not previous then
				Run.Heartbeat:Wait()
			end
		until previous or os.clock() >= deadline
		assert(previous, "UIClose did not play at its offset on a live slot")
		local sourcePosition = previous.TimePosition
		deadline = os.clock() + 2
		while
			previous.Name == "UIClose"
			and (previous.IsPlaying or previous.Volume > 0)
			and os.clock() < deadline
		do
			Run.Heartbeat:Wait()
		end
		assert(os.clock() < deadline, "UIClose did not finish and release its slot")
		if previous.Name ~= "UIClose" then
			continue
		end
		audio.play("PhoneMessage")
		-- Other real voices may have finished in the meantime. Retry only if the allocator
		-- selected another instance. A silent or mispositioned reuse must always fail.
		if previous.Name ~= "PhoneMessage" or previous.SoundId ~= messageId then
			task.wait(message.Window + 0.2)
			continue
		end
		local firstPosition, lastPosition = math.huge, 0
		local peak, samples = 0, 0
		deadline = os.clock() + 9
		repeat
			if previous.IsLoaded and previous.IsPlaying and previous.TimeLength > 0 then
				local cursor = previous.TimePosition
				assert(
					cursor >= first - 0.005
						and cursor <= math.min(finish, previous.TimeLength) + 0.025,
					string.format(
						"PhoneMessage retained an invalid cursor %.3f (length %.3f)",
						cursor,
						previous.TimeLength
					)
				)
				if samples == 0 then
					firstPosition = cursor
				end
				samples += 1
				lastPosition = math.max(lastPosition, cursor)
				if previous.Volume > 0 then
					peak = math.max(peak, previous.PlaybackLoudness)
				end
			end
			Run.Heartbeat:Wait()
		until os.clock() >= deadline
			or previous.Name ~= "PhoneMessage"
			or (samples > 0 and not previous.IsPlaying)
		assert(
			samples >= 2 and firstPosition < first + 0.15 and lastPosition > firstPosition + 0.02,
			"PhoneMessage did not advance from the beginning on the reused slot"
		)
		assert(peak > 0, "PhoneMessage advanced but produced no positive PlaybackLoudness")
		return {
			attempt = attempt,
			sourcePosition = sourcePosition,
			firstPosition = firstPosition,
			lastPosition = lastPosition,
			peak = peak,
			samples = samples,
			sameSlot = true,
		}
	end
	error("The live allocator never reused the same instance; repeat while the player is idle")
end
