--!strict
local Rules = require("../../src/server/game/CarFinishRules")
local Finish = require("../../src/shared/vehicle/CarFinish")
local state = {
	Owned = { volna = true },
	Garage = { Cars = { volna = { Color = 3, Fuel = 47000, Burned = 924 } } },
	Balance = 900,
}
local function set(field, value)
	return Rules.change(state, "volna", field, value, 15)
end
assert(not Rules.change(state, "unknown", "Color", 2, 15))
assert(not set("Plate", 9))
assert(not set("Tint", 2.5))
assert(set("Plate", 2) and state.Balance == 200)
assert(set("Plate", 2) and state.Balance == 200)
assert(not set("Plate", 3) and state.Balance == 200)
assert(set("Tint", 3) and set("Rim", 2) and set("Color", 14))
local car = state.Garage.Cars.volna
assert(car.Fuel == 47000 and car.Burned == 924 and car.Color == 14)
assert(Finish.valid(car.Looks) and not Finish.valid({ Rim = 6, Tint = 2, Plate = 1 }))
assert(Finish.plate("volna", 542, 1) == Finish.plate("volna", 542, 1))
assert(Finish.plate("volna", 542, 2):match("63$"))
assert(Finish.valid({ Rim = 3, Tint = 1, Plate = 1 })) -- retained legacy finish
assert(not set("Coat", 3) and not Finish.valid({ Rim = 1, Tint = 1, Plate = 1, Coat = 7 }))
assert(set("Coat", 2) and car.Looks.Coat == 2)
for rim = 1, Finish.RimCount do
	assert(set("Rim", rim) and car.Looks.Rim == rim)
end
assert(set("Coat", 1) and state.Balance == 200 and car.Fuel == 47000)
local home = { Tenure = "Rented", Tier = "House", PlotId = "Birch", Expires = 200 }
local profile = { Household = { Home = home } }
assert(
	Rules.ownsGarage(profile, "Birch", 81, 81, 199)
		and not Rules.ownsGarage(profile, "Birch", 81, 81, 200)
)
assert(
	not Rules.ownsGarage(profile, "Other", 81, 81, 100)
		and not Rules.ownsGarage({}, nil, 81, 81, 100)
)
assert(not Rules.ownsGarage(profile, "Birch", 82, 81, 100)) -- same preferred plot, different owner
assert(not Rules.ownsGarage(profile, "Birch", nil, 81, 100))
home.Tenure = "Owned"
assert(Rules.ownsGarage(profile, "Birch", 81, 81, 300))
home.Tier = "Panel"
assert(not Rules.ownsGarage(profile, "Birch", 81, 81, 100))
print("PASS existing garage cars, finish choices and region-63 vanity charges")
