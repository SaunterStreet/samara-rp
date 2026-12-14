--!strict
local Brake = require("../../src/client/audio/BrakeSqueal")
local function ride(
	speeds: { number },
	held: { boolean }?,
	moped: boolean?,
	contact: number?
): number
	local state, count = {}, 0
	for i = 2, #speeds do
		if
			Brake.sample(
				state,
				i * 0.15,
				0.15,
				speeds[i - 1],
				speeds[i],
				not held or held[i] == true,
				i == contact,
				moped == true
			)
		then
			count += 1
		end
	end
	return count
end
assert(ride({ 21, 19, 16, 12, 10, 8, 6, 3, 0 }, nil, true) == 0, "ordinary moped stop")
assert(ride({ 38, 36, 34, 32, 30, 28, 26, 24, 22, 20, 18 }) == 0, "gradual brake from road speed")
assert(ride({ 34, 29, 23, 17, 10, 6, 0 }) == 1, "one sustained emergency brake")
assert(ride({ 24.5, 21, 15, 10, 6, 0 }, nil, true) == 1, "hard moped stop")
assert(ride({ 36, 26, 18, 13, 3, 0 }, nil, false, 2) == 0, "impact cannot double as a skid")
assert(
	ride({ 35, 30, 24, 20, 28, 35, 30, 23 }, { true, true, true, false, true, true, true, true })
		== 1,
	"brief brake release"
)
local samples, pedal = { 34 }, { false }
for _ = 1, 2 do
	for _, v in { 29, 22, 15, 9, 3, 0 } do
		table.insert(samples, v)
		table.insert(pedal, true)
	end
	for i = 1, 32 do
		table.insert(samples, 34 * i / 32)
		table.insert(pedal, false)
	end
end
assert(ride(samples, pedal) == 2, "rearms after separate acceleration")
print("PASS tyre squeal: normal braking, sustained deceleration, rearm and collision suppression")
