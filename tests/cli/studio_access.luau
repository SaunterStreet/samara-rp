--!strict
local dev = require("../../src/server/game/DevAccess")
assert(dev.check(true, 0, 10) and dev.check(true, dev.TestGameId, 10))
for _, id in { 0, dev.TestGameId, 999 } do
	assert(not dev.check(false, id, 10))
	assert(not dev.check(false, id, nil))
	assert(not dev.check(false, id, 10, true))
	assert(not dev.check(true, id, 10, false))
	assert(not dev.check(true, id, nil, false))
end
assert(not dev.check(true, 999, 10))
print("DEV is unavailable outside Studio, including the test universe")
