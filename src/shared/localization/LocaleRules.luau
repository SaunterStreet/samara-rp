--!strict
local Rules = {}

function Rules.valid(value: any): boolean
	return value == "auto" or value == "ru" or value == "en"
end

function Rules.select(preference: any, account: string?): string
	if preference == "en" or preference == "ru" then
		return preference
	end
	local prefix = string.lower(account or ""):match("^([a-z]+)")
	return if prefix == "ru"
			or prefix == "uk"
			or prefix == "be"
			or prefix == "kk"
		then "ru"
		else "en"
end

function Rules.form(locale: string, value: number): string
	local n = math.abs(value)
	if locale ~= "ru" then
		return if n == 1 then "One" else "Many"
	end
	if n ~= math.floor(n) then
		return "Few"
	end
	local last, teens = n % 10, n % 100
	if last == 1 and teens ~= 11 then
		return "One"
	elseif last >= 2 and last <= 4 and (teens < 12 or teens > 14) then
		return "Few"
	end
	return "Many"
end

function Rules.number(locale: string, value: number, digits: number?): string
	local precision = math.clamp(math.floor(digits or (if value % 1 == 0 then 0 else 6)), 0, 6)
	local raw = string.format("%." .. precision .. "f", math.abs(value))
	local whole, fraction = string.match(raw, "^(%d+)%.?(%d*)$")
	if not whole then
		return tostring(value)
	end
	local group = if locale == "ru" then " " else ","
	local grouped =
		string.reverse(string.reverse(whole):gsub("(%d%d%d)", "%1" .. group)):gsub("^[ ,]", "")
	if digits == nil then
		fraction = fraction:gsub("0+$", "")
	end
	local sign = if value < 0 and tonumber(raw) ~= 0 then "-" else ""
	return sign
		.. grouped
		.. (if fraction == "" then "" else (if locale == "ru" then "," else ".") .. fraction)
end

function Rules.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return if s >= 3600
		then string.format("%d:%02d:%02d", math.floor(s / 3600), math.floor(s / 60) % 60, s % 60)
		else string.format("%d:%02d", math.floor(s / 60), s % 60)
end

return table.freeze(Rules)
