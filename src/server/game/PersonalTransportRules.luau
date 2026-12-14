--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Config = require(script.Parent.PersonalTransportConfig)
local Rules = {}
function Rules.tow(data: any, id: string, serial: number): (boolean, string)
	local car = data.Garage.Cars[id]
	if not data.Owned[id] or not car then
		return false, "NotOwned"
	end
	local last = car.TowSerial or 0
	if serial == last and last > 0 then
		return true, "AlreadyTowed"
	end
	if car.Impounded or serial ~= last + 1 then
		return false, "QuoteChanged"
	end
	if data.Balance < Config.TowPrice then
		return false, L10n.source("Text.a4a71dde3dfd")
	end
	data.Balance -= Config.TowPrice
	car.TowSerial, car.Impounded, car.NeedsRecovery = serial, true, nil
	return true, L10n.source("Text.f8e0318b3ade")
end
function Rules.collect(data: any, id: string, serial: number): (boolean, string)
	local car = data.Garage.Cars[id]
	if not data.Owned[id] or not car or (car.TowSerial or 0) ~= serial then
		return false, "QuoteChanged"
	end
	car.Impounded = false
	car.NeedsRecovery = nil
	return true, L10n.source("Text.7f43d13b7c35")
end
return Rules
