--!strict

-- Public vehicle definition. Permissions and input limits remain on the server.
local definition = {
	ModelName = "PrototypeCar",
	ChassisSize = Vector3.new(5.5, 1, 12),
	ChassisMass = 180,
	BallastFraction = 0.6,
	CenterOfMassOffset = Vector3.new(0, -0.6, 0),
	DriverOffset = Vector3.new(-1.25, 1, 0.5),
	Wheelbase = 8,
	TrackWidth = 7.2,
	Axles = table.freeze({
		table.freeze({ Name = "Front", Z = -4, Steering = true, Driven = false }),
		table.freeze({ Name = "Rear", Z = 4, Steering = false, Driven = true }),
	}),
	WheelRadius = 1.5,
	WheelWidth = 1.2,
	ContactHalfLength = 1, -- fore/aft ray footprint; 0 selects a single center ray
	MetersPerStud = 0.28,
	ForwardSpeed = 70 / 1.008, -- 70 km/h at the project's explicit length scale
	ReverseSpeed = 10,
	Acceleration = 16,
	EnginePower = 120000,
	GradeAssist = 1,
	BrakeDeceleration = 50,
	BrakeTorque = 6000, -- per wheel; converted to contact force through wheel radius
	BrakeResponse = 18,
	CoastDeceleration = 4,
	CoastResponse = 5,
	AeroDrag = 0.0005,
	TireFriction = 1.1,
	LateralResponse = 10,
	LowSpeedLateralResponse = 20,
	MaxLateralAcceleration = 65,
	SteeringCurve = table.freeze({
		table.freeze({ SpeedKmh = 0, Angle = 45 }),
		table.freeze({ SpeedKmh = 10, Angle = 45 }),
		table.freeze({ SpeedKmh = 20, Angle = 38 }),
		table.freeze({ SpeedKmh = 40, Angle = 28 }),
		table.freeze({ SpeedKmh = 60, Angle = 20 }),
		table.freeze({ SpeedKmh = 100, Angle = 12 }),
	}),
	SteeringResponseTime = 0.075,
	HighSpeedResponseTime = 0.16,
	SteeringCenterTime = 0.07,
	HighSpeedCenterTime = 0.13,
	SteeringInitialGain = 0.35,
	SteeringGripAcceleration = 50, -- studs/s^2; curvature envelope, not an applied force
	DriverWheelPrediction = true, -- visual wheels only; body physics remains server-owned
	SteeringRate = 300, -- degrees/second
	HighSpeedSteeringRate = 110,
	CenteringRate = 200,
	Ackermann = 0.7,
	SuspensionRestLength = 1.75,
	SuspensionDroop = 0.45,
	SuspensionSag = 0.6,
	SuspensionDampingRatio = 0.85,
	SuspensionAngularDampingScale = 0.35,
	MaxSuspensionLoad = 4,
	DirectionSwitchSpeed = 0.6,
	DirectionSwitchDelay = 0.3,
	InputInterval = 0.05,
	VisualInterval = 0.05,
}

export type Definition = typeof(definition)
return table.freeze(definition)
