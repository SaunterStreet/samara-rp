--!strict

-- Private pure sampling rules. Only actual server observations may supply this
-- record; no client clock, position, eligibility or reward enters this module.
local Activity = {}
local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function Activity.eligible(sample: any): boolean
	return type(sample) == "table"
		and sample.HasRoot == true
		and sample.Alive == true
		and sample.Seated == false
		and sample.ValidStep == true
		and sample.WithinFactory == true
end

function Activity.walkingSeconds(sample: any): number
	if
		not Activity.eligible(sample)
		or sample.HasPrevious ~= true
		or sample.PreviousEligible ~= true
		or sample.SameStation ~= true
		or not finite(sample.Elapsed)
		or sample.Elapsed <= 0
		or sample.Elapsed > 0.75
		or not finite(sample.Distance)
		or sample.Distance <= 0.1
		or not finite(sample.Progress)
		or sample.Progress <= 0.02
		or not finite(sample.LinearSpeed)
		or sample.LinearSpeed < 0
		or sample.LinearSpeed > 25
	then
		return 0
	end
	local speed = sample.Distance / sample.Elapsed
	if speed < 0.75 or speed > 25 then
		return 0
	end
	return math.min(sample.Elapsed, 0.4)
end

return table.freeze(Activity)
