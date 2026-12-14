--!strict
local byAction = {
	OpenDepot = "Courier",
	JobStart = "Courier",
	WorkVehicle = "Courier",
	TakeOrder = "Courier",
	Deliver = "Courier",
	OpenFactory = "Factory",
	FactoryStart = "Factory",
	FactoryTask = "Factory",
	FactoryStep = "Factory",
	OpenGarage = "Garage",
	CallPersonal = "Garage",
	SpawnPersonal = "Garage",
	TowPersonal = "Impound",
	CollectPersonal = "Impound",
	OpenImpound = "Impound",
	OpenDealer = "Dealer",
	InspectCar = "Dealer",
	BuyCar = "Dealer",
	QuotePurchase = "Dealer",
	ConfirmPurchase = "Dealer",
	TestDriveStart = "Dealer",
	OpenFuel = "Fuel",
	RefuelStart = "Fuel",
	OpenTaxi = "Taxi",
	PhoneTaxi = "Taxi",
	TaxiStart = "Taxi",
	TaxiRequest = "Taxi",
	OpenSchool = "School",
	TheoryStart = "School",
	PracticeStart = "School",
	OpenBank = "Bank",
	OpenPassport = "Passport",
	OpenPhoneShop = "PhoneShop",
	CivicBuyPhone = "PhoneShop",
	CivicBuyCase = "PhoneShop",
	CivicTakePhoto = "Passport",
}
local Actions = {}
function Actions.feature(action: string, payload: any): string?
	if action == "JobStart" and type(payload) == "string" then
		return ({ construction = "Construction", postal = "Postal", mechanic = "Mechanic" })[payload]
	end
	if action:match("^CivicBank") then
		return "Bank"
	end
	if action:match("^CivicPassport") then
		return "Passport"
	end
	return (byAction :: { [string]: string })[action]
end
return Actions
