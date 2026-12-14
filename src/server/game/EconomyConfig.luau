--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Single private economy configuration; offline simulator reads this same JSON block.
local data = game:GetService("HttpService"):JSONDecode([==[
{
  "Version": 2,
  "TargetPerMinute": 450,
  "PremiumPercent": {"Courier":0,"FactorySort":0,"FactoryPack":0,"construction":0,"postal":10,"mechanic":30,"CarCourier":25,"Sanitation":20,"Taxi":30,"Bus":40,"Tram":60,"Trolley":50,"Minibus":35},
  "Ranks": [{"Key":"PX.Rank.Trainee","Minutes":0,"Bonus":10},{"Key":"PX.Rank.Experienced","Minutes":15,"Bonus":20},{"Key":"PX.Rank.Master","Minutes":75,"Bonus":30}],
  "LivePassengerBonus": 300,
  "Homes": {"Dorm":{"Rent":300,"Buy":18000},"Panel":{"Rent":1200,"Buy":105000},"Modern":{"Rent":2600,"Buy":185000},"House":{"Rent":4800,"Buy":310000}},
  "TimedRide": {"Transit": 25, "Taxi": 120, "WaitSeconds": 40, "PlayerOfferSeconds": 35, "Cooldown": 20},
  "LiveFares": {"Transit": 40, "Minibus": 60, "Taxi": {"Base": 80, "Maximum": 200, "StudsPerRuble": 12}},
  "FuelPricePerLitre": 50,
  "RoadOrder": {
    "Fees": {"Speed":300,"Red":600,"Disobey":1000,"Documents":350,"Arrears":200},
    "WarningDebt":600,"MandatoryStopDebt":1500,"SuspensionDebt":2800,"DetentionDebt":5000,
    "SpeedGraceKmh":10,"CameraCooldown":30,"PostCooldown":110,"RandomStopChance":0.25,
    "ApproachStuds":255,"StopSeconds":2.5,"StopSpeedKmh":2,"SuspensionSeconds":900,
    "DetentionSeconds":1800,"WorkSeconds":8,"WorkCredit":100,"CheckpointSeconds":15
  },
  "Thresholds": [
    0,
    460,
    880,
    960,
    1140,
    1320,
    1500,
    1680,
    1860,
    2040,
    2234,
    2443,
    2666,
    2904,
    3156,
    3422,
    3703,
    3998,
    4308,
    4632,
    4970,
    5323,
    5690,
    6072,
    6468,
    6878,
    7303,
    7742,
    8196,
    8664,
    9146,
    9643,
    10154,
    10680,
    11220,
    11774,
    12343,
    12926,
    13524,
    14136,
    14762,
    15403,
    16058,
    16728,
    17412,
    18110,
    18823,
    19550,
    20292,
    21048
  ],
  "Operations": {
    "Courier": {
      "Name": "Text.fc2abc32b631",
      "Label": "Text.8299ff8fe986",
      "CycleSeconds": 90,
      "OperationsPerMinute": 0.6666666666666666,
      "MinimumSeconds": 18,
      "MaxSpeed": 29.761904761904763,
      "XP": 3
    },
    "FactorySort": {
      "Name": "Text.059731141966",
      "Label": "Text.8a2131ac2c48",
      "CycleSeconds": 30,
      "OperationsPerMinute": 2.0,
      "MinimumSeconds": 8,
      "MaxSpeed": 25,
      "XP": 1
    },
    "FactoryPack": {
      "Name": "Text.b5a586d8413a",
      "Label": "Text.633e7d536f4c",
      "CycleSeconds": 30,
      "OperationsPerMinute": 2.0,
      "MinimumSeconds": 8,
      "MaxSpeed": 25,
      "XP": 1
    },
    "construction": {
      "Name": "Text.9e9e3a28e15e",
      "Label": "Text.7e46a25eb0fe",
      "CycleSeconds": 30,
      "OperationsPerMinute": 2.0,
      "MinimumSeconds": 10,
      "MaxSpeed": 25,
      "XP": 1
    },
    "postal": {
      "Name": "Text.4a82ad507507",
      "Label": "Text.17e813ae7da8",
      "CycleSeconds": 120,
      "OperationsPerMinute": 0.5,
      "MinimumSeconds": 10,
      "MaxSpeed": 25,
      "XP": 4
    },
    "mechanic": {
      "Name": "Text.42da4a176d83",
      "Label": "Text.27b17e39b014",
      "CycleSeconds": 30,
      "OperationsPerMinute": 2.0,
      "MinimumSeconds": 10,
      "MaxSpeed": 25,
      "XP": 1
    },
    "CarCourier": {
      "Name": "Text.07feb76308a9",
      "Label": "Text.63de19b5f389",
      "CycleSeconds": 120,
      "OperationsPerMinute": 0.5,
      "MinimumSeconds": 20,
      "MaxSpeed": 69.44444444444444,
      "XP": 4
    },
    "Sanitation": {
      "Name": "Text.f838e10d7555",
      "Label": "Text.2da49b057a99",
      "CycleSeconds": 150,
      "OperationsPerMinute": 0.4,
      "MinimumSeconds": 28,
      "MaxSpeed": 39.682539682539684,
      "XP": 5
    },
    "Taxi": {
      "Name": "Text.8fc3b37d0ab6",
      "Label": "Text.bc4819b96c67",
      "CycleSeconds": 60,
      "OperationsPerMinute": 1.0,
      "MinimumSeconds": 6,
      "MaxSpeed": 69.44444444444444,
      "XP": 2
    },
    "Bus": {
      "Name": "Text.e452f8c53a58",
      "Label": "Text.529215ae5a12",
      "CycleSeconds": 240,
      "OperationsPerMinute": 0.25,
      "MinimumSeconds": 72,
      "MaxSpeed": 39.682539682539684,
      "XP": 8
    },
    "Tram": {
      "Name": "Text.29faf0cca695",
      "Label": "Text.529215ae5a12",
      "CycleSeconds": 210,
      "OperationsPerMinute": 0.2857142857142857,
      "MinimumSeconds": 64,
      "MaxSpeed": 34.72222222222222,
      "XP": 7
    },
    "Trolley": {
      "Name": "Text.30b64dbe7677",
      "Label": "Text.529215ae5a12",
      "CycleSeconds": 180,
      "OperationsPerMinute": 0.3333333333333333,
      "MinimumSeconds": 40,
      "MaxSpeed": 34.72222222222222,
      "XP": 6
    }
  },
  "Cars": {
    "volna": 9500,
    "yantar": 28000,
    "volna_sedan": 56000,
    "bereg": 72000,
    "granit": 105000,
    "terek": 165000,
    "taiga": 220000,
    "kurgan": 135000,
    "ladoga": 420000,
    "strizh": 850000
  },
  "Phones": {
    "Onsong": 600,
    "YouPhone": 1000,
    "GukolPixi": 1500
  },
  "ActivityWindow": 120,
  "ActivityMinuteXP": 1
}
]==])
for kind, operation in data.Operations do
	operation.BasePay = math.round(
		data.TargetPerMinute * (1 + data.PremiumPercent[kind] / 100) * operation.CycleSeconds / 60
	)
	operation.Name = L10n.source(operation.Name)
	operation.Label = L10n.source(operation.Label)
