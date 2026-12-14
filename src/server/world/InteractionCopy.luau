--!strict
local Text = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local copy = {
	Passport = { "PX.Prompt.PassportVerb", "Text.687b7210111e" },
	Bank = { "PX.Prompt.BankVerb", "PX.Prompt.BankObject" },
	PhoneShop = { "Text.49bd748fb0cf", "PX.Prompt.PhoneShopObject" },
	Depot = { "Text.4e1639b0846b", "PX.Prompt.DepotObject" },
	CourierLoading = { "Text.e43d9903843f", "PX.Prompt.CourierLoadingObject" },
	Factory = { "PX.Prompt.FactoryVerb", "PX.Prompt.FactoryObject" },
	School = { "PX.Prompt.SchoolVerb", "PX.Prompt.SchoolObject" },
	Dealer = { "PX.Prompt.DealerVerb", "PX.Prompt.DealerObject" },
	BankOperator = { "PX.Prompt.BankOperatorVerb", "PX.Prompt.BankOperatorObject" },
	ATM = { "PX.Prompt.ATMVerb", "Text.04973c471dd5" },
	DisplayCar = { "PX.Prompt.DisplayCarVerb", "Text.56097a08aa93" },
	Rest = { "Text.5f07c5591322", "PX.Home.Item.Bed" },
	Housing = { "PX.Prompt.HousingVerb", "Text.dfda2e41787e" },
	Garage = { "PX.Prompt.GarageVerb", "PX.Prompt.GarageObject" },
	Impound = { "PX.Prompt.ImpoundVerb", "Text.e44fb21dc0d2" },
	Fuel = { "PX.Prompt.FuelVerb", "PX.Prompt.FuelObject" },
	Taxi = { "PX.Prompt.TaxiVerb", "PX.Prompt.TaxiObject" },
	Bus = { "PX.Prompt.BusVerb", "PX.Prompt.BusObject" },
	Minibus = { "PX.Prompt.MinibusVerb", "Text.197f86ff5d6e" },
	Trolley = { "PX.Prompt.TrolleyVerb", "PX.Prompt.TrolleyObject" },
	Tram = { "PX.Prompt.TramVerb", "PX.Prompt.TramObject" },
	CarCourier = { "PX.Prompt.CarCourierVerb", "PX.Prompt.CarCourierObject" },
	Sanitation = { "PX.Prompt.SanitationVerb", "PX.Prompt.SanitationObject" },
	Postal = { "PX.Prompt.PostalVerb", "PX.Prompt.PostalObject" },
	Mechanic = { "PX.Prompt.MechanicVerb", "PX.Prompt.MechanicObject" },
	Construction = { "PX.Prompt.ConstructionVerb", "PX.Prompt.ConstructionObject" },
}
local InteractionCopy = {}
function InteractionCopy.apply(p: ProximityPrompt)
	local pair = copy[p.Name]
	if pair then
		p.ActionText = Text.source(pair[1])
		if p.ObjectText == "" then
			p.ObjectText = Text.source(pair[2])
		end
	elseif p:GetAttribute("CourierDelivery") then
		p.ActionText = Text.source("PX.DeliverParcel")
	elseif p.ObjectText == "" then
		local parent = p.Parent
		local caption = parent
			and (parent:GetAttribute("Label") or parent:GetAttribute("DisplayName"))
		local _, description = require(game.ReplicatedStorage.Shared.world.MarkerInfo).describe(p)
		p.ObjectText = if type(caption) == "string" and caption ~= ""
			then caption
			elseif description ~= p.ActionText and description ~= "" then description
			else Text.source("PX.CityService")
	end
end
function InteractionCopy.start()
	for _, p in workspace:QueryDescendants("ProximityPrompt") do
		InteractionCopy.apply(p)
	end
	workspace.DescendantAdded:Connect(function(p)
		if p:IsA("ProximityPrompt") then
			task.defer(function()
				if p.Parent then
					InteractionCopy.apply(p)
				end
			end)
		end
	end)
end
return InteractionCopy
