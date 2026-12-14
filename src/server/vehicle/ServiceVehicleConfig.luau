--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Private service fleet prototypes. Coefficients below are hypotheses awaiting
-- heavy-vehicle route/passenger trials; accepted personal-car tuning is untouched.
local Config = {}
local function passengers(rows: { number }, x: number, y: number): { Vector3 }
	local result = {}
	for _, z in rows do
		for _, side in { -1, 1 } do
			table.insert(result, Vector3.new(side * x, y, z))
		end
	end
	return table.freeze(result)
end

local function heavy(
	id: string,
	asset: string,
	mass: number,
	length: number,
	wheelbase: number,
	track: number,
	radius: number
): any
	return {
		Id = id,
		Mode = "HeavyRoad",
		Asset = asset,
		Mass = mass,
		ChassisSize = Vector3.new(track - 1.2, 1, length - 2),
		BallastFraction = 0.6,
		CenterOfMassOffset = Vector3.new(0, -0.7, 0),
		Wheelbase = wheelbase,
		TrackWidth = track,
		WheelRadius = radius,
		WheelWidth = 1.2,
		SuspensionRestLength = 1.75,
		SuspensionSag = 0.6,
		SuspensionDroop = 0.55,
		DampingRatio = 0.95,
		MaxSuspensionLoad = 3,
		ForwardSpeed = 40 / 1.008,
		ReverseSpeed = 4,
		Acceleration = 10,
		BrakeDeceleration = 25,
		BrakeResponse = 8,
		CoastResponse = 0.7,
		DriveResistance = 0.12,
		LateralResponse = 7,
		TireFriction = 1.05,
		MaxLateralAcceleration = 35,
		MaxSteeringDegrees = 32,
		SteeringRate = 100,
		CenteringRate = 100,
		DirectionSwitchDelay = 0.7,
		VisualInterval = 0.1,
		DriverOffset = Vector3.new(-2.4, 1.55, -wheelbase / 2 - 1.5),
		FloorY = 0.65,
		FloorWidth = track - 1.4,
		FloorLength = length - 4,
		Passengers = {},
		BodyOffset = Vector3.zero,
		Color = Color3.fromRGB(96, 128, 120),
		BoardingSpeed = 1.2,
		BoardingRadius = 12,
		Envelope = Vector3.new(track + 1.2, 8, length),
	}
end

local bus = heavy("bus", "RouteBusBody", 620, 31, 20, 9.2, 1.5)
bus.Name, bus.RouteId = L10n.source("Text.c6eb57fa23d2"), "Bus"
bus.Passengers = passengers({ -6, -2, 2, 6, 10 }, 2.15, 1.8)
local trolley = heavy("trolley", "ServiceTrolleyBody", 700, 31, 20, 9.2, 1.5)
trolley.Name, trolley.RouteId = L10n.source("Text.c30384a50f68"), "Trolley"
trolley.Passengers = passengers({ -6, -2, 2, 6, 10 }, 2.15, 1.8)
trolley.Color, trolley.ForwardSpeed = Color3.fromRGB(87, 120, 148), 35 / 1.008
trolley.PoleBases, trolley.PoleTips =
	{ Vector3.new(-1, 6.9, 3), Vector3.new(1, 6.9, 3) },
	{ Vector3.new(-1.07, 17.17, 10), Vector3.new(1.07, 17.17, 10) }
local refuse = heavy("sanitation", "ServiceRefuseBody", 680, 22, 11, 8.2, 1.6)
refuse.Name, refuse.Color = L10n.source("Text.3d87a64bc7a4"), Color3.fromRGB(105, 136, 98)
refuse.DriverOffset, refuse.Passengers =
	Vector3.new(-2.35, 1.55, -6.8), { Vector3.new(2.35, 1.55, -6.8) }
