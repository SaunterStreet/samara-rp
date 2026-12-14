--!strict
local Calendar = if game
	then require(game.ReplicatedStorage.Shared.world.SeasonCalendar)
	else require("../../shared/world/SeasonCalendar")
local Rules = {}
local kinds = { "WinterGlobe", "WinterPine", "WinterLantern" }
function Rules.new(): any
	return { Year = 0, Days = 0 }
end
function Rules.valid(p: any): boolean
	if p == nil then
		return true
	end
	return type(p) == "table"
		and type(p.Year) == "number"
		and p.Year % 1 == 0
		and p.Year >= 0
		and p.Year <= 9999
		and type(p.Days) == "number"
		and p.Days % 1 == 0
		and p.Days >= 0
		and p.Days <= 2147483647
		and (p.Year ~= 0 or p.Days == 0)
end
function Rules.atTree(outdoors: boolean, health: number, seated: boolean, distance: number): boolean
	return outdoors and health > 0 and not seated and distance >= 0 and distance <= 10
end
function Rules.claim(data: any, now: number): (boolean, string)
	local s = Calendar.at(now, nil)
	if s.GiftDay == 0 then
		return false, "OutsideSeason"
	end
	local season = data.SeasonalGifts or Rules.new()
	local bit = bit32.lshift(1, s.GiftDay - 1)
	if season.Year > s.Year or (season.Year == s.Year and bit32.band(season.Days, bit) ~= 0) then
		return false, "Already"
	end
	local home = data.Household.Home
	local stored = home.Stored or {}
	local item = kinds[1 + (s.GiftDay - 1) % #kinds]
	if (stored[item] or 0) >= 999 then
		return false, "Full"
	end
	stored[item] = (stored[item] or 0) + 1
	home.Stored = stored
	data.SeasonalGifts =
		{ Year = s.Year, Days = bit32.bor(if season.Year == s.Year then season.Days else 0, bit) }
	return true, item
end
return table.freeze(Rules)
