--!strict
local Rules = require("../../src/shared/audio/SoundscapeRules")
local Profiles = require("../../src/client/audio/SoundscapeProfiles")
local Schema = require("../../src/shared/world/MarkerSchema")
local Library = require("../../src/shared/audio/SoundLibrary")
local function sound(key: string)
	assert(Library[key], "Missing catalogue entry for scene sound " .. key)
end
for id in Schema.Rooms do
	assert(Profiles.Rooms[id] and Profiles.Rooms[id].fixture ~= "", id)
end
assert(Profiles.Rooms.Detention and #Profiles.Rooms.Detention.details == 0, "Detention stays quiet")
for _, profile in Profiles.Rooms do
	sound(profile.bed)
	if profile.window then
		sound(profile.window)
	end
	for _, cue in profile.details do
		sound(cue[1])
	end
end
local count = 0
for kind, zone in Profiles.Zones do
	count += 1
	sound(zone.bed)
	for _, cue in zone.details do
		sound(cue)
	end
	assert(
		Profiles.Priority[kind] > 0 and zone.gain > 0 and #zone.details > 0 and zone.reach > 0,
		kind
	)
end
assert(count == 8, "All eight outdoor ambiences must exist")
assert(Rules.hour(15, 48, 10, 1450) == 3, "Half-day crosses midnight")
assert(Rules.hour(15, 0, 10, 100000) == 15, "Zero duration freezes the hour")
assert(Rules.hour(15, 48, 10, 2890) == 15, "Full period returns to the same hour")
assert(
	Rules.daylight(3) == 0 and Rules.daylight(12) == 1 and Rules.daylight(18) == 0.5,
	"Light blends across twilight"
)
assert(
	Rules.falloff(0, 100) == 1 and Rules.falloff(50, 100) == 0.5 and Rules.falloff(130, 100) == 0,
	"Spatial fade is continuous across the zone edge"
)
assert(
	Rules.dayDetail("Rooster", 6.5) and not Rules.dayDetail("Rooster", 17),
	"Roosters only call near dawn"
)
assert(
	not Rules.dayDetail("DrillBurst", 2) and Rules.dayDetail("TrainDistant", 2),
	"No construction tools at night"
)
print(
	"PASS soundscape: eight city zones, all room profiles, shared day clock, twilight and quiet hours"
)
