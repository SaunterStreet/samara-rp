--!strict
local Season = {}
function Season.at(now: number, override: any): any
	local utc = os.date("!*t", now) :: any
	local month, day = utc.month, utc.day
	local period = if month == 12
		then "NewYear"
		elseif month == 1 or month == 2 then "Winter"
		elseif month == 9 and day == 1 then "SchoolDay"
		elseif month >= 6 and month <= 8 then "Summer"
		else "Ordinary"
	return {
		Period = period,
		Year = utc.year,
		Day = day,
		GiftDay = if month == 12 then day else 0,
		Snow = if type(override) == "boolean"
			then override
			else period == "NewYear" or period == "Winter",
	}
end
return table.freeze(Season)
