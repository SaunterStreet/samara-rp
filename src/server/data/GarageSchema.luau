--!strict
-- Additive v4 migration. Existing ownership/balance/XP are never reset.
local Catalog = require(script.Parent.Parent.game.VehicleCatalog)
local Finish = require(game.ReplicatedStorage.Shared.vehicle.CarFinish)
local Garage = {}
local function integer(n: any, low: number, high: number): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n >= low and n <= high
end
function Garage.valid(data: any): boolean
	local g = data.Garage
	if g == nil then
		return true
	end
	if
		type(g) ~= "table"
		or (g.ResidentSeen ~= nil and type(g.ResidentSeen) ~= "boolean")
		or g.Version ~= 1
		or type(g.Cars) ~= "table"
		or type(g.FuelCouponUsed) ~= "boolean"
	then
		return false
	end
	for id, car in g.Cars do
		local entry = Catalog.get(id)
		if
			not entry
			or type(car) ~= "table"
			or (car.PurchaseSeen ~= nil and type(car.PurchaseSeen) ~= "boolean")
			or (car.Impounded ~= nil and type(car.Impounded) ~= "boolean")
			or (car.NeedsRecovery ~= nil and type(car.NeedsRecovery) ~= "boolean")
			or (car.TowSerial ~= nil and not integer(car.TowSerial, 0, 1e9))
			or (car.Impounded == true and not integer(car.TowSerial, 1, 1e9))
			or not data.Owned[id]
			or (car.Looks ~= nil and not Finish.valid(car.Looks))
			or not integer(car.Color, 1, #entry.Colors)
			or not integer(car.Fuel, 0, entry.TankLitres * 1000)
			or not integer(car.Burned, 0, 1e9)
		then
			return false
		end
	end
	return true
end
function Garage.migrate(data: any)
	data.Garage = data.Garage
		or {
			Version = 1,
			Cars = {},
			FuelCouponUsed = false,
			ResidentSeen = data.Quests.Story and data.Quests.Story.Done.Fuel == true,
		}
	for id in data.Owned do
		local entry = Catalog.get(id)
		if entry and not data.Garage.Cars[id] then
			data.Garage.Cars[id] = { Color = 1, Fuel = entry.TankLitres * 1000, Burned = 0 }
		end
	end
end
return Garage
