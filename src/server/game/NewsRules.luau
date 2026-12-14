--!strict
-- The UTC day number is also the public edition number. Identical across servers.
local News = {}
local DAY = 86400
local jobs = {
	"Courier",
	"Mechanic",
	"Tram",
	"Factory",
	"Bus",
	"Postal",
	"CarCourier",
	"Minibus",
	"Construction",
	"Taxi",
	"Sanitation",
	"Trolley",
}
local aliases: { [string]: string } = {
	MopedCourier = "Courier",
	FactorySort = "Factory",
	FactoryPack = "Factory",
	mechanic = "Mechanic",
	postal = "Postal",
	construction = "Construction",
}
local cached: any = nil
function News.snapshot(at: number?): any
	local day = math.floor((at or os.time()) / DAY)
	if cached and cached.Day == day then
		return cached
	end
	local n = #jobs
	local first = (day * 5) % n + 1
	local seed = (day * 48271 + 167) % 2147483647
	local demand = { table.freeze({ Job = jobs[first], Percent = 20 + seed % 11 }) }
	if math.floor(seed / 13) % 2 == 1 then
		local second = (first - 1 + 1 + math.floor(seed / 37) % (n - 1)) % n + 1
		table.insert(
			demand,
			table.freeze({ Job = jobs[second], Percent = 20 + math.floor(seed / 19) % 11 })
		)
	end
	-- 18:00–19:00 in Samara (UTC+4), across all servers and client time zones.
	local start = day * DAY + 14 * 3600
	cached = table.freeze({
		Day = day,
		Demand = table.freeze(demand),
		XPJob = jobs[(first - 1 + math.floor(seed / 23) % n) % n + 1],
		XPStart = start,
		XPEnd = start + 3600,
	})
	return cached
end
function News.percent(kind: string, at: number?): number
	local job = aliases[kind] or kind
	for _, entry in News.snapshot(at).Demand do
		if entry.Job == job then
			return entry.Percent
		end
	end
	return 0
end
function News.xp(kind: string, at: number?): number
	local now = at or os.time()
	local edition = News.snapshot(now)
	return if (aliases[kind] or kind) == edition.XPJob
			and now >= edition.XPStart
			and now < edition.XPEnd
		then 2
		else 1
end
return table.freeze(News)
