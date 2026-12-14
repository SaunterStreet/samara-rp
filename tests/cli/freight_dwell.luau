--!strict
local Dwell = require("../../src/server/game/FreightDwell")
local state: any = { dwell = 0 }
for _ = 1, 2 do
	assert(Dwell.sample(state, 0.2, 0, true, false, 2) == 0)
end
local earned = Dwell.sample(state, 0.2, 0, true, false, 2)
assert(earned > 0 and earned < 0.11)
for _ = 1, 12 do
	earned += Dwell.sample(state, 0.2, 0, true, false, 2)
end
assert(state.dwell == 2 and earned == 2)

-- Reselecting the same station or losing an observation cannot repeat credit.
assert(Dwell.sample(state, 0.2, 0, false, false, 2) == 0 and state.dwell == 0)
for _ = 1, 12 do
	assert(Dwell.sample(state, 0.2, 0, true, true, 2) == 0)
end
assert(state.dwell == 2)
for _, gap in { 0, 1.2 } do
	assert(Dwell.sample(state, gap, 0, true, true, 2) == 0 and state.dwell == 0)
end

-- A moving avatar remains within the 8-stud station but cannot work. Even a
-- tiny circular walk has a nonzero cumulative path and breaks the observation.
for _ = 1, 30 do
	Dwell.sample(state, 0.2, 0.05, true, false, 2)
	assert(state.dwell < 0.2)
end
assert(Dwell.sample(state, 0.2, 0.5, true, true, 2) == 0 and state.dwell == 0)
for _ = 1, 15 do
	assert(Dwell.sample(state, 0.2, 0, false, false, 2) == 0 and state.dwell == 0)
end
print(
	"PASS freight workstation dwell: stable supported position, continuous observation, one credit"
)
