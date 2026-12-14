--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Career = require(script.Parent.CareerRules)

return table.freeze({
	StartingBalance = Career.StartingBalance,
	CarPrice = Career.FirstCarPrice,
	Salary = require(script.Parent.EconomyConfig).Operations.Courier.BasePay,
	SortingSalary = require(script.Parent.EconomyConfig).Operations.FactorySort.BasePay,
	PackingSalary = require(script.Parent.EconomyConfig).Operations.FactoryPack.BasePay,
	CarId = "volna",
	CarName = L10n.source("Text.d722d8b1792a"),
	StoreName = "SamaraProfiles_v1",
	LeaseSeconds = 120,
	SaveInterval = 30,
	OperationLimit = 128,
	RequestRate = 3,
	RequestBurst = 8,
	DeliveryDistance = 12,
	VehicleDeliveryDistance = 42,
	MinimumDeliverySeconds = 18,
})
