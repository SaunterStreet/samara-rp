--!strict
-- Each room points at objects in ServerStorage.Interiors cloned into Workspace by the server.
-- Match the fixture prefix before its serial number. Named service points have no serial.
local Profiles = {}
Profiles.Zones = {
	Center = { bed = "CityTraffic", reach = 380, gain = 0.79, details = { "CarPass", "CrowdWash" } },
	Residential = {
		bed = "YardBirds",
		reach = 300,
		gain = 0.74,
		details = { "PlaygroundBall", "DogBark", "EntrySlam" },
	},
	Private = {
		bed = "TreeWind",
		reach = 330,
		gain = 0.68,
		details = { "BirdCall", "DogBark", "Rooster" },
	},
	Industrial = {
		bed = "IndustryHum",
		reach = 320,
		gain = 0.62,
		details = { "MetalClank", "AirCompressor" },
	},
	River = { bed = "RiverWater", reach = 245, gain = 1.0, details = { "GullCall", "WindGust" } },
	Station = { bed = "StationHall", reach = 170, gain = 0.94, details = { "TrainDistant" } },
	Construction = {
		bed = "ConstructionSite",
		reach = 145,
		gain = 0.83,
		details = { "DrillBurst", "MetalClank" },
	},
	Market = {
		bed = "MarketMurmur",
		reach = 125,
		gain = 0.87,
		details = { "TillBeep", "FabricFlap", "CrowdWash" },
	},
}
-- Priority lets a compact market, a station square or a building site be heard within its larger district.
Profiles.Priority = {
	Center = 1,
	Residential = 1,
	Private = 1,
	Industrial = 1,
	River = 1.45,
	Station = 1.8,
	Construction = 1.9,
	Market = 2,
}
local function room(
	bed: string,
	fixture: string,
	gain: number,
	pitch: number,
	details: { { string } },
	window: string?
)
	return {
		bed = bed,
		fixture = fixture,
		gain = gain,
		pitch = pitch,
		details = details,
		window = window,
	}
end
local apartment =
	{ { "ClockTick", "Fixture_BedsideTable" }, { "DishClink", "Fixture_SinkCabinet" } }
Profiles.Rooms = {
	ApartmentKhrushchev = room(
		"FridgeHum",
		"Fixture_SinkCabinet",
		0.47,
		0.95,
		apartment,
		"YardBirds"
	),
	ApartmentPanel = room("FridgeHum", "Fixture_Range", 0.41, 0.99, apartment, "CityTraffic"),
	ApartmentModern = room("FridgeHum", "Fixture_SinkCabinet", 0.35, 1.07, apartment, "YardBirds"),
	Dormitory = room(
		"FridgeHum",
		"Fixture_Fridge",
		0.65,
		0.94,
		{ { "ClockTick", "Fixture_StudyDesk" }, { "DishClink", "Fixture_Fridge" } },
		"YardBirds"
	),
	Grocery = room(
		"FridgeHum",
		"Fixture_FridgeGlass",
		0.78,
		1.05,
		{ { "TillBeep", "Fixture_RegisterLCD" }, { "PaperShuffle", "Fixture_RegisterStand" } }
	),
	FuelShop = room(
		"VentFan",
		"TillApproach",
		0.55,
		0.97,
		{ { "TillBeep", "TillApproach" }, { "CoffeeSteam", "Fixture_CoffeeMachine" } }
	),
	PhoneShop = room(
		"RoomTone",
		"Fixture_DisplayCase",
		0.45,
		1.11,
		{ { "TillBeep", "Fixture_TillLCD" }, { "PaperShuffle", "PhoneShop" } }
	),
	Cafe = room(
		"OvenHum",
		"Fixture_EspressoMachine",
		0.58,
		0.98,
		{ { "CoffeeSteam", "Fixture_EspressoMachine" }, { "DishClink", "Fixture_TeaTray" } }
	),
	Pizzeria = room(
		"OvenHum",
		"Fixture_PizzaOven",
		0.73,
		0.88,
		{ { "DishClink", "Fixture_CashDesk" }, { "PrinterFeed", "Fixture_ReceiptPrinter" } }
	),
	Bank = room(
		"RoomTone",
		"SignFace_QueueBoard",
		0.57,
		0.93,
		{ { "PrinterFeed", "BankOperator" }, { "TillBeep", "ATM" } }
	),
	PostOffice = room(
		"RoomTone",
		"Registry",
		0.59,
		0.95,
		{ { "PaperShuffle", "Fixture_SortingTable" }, { "PrinterFeed", "Registry" } }
	),
	Clinic = room("RoomTone", "Fixture_ReceptionGlass", 0.37, 1.08, {
		{ "ClinicChime", "Fixture_ReceptionGlass" },
		{ "PaperShuffle", "Fixture_ReceptionGlass" },
	}),
	Police = room(
		"RoomTone",
		"Fixture_DutyDesk",
		0.44,
		0.91,
		{ { "PrinterFeed", "Fixture_DutyDesk" }, { "PaperShuffle", "Fixture_DutyDesk" } }
	),
	Station = room(
		"StationHall",
		"SignFace_Departures",
		0.78,
		1,
		{ { "TrainDistant", "Fixture_TicketFrame" }, { "PaperShuffle", "Passport" } }
	),
	Mechanic = room(
		"IndustryHum",
		"Repair",
		0.59,
		0.89,
		{ { "AirCompressor", "Diagnostic" }, { "MetalClank", "Parts" } }
	),
	Workshop = room(
		"IndustryHum",
		"Fixture_Lathe",
		0.75,
		1.04,
		{ { "MetalClank", "Fixture_BenchVise" }, { "AirCompressor", "Dispatch" } }
	),
	Detention = room("ElectricHum", "WallLight", 0.28, 0.87, {}),
	CityHall = room(
		"RoomTone",
		"Fixture_ClerkDesk",
		0.50,
		1.02,
		{ { "PaperShuffle", "WritingArea" }, { "PrinterFeed", "Fixture_PetitionsDesk" } }
	),
	Dealer = room(
		"VentFan",
		"Dealer",
		0.46,
		1.12,
		{ { "PaperShuffle", "Fixture_ConsultantDeskLCD" } }
	),
	DispatchOffice = room(
		"VentFan",
		"Fixture_OperatorDesk",
		0.51,
		0.92,
		{ { "PrinterFeed", "Fixture_OperatorDesk" }, { "PaperShuffle", "WindowApproach" } }
	),
	DrivingSchool = room(
		"RoomTone",
		"Fixture_TrainingDesk",
		0.50,
		1.05,
		{ { "PaperShuffle", "School" }, { "ClockTick", "Fixture_TrainingDesk" } }
	),
	FreightOffice = room(
		"RoomTone",
		"Fixture_WaybillDesk",
		0.60,
		0.86,
		{ { "PaperShuffle", "SortingAisle" }, { "PrinterFeed", "Fixture_WaybillDesk" } }
	),
	YardOffice = room(
		"VentFan",
		"ForemanApproach",
		0.56,
		0.88,
		{ { "MetalClank", "ChangingArea" }, { "PaperShuffle", "ForemanApproach" } }
	),
}
Profiles.ShopDoors = {
	Grocery = true,
	Pizzeria = true,
	PhoneShop = true,
	FuelShop = true,
	Cafe = true,
	Dealer = true,
}
return table.freeze(Profiles)
