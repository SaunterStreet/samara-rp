--!strict
local Text = require(script.Parent.Text)
local L: any = {
	TramStop = Text.source("Text.ec142df9ea47"),
	TramFinal = Text.source("Text.327bb50a95b4"),
	TramAlignDoors = Text.source("Text.ebb1fce629d2"),
	TramRate = Text.source("Text.0f551994c169"),
	Desk = Text.source("Text.9c3bc7dfaff9"),
	Address = Text.source("Text.484b42ed04e8"),
	Parking = Text.source("Text.25767f157c4c"),
	Waypoint = Text.source("Text.237ac85923b5"),
	Stop = Text.source("Text.4652a5b90a57"),
	Station = Text.source("Text.4b8c8b4b8059"),
	Spawn = Text.source("Text.d683560ddfea"),
	Streetlight = Text.source("Text.72f28f792858"),
	PedestrianZone = Text.source("Text.1e2c9128f8ab"),
	MapLabel = Text.source("Text.07702d9840a0"),
	Tram = Text.source("Text.e569f75fd70c"),
	Bus = Text.source("Text.505b03e3f113"),
	Minibus = Text.source("Text.81db215f4aa5"),
	Trolley = Text.source("Text.9c52eb5a6d8a"),
	Depot = Text.source("Text.77451abd400a"),
	CourierLoading = Text.source("Text.d9a4d9762ccd"),
	Factory = Text.source("Text.0b5403d56697"),
	School = Text.source("Text.630305bda2e8"),
	Dealer = Text.source("Text.23debe8dfa92"),
	Bank = Text.source("Text.ba892d914ec4"),
	Garage = Text.source("Text.d98cb8978811"),
	Passport = Text.source("Text.492fac6c8dca"),
	Taxi = Text.source("Text.8fc3b37d0ab6"),
	PhoneShop = Text.source("Text.569d684161f7"),
	Postal = Text.source("Text.3080bd1419e6"),
	Housing = Text.source("Text.2a9185810a46"),
	Work = Text.source("Text.f310b36675fd"),
	Personal = Text.source("Text.dbef2826e704"),
	Impound = Text.source("Text.f553a9bcc8d7"),
	Training = Text.source("Text.b1ed470c7e3c"),
	Mechanic = Text.source("Text.b29351d3d371"),
	Construction = Text.source("Text.5983a3a9bd79"),
	Fuel = Text.source("Text.40dbec8f9057"),
	Sanitation = Text.source("Text.db301a6245eb"),
	CarCourier = Text.source("Text.c2f732a121e2"),
	Unavailable = Text.source("Text.8dc92a1d0550"),
	Use = Text.source("Text.ea1f40824607"),
	Missing = Text.source("Text.64bb7703b500"),
	Invalid = Text.source("Text.77447e0c5211"),
	Ready = Text.source("Text.5405bd78bf9c"),
	None = Text.source("Text.dc9337ff5b42"),
	Door = Text.source("Text.2415daa86a0b"),
}
function L.describe(key: string): string
	local words = string.split(key, "/")
	for i, word in words do
		words[i] = L[word] or word
	end
	return table.concat(words, " ")
end
function L.report(result: any): string
	local missing = {}
	for key, count in result.missing do
		table.insert(missing, L.describe(key) .. " (" .. count[1] .. "/" .. count[2] .. ")")
	end
	table.sort(missing)
	return L.Missing
		.. ": "
		.. (if #missing > 0 then table.concat(missing, ", ") else L.None)
		.. (
			if #result.issues > 0
				then "\n" .. L.Invalid .. ":\n" .. table.concat(result.issues, "\n")
				else ""
		)
end
return L
