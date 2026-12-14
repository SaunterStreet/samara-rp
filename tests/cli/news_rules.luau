--!strict
local News = require("../../src/server/game/NewsRules")
local counts, awards, frequencies = {}, {}, {}
local alias = {
	Factory = "FactoryPack",
	Courier = "MopedCourier",
	Mechanic = "mechanic",
	Postal = "postal",
	Construction = "construction",
}
for day = 20500, 20865 do
	local midnight = day * 86400
	local news = News.snapshot(midnight)
	assert(news.Day == day and news == News.snapshot(midnight + 86399))
	assert(news.XPStart == midnight + 14 * 3600 and news.XPEnd == news.XPStart + 3600)
	assert(#news.Demand == 1 or #news.Demand == 2)
	counts[#news.Demand] = true
	local seen = {}
	for _, offer in news.Demand do
		assert(not seen[offer.Job] and offer.Percent >= 20 and offer.Percent <= 30)
		seen[offer.Job], frequencies[offer.Job] = true, true
		assert(News.percent(alias[offer.Job] or offer.Job, midnight) == offer.Percent)
	end
	assert(News.percent("Unknown", midnight) == 0)
	local operation = alias[news.XPJob] or news.XPJob
	awards[news.XPJob] = true
	assert(News.xp(operation, news.XPStart - 1) == 1 and News.xp(operation, news.XPEnd) == 1)
	assert(News.xp(operation, news.XPStart) == 2 and News.xp(operation, news.XPEnd - 1) == 2)
	assert(News.xp("Unknown", news.XPStart) == 1)
	News.snapshot(midnight + 86400)
	local replay = News.snapshot(midnight + 3600)
	assert(replay.XPJob == news.XPJob and #replay.Demand == #news.Demand)
	for i, entry in news.Demand do
		assert(replay.Demand[i].Job == entry.Job and replay.Demand[i].Percent == entry.Percent)
	end
end
local n, nx = 0, 0
for _ in frequencies do
	n += 1
end
for _ in awards do
	nx += 1
end
assert(counts[1] and counts[2] and n == 12 and nx == 12)
print(
	"PASS city news: 366 UTC editions, all jobs, weekly-independent replay, pay aliases and exact double-XP boundaries"
)
