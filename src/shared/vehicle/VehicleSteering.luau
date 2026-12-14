--!strict

local Config = require(script.Parent.VehicleConfig)
local Steering = {}

function Steering.speedKmh(speed: number, config: Config.Definition): number
	return math.abs(speed) * config.MetersPerStud * 3.6
end

local function curveLimit(speed: number, config: Config.Definition): number
	local kmh = Steering.speedKmh(speed, config)
	local curve = config.SteeringCurve
	for index = 2, #curve do
		local a, b = curve[index - 1], curve[index]
		if kmh <= b.SpeedKmh then
			local t = math.clamp((kmh - a.SpeedKmh) / (b.SpeedKmh - a.SpeedKmh), 0, 1)
			local blend = t * t * (3 - 2 * t)
			return a.Angle + (b.Angle - a.Angle) * blend
		end
	end
	return curve[#curve].Angle
end

function Steering.limit(speed: number, config: Config.Definition): number
	-- Bicycle geometry bounds requested curvature, not body yaw or body velocity.
	local gripAngle = math.deg(
		math.atan(config.SteeringGripAcceleration * config.Wheelbase / math.max(1, speed * speed))
	)
	return math.min(curveLimit(speed, config), gripAngle)
end

function Steering.response(
	value: number,
	intent: number,
	speed: number,
	dt: number,
	config: Config.Definition
): number
	local fade = math.clamp((Steering.speedKmh(speed, config) - 10) / 50, 0, 1)
	local low = if intent == 0 then config.SteeringCenterTime else config.SteeringResponseTime
	local high = if intent == 0 then config.HighSpeedCenterTime else config.HighSpeedResponseTime
	local tau = low + (high - low) * fade
	return value + (intent - value) * (1 - math.exp(-dt / tau))
end

function Steering.angle(value: number, speed: number, config: Config.Definition): number
	-- Nonzero slope at the origin: immediate small motion, then progressive full lock.
	local shaped = value
		* (config.SteeringInitialGain + (1 - config.SteeringInitialGain) * math.abs(value))
	return Steering.limit(speed, config) * shaped
end

function Steering.rate(speed: number, config: Config.Definition): number
	local fade = math.clamp(Steering.speedKmh(speed, config) / 60, 0, 1)
	return config.SteeringRate + (config.HighSpeedSteeringRate - config.SteeringRate) * fade
end

function Steering.intentForAngle(angle: number, speed: number, config: Config.Definition): number
	local normalized = math.clamp(angle / Steering.limit(speed, config), -1, 1)
	local gain = config.SteeringInitialGain
	if gain >= 1 then
		return normalized
	end
	local magnitude = (math.sqrt(gain * gain + 4 * (1 - gain) * math.abs(normalized)) - gain)
		/ (2 * (1 - gain))
	return math.sign(normalized) * magnitude
end

function Steering.wheelAngle(angle: number, side: number, config: Config.Definition): number
	if math.abs(angle) <= 0.1 then
		return angle
	end
	local radius = config.Wheelbase / math.tan(math.rad(math.abs(angle)))
	local offset = (if side * angle > 0 then -1 else 1) * config.TrackWidth / 2
	local geometric = math.deg(math.atan(config.Wheelbase / math.max(1, radius + offset)))
	return angle + math.sign(angle) * (geometric - math.abs(angle)) * config.Ackermann
end

return Steering
