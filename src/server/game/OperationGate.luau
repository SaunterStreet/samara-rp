--!strict
-- Proof is created and advanced only by server stage handlers, never from a remote payload.
local Config = require(script.Parent.EconomyConfig)
local Gate = {}
function Gate.begin(kind: string, position: Vector3, now: number): any
	assert(Config.Operations[kind], "Unknown operation")
	return { Kind = kind, Started = now, StepAt = now, Position = position, Distance = 0, Hold = 0 }
end
function Gate.reject(proof: any, now: number, userId: number, reason: string): boolean
	if now >= (proof.WarnAt or 0) then
		warn(
			string.format(
				"[Economy] operation rejected user=%s kind=%s reason=%s",
				tostring(userId),
				proof.Kind,
				reason
			)
		)
		proof.WarnAt = now + 5
	end
	return false
end
function Gate.step(proof: any, target: Vector3, now: number, hold: number, userId: number): boolean
	local speed = Config.Operations[proof.Kind].MaxSpeed
	local required = math.max(0, (target - proof.Position).Magnitude - 16) / speed + hold
	if now - proof.StepAt + 0.001 < required then
		return Gate.reject(proof, now, userId, "step-too-fast")
	end
	return true
end
function Gate.advance(proof: any, target: Vector3, now: number)
	proof.Position, proof.StepAt = target, now
end
function Gate.addRoute(proof: any, distance: number)
	proof.Distance += math.max(0, distance - 50)
end
function Gate.ready(proof: any, now: number, userId: number): boolean
	local row = Config.Operations[proof.Kind]
	local minimum = math.max(row.MinimumSeconds, proof.Distance / row.MaxSpeed + proof.Hold)
	if now - proof.Started + 0.001 < minimum then
		return Gate.reject(proof, now, userId, "operation-too-fast")
	end
	return true
end
return Gate
