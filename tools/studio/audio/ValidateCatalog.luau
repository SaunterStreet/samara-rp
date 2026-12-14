--!strict
-- Run from the client Command Bar in local Play, outside the 15-minute instance count.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsRunning() and run:IsClient(), "Use a local Studio Play client")
local content = game:GetService("ContentProvider")
local library: any = require(game:GetService("ReplicatedStorage").Shared.audio.SoundLibrary)
local keys = {}
for key in library do
	table.insert(keys, key)
end
table.sort(keys)
local rows = {}
local failures = {}
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "SamaraCatalogCheck", game:GetService("SoundService")
local ok, reason = pcall(function()
	for offset = 1, #keys, 6 do
		local batch: { Sound } = {}
		local statuses: { [string]: Enum.AssetFetchStatus } = {}
		for i = offset, math.min(offset + 5, #keys) do
			local key = keys[i]
			local s = Instance.new("Sound")
			s.Name, s.Volume, s.SoundId = key, 0, "rbxassetid://" .. library[key].Id
			s.Parent = folder
			table.insert(batch, s)
		end
		content:PreloadAsync(batch, function(id, status)
			statuses[id] = status
		end)
		for _, s in batch do
			local def = library[s.Name]
			local start = def.Start or 0
			local finish = def.LoopEnd or (if def.Window then start + def.Window else s.TimeLength)
			local fetched = statuses[s.SoundId] == Enum.AssetFetchStatus.Success
			local valid = fetched
				and s.IsLoaded
				and start < finish
				and finish <= s.TimeLength + 0.04
			if valid then
				s.PlaybackRegionsEnabled = true
				s.PlaybackRegion = NumberRange.new(start, math.min(finish, s.TimeLength))
				s.TimePosition = start
				s:Play()
			end
			rows[s.Name] = {
				id = def.Id,
				length = s.TimeLength,
				start = start,
				allowed = valid,
				verified = false,
			}
		end
		local deadline = os.clock() + 0.9
		repeat
			run.Heartbeat:Wait()
			local pending = false
			for _, s in batch do
				local row = rows[s.Name]
				row.verified = row.verified or (row.allowed and s.TimePosition > row.start + 0.004)
				pending = pending or (row.allowed and not row.verified)
			end
		until not pending or os.clock() >= deadline
		for _, s in batch do
			local row = rows[s.Name]
			row.position = s.TimePosition
			if not row.verified then
				table.insert(failures, s.Name)
			end
			s:Destroy()
		end
	end
end)
folder:Destroy()
assert(ok, tostring(reason))
print(
	string.format("Samara external audio: %d/%d playback ranges passed", #keys - #failures, #keys)
)
return game:GetService("HttpService"):JSONEncode({ checked = rows, failed = failures })
