--!strict
-- Attributes are read from authored Parts. This module also runs in the Luau CLI.
local Schema = {}
Schema.Types = {
	Spawn = {},
	Desk = { "Id" },
	Station = { "Job", "Id" },
	Address = { "Job", "Id" },
	Parking = { "Kind", "Id" },
	Waypoint = { "Route", "Order" },
	Stop = { "Route", "Order", "Label" },
	PedestrianZone = { "Id" },
	MapLabel = { "Id", "Label" },
	Streetlight = { "Id" },
	GarageWorkshop = { "Id" },
	HomeGarage = { "HomeId" },
	Celebrations = {},
}
Schema.Desks = {
	"Passport",
	"Bank",
	"PhoneShop",
	"Housing",
	"Depot",
	"CourierLoading",
	"Factory",
	"Dealer",
	"Garage",
	"School",
	"Taxi",
	"Construction",
	"Postal",
	"Mechanic",
	"CarCourier",
	"Sanitation",
	"Bus",
	"Minibus",
	"Tram",
	"Trolley",
	"Fuel",
	"Impound",
}
Schema.Rooms = {
	Station = { "Passport" },
	Bank = { "Bank" },
	PhoneShop = { "PhoneShop" },
	Dormitory = { "Housing" },
	Pizzeria = { "Depot", "CourierLoading" },
	Workshop = { "Factory" },
	Dealer = { "Dealer" },
	Mechanic = { "Mechanic" },
	PostOffice = { "Postal" },
	DrivingSchool = { "School" },
	ApartmentKhrushchev = {},
	ApartmentPanel = {},
	ApartmentModern = {},
	Grocery = {},
	Cafe = {},
	Police = {},
	Clinic = {},
	DispatchOffice = {},
	YardOffice = {},
	CityHall = {},
	FuelShop = {},
	FreightOffice = {},
}
Schema.RoomStations = {
	Workshop = { Job = "Factory", Ids = { "SortA", "SortB", "Blank", "Fold", "Seal", "Dispatch" } },
	Mechanic = { Job = "Mechanic", Ids = { "Diagnostic", "Parts", "Repair" } },
	PostOffice = { Job = "Postal", Ids = { "Sorting", "Registry" } },
	Dealer = { Job = "Dealer", Ids = { "volna", "yantar" } },
}
Schema.Stations = {
	Factory = { "SortA", "SortB", "Blank", "Fold", "Seal", "Dispatch" },
	Construction = { "Materials", "Assembly", "Inspection" },
	Postal = { "Sorting", "Registry" },
	Mechanic = { "Diagnostic", "Parts", "Repair" },
	Dealer = {},
	School = {},
}
Schema.AddressJobs = { "Depot", "DepotIntro", "Postal", "CarCourier", "Sanitation", "Taxi" }
Schema.Parking = {
	"Work",
	"Personal",
	"Impound",
	"Training",
	"Taxi",
	"CarCourier",
	"Sanitation",
	"Bus",
	"Minibus",
	"Tram",
	"Trolley",
	"Dealer",
}
Schema.Routes = { "Bus", "Minibus", "Tram", "Trolley", "School" }
-- Counts use the same keys as the validator. An invalid route never contributes stops.
local requirements: { [string]: { [string]: number } } = {
	Spawn = { Spawn = 1 },
	Courier = {
		["Desk/Depot"] = 1,
		["Desk/CourierLoading"] = 1,
		["Address/Depot"] = 1,
		["Parking/Work"] = 1,
	},
	Passport = { ["Desk/Passport"] = 1 },
	Bank = { ["Desk/Bank"] = 1 },
	PhoneShop = { ["Desk/PhoneShop"] = 1 },
	Housing = { ["Desk/Housing"] = 1 },
	Garage = { ["Desk/Garage"] = 1, ["Parking/Personal"] = 1 },
	Impound = { ["Desk/Impound"] = 1, ["Parking/Impound"] = 1 },
	Dealer = { ["Desk/Dealer"] = 1, ["Station/Dealer"] = 1, ["Parking/Dealer"] = 1 },
	Fuel = { ["Desk/Fuel"] = 1 },
	School = { ["Desk/School"] = 1, ["Waypoint/School"] = 6, ["Parking/Training"] = 1 },
	Taxi = { ["Desk/Taxi"] = 1, ["Address/Taxi"] = 2, ["Parking/Taxi"] = 1 },
	Pedestrians = { PedestrianZone = 1 },
	Map = { MapLabel = 1 },
	Lighting = { Streetlight = 1 },
}
for _, job in { "Factory", "Construction", "Postal", "Mechanic" } do
	local rules = { ["Desk/" .. job] = 1 }
	for _, id in (Schema.Stations :: any)[job] do
		rules["Station/" .. job .. "/" .. id] = 1
	end
	if job == "Postal" then
		rules["Address/Postal"] = 3
	end
	requirements[job] = rules
end
for _, job in { "CarCourier", "Sanitation" } do
	requirements[job] = { ["Desk/" .. job] = 1, ["Address/" .. job] = 3, ["Parking/" .. job] = 1 }
end
for _, route in { "Bus", "Minibus", "Tram", "Trolley" } do
	requirements[route] = {
		["Desk/" .. route] = 1,
		["Waypoint/" .. route] = 2,
		["Stop/" .. route] = 2,
		["Parking/" .. route] = 1,
	}
end
Schema.Requirements = requirements
return Schema
