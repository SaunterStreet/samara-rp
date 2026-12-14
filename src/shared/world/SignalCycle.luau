--!strict
-- Opposing road approaches share a stage. Cross streets, rail and pedestrians
-- have separate greens, with an all-red clearance between every movement.
local Cycle = {}
local basic =
	{ VehicleA = "Red", VehicleB = "Red", TramA = "Red", TramB = "Red", Pedestrian = "Red" }
local function program(tramA: boolean, tramB: boolean): { any }
	local phases = {}
	local function stage(group: string, steady: number, blink: number, yellow: number)
		table.insert(phases, { group, "Green", steady })
		table.insert(phases, { group, "GreenBlink", blink })
		if yellow > 0 then
			table.insert(phases, { group, "Yellow", yellow })
		end
		table.insert(phases, { "", "Red", 2 })
	end
	stage("VehicleA", 15, 3, 3)
	stage("VehicleB", 11, 3, 3)
	if tramA then
		stage("TramA", 9, 2, 0)
	end
	if tramB then
		stage("TramB", 9, 2, 0)
	end
	stage("Pedestrian", 13, 3, 0)
	return phases
end
local modes =
	{ program(false, false), program(true, false), program(false, true), program(true, true) }
function Cycle.at(seconds: number, tramA: boolean, tramB: boolean): (any, number, number)
	local phases = modes[1 + (if tramA then 1 else 0) + (if tramB then 2 else 0)]
	local period = 0
	for _, p in phases do
		period += p[3]
	end
	local at = seconds % period
	for i, p in phases do
		if at < p[3] then
			local result = table.clone(basic) :: { [string]: string }
			if p[1] ~= "" then
				result[p[1]] = p[2]
			end
			return result, p[3] - at, i
		end
		at -= p[3]
	end
	error("Invalid intersection clock")
end
return table.freeze(Cycle)
