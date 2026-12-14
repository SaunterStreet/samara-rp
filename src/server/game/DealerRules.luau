--!strict
-- Pure transactions; physical eligibility is checked by DealerService.
local Catalog = require(script.Parent.VehicleCatalog)
local Economy = require(script.Parent.EconomyConfig)
local Garage = require(script.Parent.Parent.data.GarageSchema)
local Civic = require(script.Parent.CivicProgression)
local Rules = {}
function Rules.color(entry: any, id: any): boolean
	return type(id) == "number" and id % 1 == 0 and entry.Colors[id] ~= nil
end
function Rules.buy(data: any, id: string, color: number): (boolean, string)
	if data.RoadOrder and data.RoadOrder.PurchaseHold then
		return false, "PurchaseHold"
	end
	local entry = Catalog.get(id)
	if not entry or entry.RewardOnly or not Rules.color(entry, color) then
		return false, "InvalidRequest"
	end
	Garage.migrate(data)
	if data.Owned[id] then
		return false, "AlreadyOwned"
	end
	if data.Balance < entry.Price then
		return false, "NotEnoughMoney"
	end
	data.Balance -= entry.Price
	data.Owned[id] = true
	data.SelectedCar = id
	data.Garage.Cars[id] = {
		Color = color,
		Fuel = math.floor(entry.TankLitres * 1000 / 4),
		Burned = 0,
		PurchaseSeen = data.Quests.Story.Done.Bought ~= true,
	}
	if not data.LicenseB then
		data.Quests.Story.Skipped.LicenseB = nil
	end
	Civic.event(data, "Bought")
	return true, "Bought"
end
function Rules.burn(data: any, id: string, target: number): (boolean, string)
	Garage.migrate(data)
	local car = data.Garage.Cars[id]
	if not car or target % 1 ~= 0 or target < 0 or target > 1e9 then
		return false, "InvalidFuel"
	end
	local delta = math.max(0, target - car.Burned)
	car.Fuel = math.max(0, car.Fuel - delta)
	car.Burned = math.max(car.Burned, target)
	return true, "FuelSaved"
end
function Rules.quote(data: any, id: string, requested: any): any
	local entry = Catalog.get(id)
	local car = data.Garage and data.Garage.Cars[id]
	if not entry or entry.Electric or not car then
		return nil
	end
	local full = requested == "Full"
	if
		not full
		and (
			type(requested) ~= "number"
			or requested % 1 ~= 0
			or requested < 1
			or requested > entry.TankLitres
		)
	then
		return nil
	end
	local amount = math.min(
		entry.TankLitres * 1000 - car.Fuel,
		if full then entry.TankLitres * 1000 else requested * 1000
	)
	local coupon = full and not data.Garage.FuelCouponUsed
	return {
		Id = id,
		Requested = requested,
		Amount = amount,
		Full = full,
		Coupon = coupon,
		Price = if coupon then 0 else math.ceil(amount * Economy.FuelPricePerLitre / 1000),
	}
end
function Rules.refuel(data: any, quote: any): (boolean, string)
	local fresh = Rules.quote(data, quote.Id, quote.Requested)
	if
		not fresh
		or fresh.Amount ~= quote.Amount
		or fresh.Coupon ~= quote.Coupon
		or fresh.Price ~= quote.Price
	then
		return false, "FuelQuoteChanged"
	end
	if data.Balance < quote.Price then
		return false, "NotEnoughMoney"
	end
	local car = data.Garage.Cars[quote.Id]
	data.Balance -= quote.Price
	car.Fuel += quote.Amount
	if quote.Coupon then
		data.Garage.FuelCouponUsed = true
	end
	if quote.Full and car.Fuel == Catalog.get(quote.Id).TankLitres * 1000 then
		Civic.event(data, "Refueled")
	end
	return true, "Refueled"
end
function Rules.inside(position: Vector3, low: Vector2, high: Vector2): boolean
	return position.X >= low.X
		and position.X <= high.X
		and position.Z >= low.Y
		and position.Z <= high.Y
		and position.Y > -10
		and position.Y < 30
end
return table.freeze(Rules)
