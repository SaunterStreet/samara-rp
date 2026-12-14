--!strict
-- Leave headroom for the avatar's jump and landing alongside the project mix.
local Budget = { Limit = 20 }

function Budget.acquire<T>(voices: { T }, priority: number, rank: (T) -> (number?, number)): number?
	local weakest: number? = nil
	local lowest, oldest = priority, math.huge
	for index, voice in voices do
		local level, started = rank(voice)
		if level == nil then
			return index
		end
		if level < priority and (level < lowest or (level == lowest and started < oldest)) then
			weakest, lowest, oldest = index, level, started
		end
	end
	return weakest
end

return table.freeze(Budget)
