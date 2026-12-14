--!strict
local Finish = if game
	then require(game.ReplicatedStorage.Shared.vehicle.CarFinish)
	else require("../../shared/vehicle/CarFinish")
local Household = if game
	then require(script.Parent.HouseholdRules)
	else require("./HouseholdRules")
local Rules = { PlatePrice = 700 }
function Rules.ownsGarage(data: any, plot: any, owner: any, visitor: number, now: number): boolean
	local home = data and data.Household and data.Household.Home
	return owner == visitor
		and type(plot) == "string"
		and plot ~= ""
		and home ~= nil
		and home.Tier == "House"
		and home.PlotId == plot
		and Household.active(home, now)
end
function Rules.change(
	data: any,
	id: string,
	field: string,
	value: number,
	colors: number
): (boolean, string)
	local car = data.Garage.Cars[id]
	if not car or not data.Owned[id] or id == "moped" then
		return false, "InvalidRequest"
	end
	local max = ({
		Color = colors,
		Rim = Finish.RimCount,
		Coat = 2,
		Tint = 3,
		Plate = #Finish.Plates,
		Sticker = #Finish.Stickers,
	})[field]
	if not max or type(value) ~= "number" or value % 1 ~= 0 or value < 1 or value > max then
		return false, "InvalidRequest"
	end
	if
		field == "Sticker"
		and value > 1
		and (not data.PostGift or not data.PostGift.Received[Finish.Stickers[value]])
	then
		return false, "InvalidRequest"
	end
	local looks = car.Looks or table.clone(Finish.Default)
	if field == "Plate" and value ~= 1 and value ~= looks.Plate then
		if data.Balance < Rules.PlatePrice then
			return false, "NotEnoughMoney"
		end
		data.Balance -= Rules.PlatePrice
	end
	if field == "Color" then
		car.Color = value
	else
		looks[field] = value
	end
	car.Looks = looks
	return true, "Saved"
end
return Rules
