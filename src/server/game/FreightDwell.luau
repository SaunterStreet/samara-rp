--!strict

local Dwell = {}
type Sample = {
	dwell: number,
	dwellPaid: number?,
	stableSeconds: number?,
	stableSamples: number?,
	stableTravel: number?,
}

function Dwell.interrupt(state: Sample)
	state.dwell = 0
	state.stableSeconds, state.stableSamples, state.stableTravel = 0, 0, 0
end

-- Use distance travelled across all samples, so walking in circles within a
-- small radius does not look like standing at the workstation.
function Dwell.sample(
	state: Sample,
	elapsed: number,
	distance: number,
	allowed: boolean,
	velocityAtRest: boolean,
	required: number
): number
	local travel = (state.stableTravel or 0) + distance
	if not allowed or elapsed <= 0 or elapsed > 0.75 or distance > 0.08 or travel > 0.16 then
		Dwell.interrupt(state)
		return 0
	end
	local duration = (state.stableSeconds or 0) + elapsed
	local samples = (state.stableSamples or 0) + 1
	state.stableSeconds, state.stableSamples, state.stableTravel = duration, samples, travel
	-- A client-owned character can stop replicating with its last nonzero
	-- velocity. Require three supported, stationary observations over 0.5 s.
	if not velocityAtRest and (samples < 3 or duration < 0.5) then
		return 0
	end
	local counted = if velocityAtRest then elapsed else math.min(elapsed, duration - 0.5)
	state.dwell = math.min(required, state.dwell + counted)
	local previousCredit = state.dwellPaid or 0
	state.dwellPaid = math.max(state.dwell, previousCredit)
	return state.dwellPaid - previousCredit
end

return Dwell
