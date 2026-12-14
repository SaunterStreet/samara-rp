--!strict
local Rules = {}
function Rules.daylight(hour: number): number
	-- Twilight lasts one game hour. The streetlights themselves switch at 06:00 and 18:00.
	return math.clamp(math.min(hour - 5.5, 18.5 - hour), 0, 1)
end
function Rules.hour(startHour: number, minutes: number, epoch: number, now: number): number
	return if minutes > 0 then (startHour + (now - epoch) * 24 / (minutes * 60)) % 24 else startHour
end
function Rules.falloff(distance: number, radius: number): number
	local x = math.clamp(1 - distance / radius, 0, 1)
	return x * x * (3 - 2 * x)
end
function Rules.dayDetail(key: string, hour: number): boolean
	if key == "Rooster" then
		return hour >= 5 and hour < 9
	end
	if key == "DogBark" or key == "TrainDistant" or key == "CarPass" then
		return true
	end
	return hour >= 6 and hour < 20
end
return table.freeze(Rules)
