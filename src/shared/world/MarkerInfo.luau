--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Info = {}
local fixed = {
	Passport = { "Book", L10n.text("Text.687b7210111e") },
	Bank = { "Bank", L10n.text("Text.dee7345cd41d") },
	PhoneShop = { "Phone", L10n.text("Text.8c58c2ad6a4c") },
	Depot = { "Briefcase", L10n.text("Text.db626c7c5605") },
	Factory = { "Briefcase", L10n.text("Text.375a930de738") },
	School = { "Book", L10n.text("Text.2a471af47c12") },
	Dealer = { "Car", L10n.text("Text.56097a08aa93") },
	Garage = { "Car", L10n.text("Text.a88c6329bce0") },
	Taxi = { "Briefcase", L10n.text("Text.d9368186be17") },
	FactoryStation = { "Briefcase", L10n.text("Text.73e901c0b590") },
	EnterDriver = { "Car", L10n.text("Text.503e9a717479") },
	OpenOccupations = { "Briefcase", L10n.text("Text.e0cd22932fe3") },
	CarCourier = { "Briefcase", L10n.text("Text.6e6be42c9d97") },
	Sanitation = { "Briefcase", L10n.text("Text.8de278a534da") },
	Bus = { "Briefcase", L10n.text("Text.7210c3bccbad") },
	Tram = { "Briefcase", L10n.text("Text.0f3896cbf7b0") },
	Trolley = { "Briefcase", L10n.text("Text.4945dacba4c7") },
}
function Info.describe(prompt: ProximityPrompt): (string, string)
	local icon, title = prompt:GetAttribute("MarkerIcon"), prompt:GetAttribute("MarkerTitle")
	if type(icon) == "string" and type(title) == "string" then
		return icon, title
	end
	if
		prompt.Name == "TransportWork"
		or prompt.Name == "OpenOccupations"
		or prompt.Name == "FactoryStation"
	then
		return "Briefcase",
			if prompt.ObjectText ~= "" then prompt.ObjectText else L10n.text("Text.e0cd22932fe3")
	end
	if
		prompt.Name == "EnterServiceDriver"
		or prompt.Name == "EnterServicePassenger"
		or prompt.Name:match("^BoardNPC")
	then
		return "Car",
			if prompt.ObjectText ~= "" then prompt.ObjectText else L10n.text("Text.20f9adf72966")
	end
	if prompt.Name == "EnterDriver" then
		local model = prompt.Parent and prompt.Parent.Parent
		if model and model:GetAttribute("CatalogId") == "moped" then
			return "Courier",
				if prompt.ObjectText ~= "" then prompt.ObjectText else prompt.ActionText
		end
	end
	local entry = fixed[prompt.Name]
	if entry then
		return entry[1], entry[2]
	end
	if prompt.Parent and string.sub(prompt.Parent.Name, 1, 9) == "Delivery_" then
		return "Briefcase", L10n.text("Text.a746d4e94436")
	end
	return "Pin", if prompt.ObjectText ~= "" then prompt.ObjectText else prompt.ActionText
end
function Info.position(prompt: ProximityPrompt): Vector3?
	local p = prompt.Parent
	if p and p:IsA("BasePart") then
		return p.Position
	end
	if p and p:IsA("Attachment") then
		return p.WorldPosition
	end
	return nil
end
return Info
