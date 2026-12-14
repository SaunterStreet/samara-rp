--!strict
local Audio = require(script.Parent.AudioController)
local Profiles = require(script.Parent.SoundscapeProfiles)
local Room = {}

-- Templates are streamed atomically. Cache only the occupied room and release every reference on exit.
function Room.new(random: Random, announce: (BasePart, string) -> ())
	local room: Model? = nil
	local id: string? = nil
	local fixtures: { [string]: BasePart } = {}
	local bed, window = {}, {}
	local nextDetail, nextBoard = 0, 0
	local function reset()
		Audio.stop(bed)
		Audio.stop(window)
		table.clear(fixtures)
		room, id = nil, nil
	end
	local function update(name: string, now: number, day: number)
		local interiors = workspace:FindFirstChild("Interiors")
		local current = if interiors then interiors:FindFirstChild(name) else nil
		if not current and name == "Detention" then
			current = workspace:FindFirstChild("Detention")
		end
		if not current or not current:IsA("Model") then
			if room then
				reset()
			end
			return
		end
		if current ~= room or id ~= name then
			reset()
			id, room = name, current
			for _, p in current:GetChildren() do
				if p:IsA("BasePart") then
					local key = p.Name:gsub("_%d+$", "")
					-- A template can contain three lathes or several windows. Use a stable instance for each source.
					local prior = fixtures[key]
					if not prior or p.Name < prior.Name then
						fixtures[key] = p
					end
				end
			end
			nextDetail = now + random:NextNumber(3, 8)
			nextBoard = now + random:NextNumber(3, 6)
		end
		local profile = (Profiles.Rooms :: any)[name]
		if not profile then
			return
		end
		local emitter = fixtures[profile.fixture] or fixtures.SpawnIn
		if emitter then
			Audio.loop(bed, profile.bed, emitter, profile.gain, profile.pitch)
		end
		if profile.window and fixtures.Fixture_Casement then
			local key = if day < 0.5 and profile.window == "YardBirds"
				then "NightCrickets"
				else profile.window
			Audio.loop(window, key, fixtures.Fixture_Casement, 0.21, 0.97)
		end
		if now >= nextDetail and #profile.details > 0 then
			nextDetail = now + random:NextNumber(11, 23)
			local detail = profile.details[random:NextInteger(1, #profile.details)]
			local at = fixtures[detail[2]] or emitter
			if at then
				Audio.play(
					detail[1],
					at,
					random:NextNumber(0.48, 0.78),
					random:NextNumber(0.95, 1.05)
				)
			end
		end
		if name == "Station" and now >= nextBoard then
			nextBoard = now + 67
			local board = fixtures.SignFace_Departures
			local text = board and board:FindFirstChildWhichIsA("TextLabel", true)
			if board and text then
				announce(board, text.Text)
			end
		end
	end
	return { update = update, reset = reset }
end
return table.freeze(Room)
