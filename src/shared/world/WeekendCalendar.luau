--!strict
-- UTC epoch day zero was a Thursday. All clients use the same starts.
local Calendar = {}
local day = 86400
local schedule = {
	{ id = "Clean", weekday = 2, hour = 9 },
	{ id = "Race", weekday = 2, hour = 12 },
	{ id = "Fair", weekday = 2, hour = 14 },
	{ id = "Night", weekday = 2, hour = 19 },
	{ id = "NightTram", weekday = 2, hour = 21 },
	{ id = "Fair", weekday = 3, hour = 11 },
	{ id = "Race", weekday = 3, hour = 15 },
	{ id = "Night", weekday = 3, hour = 19 },
	{ id = "NightTram", weekday = 3, hour = 20 },
}
-- The preview clock is restricted to unpublished local Studio playtests.
function Calendar.now(): number
	if game:GetService("RunService"):IsStudio() and game.GameId == 0 then
		local preview = workspace:GetAttribute("WeekendPreviewUTC")
		if typeof(preview) == "number" and preview > 0 and preview < 4e9 then
			return math.floor(preview)
		end
	end
	return os.time()
end
function Calendar.upcoming(now: number): { any }
	local week = math.floor(now / (7 * day)) * 7 * day
	local rows = {}
	for offset = -1, 1 do
		for _, s in schedule do
			local start = week + offset * 7 * day + s.weekday * day + s.hour * 3600
			if start + 1800 > now then
				table.insert(rows, { id = s.id, start = start, finish = start + 1800 })
			end
		end
	end
	table.sort(rows, function(a, b)
		return a.start < b.start
	end)
	return rows
end
function Calendar.state(now: number): (any, string)
	local first = Calendar.upcoming(now)[1]
	return first,
		if now >= first.start then "Active" elseif first.start - now <= 600 then "Soon" else "Later"
end
function Calendar.winter(month: number, override: any): boolean
	if typeof(override) == "boolean" then
		return override
	end
	return month == 12 or month == 1 or month == 2
end
return table.freeze(Calendar)
