--!strict

-- Delivery vehicle only. Passenger-car configuration remains frozen.
return table.freeze({
	MaxSpeedKmh = 30,
	ReverseSpeed = 5,
	Acceleration = 20,
	SpeedResponse = 6,
	BrakeDeceleration = 20,
	BrakeResponse = 7,
	CoastResponse = 0.4,
})
