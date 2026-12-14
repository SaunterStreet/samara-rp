--!strict
local controls = require("../../src/server/game/TransportWorkControls")
local text = {
	source = function(key: string): string
		return if key == "Text.4d7fe9b6df25" then "%d/%s" else key
	end,
}
local stops =
	{ { Dwell = 5 }, { Dwell = 6 }, { Dwell = 7 }, { Dwell = 8 }, { Dwell = 9 }, { Dwell = 10 } }
local route = table.clone(stops)
table.insert(route, stops[1])
for _, stage in { "Drive", "StopReady", "Board" } do
	local _, choices, expected, required =
		controls({ stage = stage, stop = 7, stops = route, plan = { Stops = stops } }, text)
	if stage == "Board" then
		assert(required == 5 and choices[1] == expected)
	end
end
-- Sanitation and return UI have no parcels and may not have transit stops.
for _, stage in { "Take", "Attach", "Lift", "Drop", "Return", "Unload", "Payment" } do
	local label = controls({ stage = stage }, text)
	assert(type(label) == "string")
end
local parcels = { { Parcel = "A" }, { Parcel = "B" }, { Parcel = "C" } }
local _, choices, expected, required =
	controls({ stage = "Carry", stop = 2, plan = { Stops = parcels } }, text)
assert(choices[1] == "B" and expected == "B" and required == 2)
local title, _, parcel = controls({ stage = "Load", loaded = 2, plan = { Stops = parcels } }, text)
assert(title == "3/C" and parcel == "C")
print("PASS transport stage controls: final minibus return, boarding, cargo and sanitation")
