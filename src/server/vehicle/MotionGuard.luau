--!strict
-- Pure leaky-bucket displacement check. Burst allowance is capped: packet
-- bunching is tolerated, repeated fast motion cannot accumulate free credit.
local Guard = {}
local function finite(n: number): boolean
	return n == n and math.abs(n) < 1e7
end
function Guard.new(speed: number): any
	return { Speed = speed, Credit = speed * 0.75 + 6, Flight = 0 }
end
function Guard.step(
	state: any,
	dt: number,
	distance: number,
	speed: number,
	y: number,
	ground: boolean
): (boolean, string)
	if not finite(distance) or not finite(speed) or not finite(y) then
		return false, "NonFinite"
	end
	local rate = state.Speed * 1.35 + 8
	state.Credit = math.min(state.Speed * 0.75 + 6, state.Credit + rate * math.min(dt, 0.25))
		- distance
	state.Flight = if ground then 0 else state.Flight + dt
	if state.Credit < 0 or speed > rate + 25 then
		return false, "SpeedOrTeleport"
	end
	if state.Flight > 3 or y > 80 then
		return false, "Flight"
	end
	return true, "OK"
end
return Guard
