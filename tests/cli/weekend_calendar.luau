--!strict
local calendar = require("../../src/shared/world/WeekendCalendar")
-- Saturday 28 November 2026 at 09:00 UTC.
local start = 1795856400
local event, phase = calendar.state(start - 601)
assert(event.id == "Clean" and phase == "Later")
assert(select(2, calendar.state(start - 600)) == "Soon")
assert(select(2, calendar.state(start)) == "Active")
assert(select(2, calendar.state(start + 1799)) == "Active")
assert(select(2, calendar.state(start + 1800)) == "Later")
for _, time in { 0, start, start + 86400 * 4 } do
	local rows = calendar.upcoming(time)
	assert(#rows >= 5)
	for i = 2, #rows do
		assert(rows[i].start > rows[i - 1].start)
	end
end
-- The town uses UTC even when two players see different local times.
for _, entry in
	{
		{ 3, "Race" },
		{ 5, "Fair" },
		{ 10, "Night" },
		{ 12, "NightTram" },
		{ 26, "Fair" },
		{ 30, "Race" },
		{ 34, "Night" },
		{ 35, "NightTram" },
	}
do
	local starts = start + entry[1] * 3600
	local announced, notice = calendar.state(starts - 600)
	assert(announced.id == entry[2] and notice == "Soon")
	local live, state = calendar.state(starts + 1799)
	assert(live.start == starts and live.id == entry[2] and state == "Active")
	assert(calendar.state(starts + 1800).start > starts)
end
assert(calendar.winter(12, nil) and calendar.winter(1, nil) and not calendar.winter(11, nil))
assert(calendar.winter(7, true) and not calendar.winter(12, false))
print("UTC weekend schedule, ten-minute notices, end boundary and winter overrides passed")