refuse.LiftPosition, refuse.DumpPosition = Vector3.new(0, 0.2, 10.8), Vector3.new(0, 1.6, 10.5)
refuse.SuspensionRestLength, refuse.SuspensionSag = 1.8, 0.65
refuse.FloorLength, refuse.FloorWidth = 7.5, 6.8
refuse.FloorOffset = Vector3.new(0, 0, -6.3)
refuse.MaxSteeringDegrees = 34
local tram = heavy("tram", "ServiceTramBody", 900, 35, 22, 5.44, 1.4)
-- Actual rail centers in ProductionDistrict are X±2.72. Body/floor width is
-- independent from the physical support gauge; the cabin remains accessible.
tram.ChassisSize, tram.Envelope, tram.FloorWidth =
	Vector3.new(8.4, 1, 33), Vector3.new(9.6, 8, 35), 8.2
tram.Name, tram.Mode, tram.RouteId = L10n.source("Text.28b2f0d43e1f"), "GuidedTram", "Tram"
tram.DriverOffset, tram.Passengers =
	Vector3.new(-2.5, 2, -13.6), passengers({ -7, -3, 1, 5, 9 }, 2.2, 1.9)
tram.SuspensionRestLength, tram.SuspensionSag = 1.65, 0.5
tram.ForwardSpeed, tram.Acceleration, tram.BrakeDeceleration = 35 / 1.008, 7, 12
tram.RouteGuideGain, tram.RouteGuideDamping, tram.MaxGuideAcceleration = 8, 5, 30
tram.RouteCorridor, tram.RouteSearchWindow, tram.RouteLookAhead = 7, 80, 8
tram.OrientationResponse, tram.MaxAngularVelocity, tram.MaxTorquePerMass = 8, 0.7, 20000
tram.Color = Color3.fromRGB(164, 91, 72)
tram.PantographBase, tram.PantographTip = Vector3.new(0, 6.9, 3), Vector3.new(0, 17.27, 3)

local minibus = heavy("minibus", "KurganVanBody", 420, 15.1, 8, 7.2, 1.5)
minibus.Name, minibus.RouteId = L10n.source("Text.9cef82d5cadf"), "Minibus"
minibus.Passengers = passengers({ 0, 3, 5.5 }, 1.5, 1.8)
minibus.DriverOffset = Vector3.new(-1.6, 1.55, -4.6)
minibus.BoardingRadius, minibus.ForwardSpeed = 20, 45 / 1.008
minibus.FloorWidth, minibus.FloorLength = 5.8, 11
local definitions = {
	carCourier = {
		Id = "carCourier",
		Name = L10n.source("Text.6e6be42c9d97"),
		Mode = "AcceptedCar",
		CatalogId = "kurgan",
		Passengers = {},
		BoardingSpeed = 1.2,
		BoardingRadius = 12,
	},
	taxi = {
		Id = "taxi",
		Name = L10n.source("Text.23f3b3936b83"),
		Mode = "AcceptedCar",
		CatalogId = "volna_sedan",
		Passengers = {
			Vector3.new(1.25, 0.35, 0.5),
			Vector3.new(-1.25, 0.35, 2.65),
			Vector3.new(1.25, 0.35, 2.65),
		},
		BoardingSpeed = 1.2,
		BoardingRadius = 12,
	},
	bus = bus,
	minibus = minibus,
	trolley = trolley,
	sanitation = refuse,
	tram = tram,
}
for _, definition in definitions do
	for _, value in definition do
		if type(value) == "table" and not table.isfrozen(value) then
			table.freeze(value)
		end
	end
	table.freeze(definition)
end

function Config.get(id: string): any?
	local aliases = {
		CarCourier = "carCourier",
		Sanitation = "sanitation",
		Taxi = "taxi",
		Bus = "bus",
		Minibus = "minibus",
		Tram = "tram",
		Trolley = "trolley",
	}
	return definitions[aliases[id] or id]
end

function Config.ids(): { string }
	return { "CarCourier", "Sanitation", "Taxi", "Bus", "Tram", "Trolley", "Minibus" }
end

Config.MaximumActive = 24

return table.freeze(Config)
