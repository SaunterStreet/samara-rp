--!strict
local bay = require("../../src/server/game/TransitBoardingBay")
local rider = {}
assert(not bay.stalled(rider, "Door", 12, 0))
assert(not bay.stalled(rider, "Door", 6, 4))
assert(not bay.stalled(rider, "Door", 6.1, 11.9))
assert(bay.stalled(rider, "Door", 5.8, 12))
assert(not bay.stalled(rider, "Seat", 8, 13))
assert(not bay.stalled(rider, "Seat", 7, 20))
assert(bay.stalled(rider, "Seat", 8, 28))
print("Minibus boarding tracks forward progress separately for each walking phase")
