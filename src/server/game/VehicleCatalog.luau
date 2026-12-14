--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Server prices/ownership rules. Clients receive a display snapshot only.
-- Body assets are original Blender models; this catalog changes no physics tuning.
local Prices = require(script.Parent.EconomyConfig).Cars
local Config = require(game:GetService("ReplicatedStorage").Shared.vehicle.VehicleConfig)
local Tuning = require(game:GetService("ReplicatedStorage").Shared.vehicle.CarTuning)

local entries = {
	{
		Id = "volna",
		Name = L10n.source("Text.2d60f583c35e"),
		Price = Prices.volna,
		Asset = "VolnaClassicBody",
		Class = L10n.source("Text.9db18d52e002"),
		SeatY = 0.35,
		Paint = Color3.fromRGB(85, 119, 106),
	},
	{
		Id = "yantar",
		Name = L10n.source("Text.533b88576c38"),
		Price = Prices.yantar,
		Asset = "YantarHatchBody",
		Class = L10n.source("Text.e16d7dee0ef6"),
		SeatY = 0.35,
		Paint = Color3.fromRGB(183, 125, 58),
	},
	{
		Id = "volna_sedan",
		Name = L10n.source("Text.07a8145ebc8c"),
		Price = Prices.volna_sedan,
		Asset = "VolnaSedanBody",
		Class = L10n.source("Text.924262f37d35"),
		SeatY = 0.35,
		Paint = Color3.fromRGB(89, 118, 142),
	},
	{
		Id = "bereg",
		Name = L10n.source("Text.41c758916cdd"),
		Price = Prices.bereg,
		Asset = "BeregWagonBody",
		Class = L10n.source("Text.5b39090eac57"),
		SeatY = 0.35,
		Paint = Color3.fromRGB(123, 136, 111),
	},
	{
		Id = "granit",
		Name = L10n.source("Text.112fbf193b0c"),
		Price = Prices.granit,
		Asset = "GranitCoupeBody",
		Class = L10n.source("Text.6188861f8581"),
		SeatY = 0.05,
		Paint = Color3.fromRGB(142, 83, 71),
	},
	{
		Id = "terek",
		Name = L10n.source("Text.47002f8cac1a"),
		Price = Prices.terek,
		Asset = "TerekCrossoverBody",
		Class = L10n.source("Text.10dff5927b70"),
		SeatY = 0.8,
		Paint = Color3.fromRGB(207, 200, 178),
	},
	{
		Id = "taiga",
		Name = L10n.source("Text.196180b0e272"),
		Price = Prices.taiga,
		Asset = "TaigaSUVBody",
		Class = L10n.source("Text.2101bbcdd249"),
		SeatY = 0.8,
		Paint = Color3.fromRGB(85, 106, 79),
	},
	{
		Id = "kurgan",
		Name = L10n.source("Text.c5a29e39c162"),
		Price = Prices.kurgan,
		Asset = "KurganVanBody",
		Class = L10n.source("Text.f671caad7f74"),
		SeatY = 0.8,
		Paint = Color3.fromRGB(180, 182, 170),
	},
	{
		Id = "ladoga",
		Name = L10n.source("Text.e3166ed653ba"),
		Price = Prices.ladoga,
		Asset = "LadogaExecutiveBody",
		Class = L10n.source("Text.0a3bd208f25c"),
		SeatY = 0.35,
		Paint = Color3.fromRGB(55, 65, 78),
	},
	{
		Id = "strizh",
		Name = L10n.source("Text.a7fbe2452449"),
		Price = Prices.strizh,
		Asset = "StrizhSportBody",
		Class = L10n.source("Text.90083a4acb85"),
		SeatY = -0.15,
		Paint = Color3.fromRGB(183, 107, 57),
	},
}
local capacities = { 45, 40, 55, 60, 50, 65, 70, 65, 75, 60 }
local consumption = { 9, 6.5, 8, 9, 10, 10.5, 13, 11, 12, 14 }
-- Body specification for the showroom, not physics tuning or measured performance.
local seats = { 5, 5, 5, 5, 4, 5, 5, 7, 5, 2 }
local topSpeeds = { 140, 155, 180, 175, 195, 185, 165, 160, 220, 250 }
local acceleration = { 18, 14, 11, 12, 9, 11.5, 15, 16, 8, 5.5 }
local palette = {
	Color3.fromRGB(89, 118, 142),
	Color3.fromRGB(146, 56, 69),
	Color3.fromRGB(183, 125, 58),
	Color3.fromRGB(207, 200, 178),
	Color3.fromRGB(55, 65, 78),
	Color3.fromRGB(43, 135, 151),
	Color3.fromRGB(95, 64, 99),
	Color3.fromRGB(118, 65, 62),
	Color3.fromRGB(105, 136, 98),
	Color3.fromRGB(188, 93, 63),
	Color3.fromRGB(231, 187, 81),
	Color3.fromRGB(242, 233, 212),
	Color3.fromRGB(34, 54, 56),
	Color3.fromRGB(77, 87, 126),
	Color3.fromRGB(206, 202, 182),
	Color3.fromRGB(159, 112, 55),
	Color3.fromRGB(112, 118, 114),
	Color3.fromRGB(255, 239, 213),
}
local byId = {}
for i, entry in entries do
	entry.TankLitres, entry.LitresPer100Km = capacities[i], consumption[i]
	entry.TopSpeedKmh, entry.Accel0to100, entry.Seats = topSpeeds[i], acceleration[i], seats[i]
	local tuned = Tuning.get(entry.Id)
	entry.GameSpeedLimitKmh = if tuned
		then tuned.SpeedKmh
		else math.round(Config.ForwardSpeed * 1.008)
	entry.AccelTargetKmh = if entry.GameSpeedLimitKmh < 100 then 60 else 100
	entry.AccelSeconds = entry.Accel0to100 * (if entry.AccelTargetKmh == 60 then 0.5 else 1)
	entry.Colors = { entry.Paint, table.unpack(palette) }
	table.freeze(entry.Colors)
	assert(not byId[entry.Id], "Duplicate catalog ID")
	byId[entry.Id] = table.freeze(entry)
