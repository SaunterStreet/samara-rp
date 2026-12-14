--!strict
local Cycle = require("../../src/shared/world/SignalCycle")
for _, ta in { false, true } do
	for _, tb in { false, true } do
		local prev, seen = {}, {}
		for k = -1, 1400 do
			local state, left = Cycle.at(k * 0.13, ta, tb)
			assert(left > 0)
			local active = 0
			for group, v in state do
				if v ~= "Red" then
					active += 1
					seen[group] = true
				end
				if prev[group] == "GreenBlink" and group:match("Vehicle") then
					assert(v == "GreenBlink" or v == "Yellow")
				end
				if v == "Green" and prev[group] == "Red" then
					for _, earlier in prev do
						assert(earlier == "Red")
					end
				end
			end
			assert(active <= 1)
			prev = state
		end
		assert(seen.VehicleA and seen.VehicleB and seen.Pedestrian)
		assert((seen.TramA == true) == ta and (seen.TramB == true) == tb)
	end
end
print("PASS: road, pedestrian and rail signal phases, clearance and transition boundaries")
