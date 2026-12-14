--!strict
-- The ring meter is drawn locally. The server evaluates the same bounded sweep at receipt time.
local Play = {}
Play.needed, Play.attempts, Play.window, Play.duration = 3, 6, 0.145, 120
function Play.aim(seconds: number): number
	local phase = (math.max(0, seconds) % 3.2) / 1.6
	return 0.07 + 0.86 * (1 - math.abs(phase - 1))
end
function Play.peg(index: number): number
	return 0.18 + (index - 1) * 0.32
end
function Play.hit(kind: string, target: number, choice: any, seconds: number): boolean
	if seconds < 0 then
		return false
	end
	if kind == "Balloons" then
		return choice == target
	end
	return kind == "Rings" and math.abs(Play.aim(seconds) - Play.peg(target)) <= Play.window
end
return table.freeze(Play)