end
-- Reward-only electric moped uses the existing courier chassis, never a shop podium.
byId.moped = table.freeze({
	Id = "moped",
	Name = L10n.source("Text.c6c08f32b375"),
	Price = 0,
	Asset = "DeliveryMopedBody",
	Class = L10n.source("Text.504f33a63849"),
	SeatY = 0,
	Paint = Color3.fromRGB(225, 139, 61),
	Colors = table.freeze({ Color3.fromRGB(225, 139, 61) }),
	TankLitres = 0,
	LitresPer100Km = 0,
	Seats = 1,
	TopSpeedKmh = 30,
	GameSpeedLimitKmh = 30,
	Electric = true,
	RewardOnly = true,
})

local Catalog = {}
function Catalog.get(id: any): any
	return if type(id) == "string" then byId[id] else nil
end
function Catalog.list(): { any }
	return entries
end
function Catalog.snapshot(owned: any): { any }
	local rows = {}
	local paintIds = require(script.Parent.Parent.world.AssetIds).PaintTextures
	local visible = table.clone(entries)
	if owned.moped then
		table.insert(visible, byId.moped)
	end
	for _, entry in visible do
		local textures = {}
		for _, c in entry.Colors do
			table.insert(
				textures,
				paintIds[string.format(
					"%d:%d:%d",
					math.round(c.R * 255),
					math.round(c.G * 255),
					math.round(c.B * 255)
				)]
			)
		end
		table.insert(rows, {
			Id = entry.Id,
			RewardOnly = entry.RewardOnly,
			Name = entry.Name,
			Price = entry.Price,
			Class = entry.Class,
			Owned = owned[entry.Id] == true,
			TopSpeedKmh = entry.TopSpeedKmh,
			Accel0to100 = entry.Accel0to100,
			AccelTargetKmh = entry.AccelTargetKmh,
			AccelSeconds = entry.AccelSeconds,
			GameSpeedLimitKmh = entry.GameSpeedLimitKmh,
			Seats = entry.Seats,
			TankLitres = entry.TankLitres,
			LitresPer100Km = entry.LitresPer100Km,
			Colors = entry.Colors,
			ColorTextures = textures,
		})
	end
	return rows
end
return table.freeze(Catalog)
