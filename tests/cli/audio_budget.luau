--!strict
local Budget = require("../../src/shared/audio/VoiceBudget")
local rows = {}
local function rank(row)
	return row.p, row.t
end
for i = 1, Budget.Limit do
	rows[i] = { p = nil, t = i }
end
for i = 1, Budget.Limit do
	local index = Budget.acquire(rows, 2, rank)
	assert(index == i, "Reuse the first idle slot")
	rows[i].p = 2
end
assert(Budget.acquire(rows, 2, rank) == nil, "A full pool protects equal and higher priorities")
assert(Budget.acquire(rows, 1, rank) == nil, "A full pool protects equal and higher priorities")
assert(Budget.acquire(rows, 4, rank) == 1, "Evict the oldest lower-priority voice")
rows[10].p = 1
assert(Budget.acquire(rows, 4, rank) == 10, "Prefer evicting the quiet background tier")
rows[12].p = nil
local reusable = Budget.acquire(rows, 4, rank)
assert(reusable == 12 and #rows == Budget.Limit, "Reuse an idle slot without expanding the pool")
print("PASS audio voice ceiling, reservation priorities and slot reuse")
