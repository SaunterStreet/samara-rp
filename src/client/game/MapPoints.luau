--!strict

-- Public locations, shared by the radar and city map.
local World = game.ReplicatedStorage.Shared.world
local Layout = require(World.ProductionLayout)
local Parking = require(World.PersonalParking)
local icons = {
	School = "School",
	Dealer = "Dealer",
	Fuel = "Fuel",
	Impound = "Impound",
	Passport = "Passport",
	Bank = "Bank",
	PhoneShop = "Phone",
	Depot = "Courier",
	Factory = "Factory",
	Taxi = "Taxi",
	Bus = "Bus",
	Trolley = "Trolley",
	Tram = "Tram",
	Minibus = "Minibus",
	Pizzeria = "Courier",
	Workshop = "Factory",
	Station = "Station",
	Clinic = "Clinic",
	Police = "Police",
	CityHall = "CityHall",
	-- Homes share the house picture; the quest figure stays unique to the current goal.
	Dormitory = "Home",
	ApartmentKhrushchev = "Home",
	ApartmentPanel = "Home",
	ApartmentModern = "Home",
}
local services = {
	Fuel = true,
	Garage = true,
	Impound = true,
	DrivingSchool = true,
	School = true,
	Dealer = true,
}
local shops = { Cafe = true, Grocery = true, PhoneShop = true, Clothing = true }
local work = {
	Depot = "Courier",
	Factory = "Factory",
	Postal = "Post",
	["Pizzeria"] = "Courier",
	Workshop = "Factory",
	Mechanic = "Mechanic",
	PostOffice = "Post",
	FreightOffice = "CarCourier",
	Construction = "Construction",
	CarCourier = "CarCourier",
	Sanitation = "Sanitation",
	Taxi = "Taxi",
	Bus = "Bus",
	Tram = "Tram",
	Minibus = "Minibus",
	Trolley = "Trolley",
}
local Points = {}
function Points.list(): { any }
	local registry = require(World.CityRegistry).active()
	if registry and registry.Manual then
		local rows = {}
		local seen = {}
		for _, p in registry.MapPoints do
			if p.Kind == "Desk" then
				seen[p.Place] = true
			end
		end
		for _, point in registry.MapPoints do
			-- An exterior door retains its own position. A map label already represented
			-- by a real desk would otherwise leak back in when its layer was turned off.
			if point.Kind == "MapLabel" and seen[point.Place] then
				continue
			end
			-- Every apartment house has a playable door now: hundreds of identical house
			-- pins would bury the places a child is looking for. Your own home has its own pin.
			if string.match(tostring(point.Place), "^Apartment") then
				continue
			end
			local p = table.clone(point)
			p.Icon = work[p.Place]
				or icons[p.Place]
				or (
					if shops[p.Place] then "Shop" elseif p.Kind == "MapLabel" then "City" else p.Icon
				)
			p.Category = if work[p.Place]
				then "Work"
				elseif shops[p.Place] then "Shop"
				elseif services[p.Place] or p.Kind == "Stop" then "Car"
				else "City"
			table.insert(rows, p)
		end
		return rows
	end
	if registry then
		local rows = {}

		for id, place in registry.Places do
			if id ~= "RailStation" and id ~= "Station" then
				table.insert(rows, {
					Id = id,
					Icon = icons[id] or "Work",
					Category = if registry.JobHubs[id] or id == "Depot"
						then "Work"
						elseif id == "PhoneShop" then "Shop"
						elseif
							id == "School"
							or id == "Dealer"
							or id == "Fuel"
							or id == "Impound"
						then "Car"
						else "City",
					Position = place.Entry,
				})
			end
		end
		return rows
	end
	local rows = {
		{
			Id = "School",
			Icon = "School",
			Category = "Car",
			Position = Vector3.new(435, 1, 390),
		},
		{
			Id = "Dealer",
			Icon = "Dealer",
			Category = "Car",
			Position = Vector3.new(195, 1, 105),
		},
		{
			Id = "Fuel",
			Icon = "Fuel",
			Category = "Car",
			Position = Vector3.new(270, 1, 111),
		},
		{
			Id = "Impound",
			Icon = "Impound",
			Category = "Car",
			Position = Parking.Impound,
		},
	}
	for id, hub in Layout.CivicHubs do
		table.insert(rows, {
			Id = id,
			Icon = if id == "PhoneShop" then "Phone" else id,
			Category = if id == "PhoneShop" then "Shop" else "City",
			Position = Vector3.new(table.unpack(hub.Position)),
		})
	end
	local jobIcons = {
		MopedCourier = "Courier",
		Factory = "Factory",
		Taxi = "Taxi",
		Bus = "Bus",
		Trolley = "Trolley",
		Tram = "Tram",
		CarCourier = "Courier",
	}
	for id, hub in Layout.JobHubs do
		table.insert(rows, {
			Id = id,
			Icon = jobIcons[id] or "Work",
			Category = "Work",
			Position = Vector3.new(table.unpack(hub.Position)),
		})
	end
	return rows
end
return Points