end
-- The suburban operation norm follows the actual directed road distance.
data.Operations.Minibus = {
	Name = L10n.source("Text.179564e59927"),
	Label = L10n.source("Text.529215ae5a12"),
	CycleSeconds = 360,
	OperationsPerMinute = 1 / 6,
	BasePay = math.round(data.TargetPerMinute * (1 + data.PremiumPercent.Minibus / 100) * 6),
	MinimumSeconds = 40,
	MaxSpeed = 50 / 1.008,
	XP = 12,
}
local registry = require(game:GetService("ReplicatedStorage").Shared.world.CityRegistry).active()
if registry and registry.Minibus then
	local route =
		require(game:GetService("ReplicatedStorage").Shared.world.TransitRoutes).get("Minibus")
	local dwell = registry.Minibus.Stops[1].DwellSeconds
	for _, stop in registry.Minibus.Stops do
		dwell += stop.DwellSeconds
	end
	local seconds = math.ceil(route.Length / (40 / 1.008 * 0.65) + dwell + 20)
	data.Operations.Minibus = {
		Name = L10n.source("Text.179564e59927"),
		Label = L10n.source("Text.529215ae5a12"),
		CycleSeconds = seconds,
		OperationsPerMinute = 60 / seconds,
		BasePay = math.round(
			data.TargetPerMinute * (1 + data.PremiumPercent.Minibus / 100) * seconds / 60
		),
		MinimumSeconds = dwell,
		MaxSpeed = 50 / 1.008,
		XP = math.max(1, math.round(seconds / 60 * 2)),
	}
end
local function freeze(value: any)
	if type(value) == "table" then
		for _, child in value do
			freeze(child)
		end
		table.freeze(value)
	end
end
freeze(data)
return data
