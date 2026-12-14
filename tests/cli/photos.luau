--!strict
local R = require("../../src/server/game/PhotoRules")
local function check(passed: any)
	assert(passed, "Photo rule invariant failed")
end
local function id(n)
	return string.format("a5ca00a0-0100-8000-9999-%012x", n)
end
local day = 86405
local function frame(n)
	return {
		Id = id(n),
		When = day,
		Light = 953,
		Zone = 1,
		Location = { 12, 1, -35 },
		Camera = { 0, 0, 103, 0, 0, 60 },
		Filter = 2,
		Ground = 0x999944,
		GroundY = -52,
		Parts = {
			{ 1, { 0, 0, -45 }, { 10, 20, 30 }, { 0, 17, 0 }, 0xFF00AA, 0, { 1000, 1000, 1000 } },
		},
		Actors = { { -1, { 0, -24, 0 }, -90, 2, 0xC5A48A, 0x424253, 0x343445 } },
	}
end
local a = R.new()
check(R.valid(a) and R.add(a, frame(1)) and R.add(a, frame(1)) and #a.Frames == 1)
check(
	not R.camera({ 181, 0, 0, 0, 0, 60 })
		and not R.camera({ 0, 0, 0, 0, 0, 0 / 0 })
		and not R.camera({ 130, 130, 0, 0, 0, 60 })
)
check(not R.id("rbxassetid://123") and not R.camera({ 0, 0, 0, 0, 0, 60, 1 }))
local bad = frame(2)
bad.Parts[1][6] = "https://example.invalid/"
check(not R.add(a, bad))
bad = frame(2)
bad.Actors[1][4] = 40
check(not R.add(a, bad))
for i = 2, R.MaxFrames do
	check(R.add(a, frame(i)))
end
check(not R.add(a, frame(100)) and R.valid(a))
local packed = {
	Id = id(35),
	When = day,
	Zone = 1,
	Location = { 1, 2, 3 },
	Light = 700,
	People = 1,
	Scene = "{}",
}
local compact = R.new()
check(R.add(compact, packed) and R.valid(compact))
packed.Scene = string.rep("x", 12001)
check(not R.valid(compact))
local b = R.board()
local private = frame(1)
private.Zone = 3
check(not R.submit(b, 5, private, day))
check(R.submit(b, 5, frame(1), day) and R.submit(b, 5, frame(1), day))
check(
	not R.like(b, 5, id(1), day)
		and R.like(b, 6, id(1), day)
		and R.like(b, 6, id(1), day)
		and b.Rows[id(1)].Likes == 1
)
check(
	R.submit(b, 5, frame(2), day)
		and R.submit(b, 5, frame(3), day)
		and not R.submit(b, 5, frame(4), day)
)
check(R.ranked(b, day)[1].Frame.Id == id(1))
check(
	not R.like(b, 6, id(1), day + 86400)
		and #R.ranked(b, day + 86400) == 0
		and not R.submit(b, 5, frame(1), day + 86400)
)
print(
	"Photo rules: bounded camera and scenes, private album, daily ranking and unique votes passed"
)
