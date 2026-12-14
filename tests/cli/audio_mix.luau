--!strict
local mix = require("../../src/shared/audio/MixSettings")
local first, other = mix.new(), mix.new()
assert(mix.valid(first) and mix.equal(first, other))
first.Master, first.Muted = 0, true
assert(mix.valid(first) and not mix.equal(first, other) and other.Master == 100 and not other.Muted)
for _, key in mix.groups do
	local v = mix.new()
	for _, bad in { -1, 101, 1.1, math.huge, 0 / 0, true, "3", {} } do
		v[key] = bad
		assert(not mix.valid(v))
	end
	v[key] = nil
	assert(not mix.valid(v))
end
for _, bad in { 0, "false", {} } do
	local v = mix.new()
	v.Muted = bad
	assert(not mix.valid(v))
end
local extra = mix.new()
extra.Currency = 3
assert(not mix.valid(extra))
assert(not mix.valid(nil) and not mix.valid({}) and not mix.valid("100"))
print("PASS audio preferences: six bounded integer channels, independent mute, strict payload")
