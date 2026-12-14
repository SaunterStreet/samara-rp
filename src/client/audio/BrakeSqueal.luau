--!strict
-- Compare a short interval of wheel speed while the actual brake is applied.
type Brake = {
	peak: number?,
	peakAt: number?,
	releasedAt: number?,
	latched: boolean?,
	playedAt: number?,
}
local BrakeSqueal = {}
function BrakeSqueal.sample(
	b: Brake,
	now: number,
	interval: number,
	previousSpeed: number,
	speed: number,
	braking: boolean,
	impact: boolean,
	moped: boolean
): boolean
	if not braking then
		b.releasedAt = b.releasedAt or now
		if now - (b.releasedAt :: number) >= 0.35 then
			b.peak, b.peakAt, b.latched = nil, nil, false
		end
		return false
	end
	b.releasedAt = nil
	if impact then
		b.latched = true
	end
	if b.latched or interval > 0.45 then
		b.peak, b.peakAt = nil, nil
		return false
	end
	if not b.peak or previousSpeed > b.peak or now - (b.peakAt :: number) > 0.6 then
		b.peak, b.peakAt = previousSpeed, now - interval
	end
	local peak, elapsed = b.peak :: number, now - (b.peakAt :: number)
	local loss = peak - speed
	if
		peak >= (if moped then 24 else 26)
		and elapsed >= 0.22
		and loss >= math.max(8.5, peak * 0.24)
		and loss >= 23 * elapsed
		and now - (b.playedAt or -math.huge) >= 4
	then
		b.latched, b.playedAt = true, now
		return true
	end
	return false
end
return BrakeSqueal
