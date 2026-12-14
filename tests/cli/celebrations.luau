--!strict
local Rules = require("../../src/server/game/CelebrationRules")
for _, kind in Rules.Kinds do
	local e = assert(Rules.create(kind, 41, 100))
	assert(not Rules.invite(e, 41, 100))
	assert(Rules.invite(e, 42, 100))
	assert(not Rules.reply(e, 43, true, 101))
	assert(Rules.reply(e, 42, true, 101) and e.guests[42])
	assert(not Rules.reply(e, 42, true, 102))
	assert(Rules.invite(e, 43, 100) and Rules.reply(e, 43, false, 101) and not e.guests[43])
	assert(not Rules.invite(e, 43, 102))
	assert(Rules.invite(e, 44, 100) and not Rules.reply(e, 44, true, 220))
	for i = 1, Rules.Capacity - 1 do
		assert(Rules.invite(e, i, 221))
	end
	assert(not Rules.invite(e, 99, 221))
	Rules.remove(e, 42)
	assert(Rules.invite(e, 99, 221))
	assert(not Rules.reply(e, 99, true, e.ends))
	assert(not Rules.invite(e, 51, e.ends))
end
assert(not Rules.create("Other", 41, 100))
print("PASS four celebrations, private invitations, replies, capacity, cooldown and expiry")
