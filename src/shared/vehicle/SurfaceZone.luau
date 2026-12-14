--!strict
-- What a wheel is standing on. Roads are for driving; a courtyard is a
-- residential zone (slow, like a real "жилая зона"); lawns, sidewalks, squares
-- and footpaths are not for driving at all, so a vehicle there barely moves.
-- Shared by the server kernel and the driver's client so both agree.
local Zone = {}

export type Kind = "Road" | "Yard" | "OffRoad"

Zone.YardKmh = 20
Zone.OffRoadKmh = 8

local yard = {
	YardLane = true,
	YardEntry = true,
	YardParking = true,
	YardAsphalt = true,
	BayLine = true,
	Apron = true,
	Driveway = true,
	Lot = true,
	ImpoundLot = true,
	GravelPad = true,
	TruckApron = true,
	LoadingApron = true,
	CrewVanApproach = true,
}
local off = {
	Sidewalk = true,
	Plaza = true,
	YardWalk = true,
	YardPath = true,
	["Подход"] = true,
	["Покрытие"] = true,
	["Велодорожка"] = true,
	Footpath = true,
	Walk = true,
	Lawn = true,
	PlaySand = true,
	Gravel = true,
	PlaygroundBase = true,
	SportsBase = true,
	Square = true,
	TreePit = true,
	Ballast = true,
	Stoop = true,
}
local offMaterial = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Sand] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Pavement] = true,
	[Enum.Material.Cobblestone] = true,
	[Enum.Material.Pebble] = true,
	[Enum.Material.Rubber] = true,
}

function Zone.classify(instance: Instance, material: Enum.Material): Kind
	if instance:IsA("Terrain") then
		return if material == Enum.Material.Asphalt then "Road" else "OffRoad"
	end
	local name = instance.Name
	if yard[name] or name:find("Parking") or name:find("^Apron") or name:find("^Drive") then
		return "Yard"
	end
	if
		off[name]
		or name:find("^Porch")
		or name:find("Stoop")
		or name:find("Lawn")
		or name:find("Soil")
		or name:find("Median")
		or name:find("^Platform")
		or name == "Vegetables"
		or name == "Field"
	then
		return "OffRoad"
	end
	if name == "Ramp" or name == "BackRamp" then
		return "Yard"
	end
	if name:find("Asphalt") or name:find("Road") or name:find("Bridge") then
		return "Road"
	end
	return if offMaterial[material] then "OffRoad" else "Road"
end

local rank = { Road = 0, Yard = 1, OffRoad = 2 }
-- The slower of two zones wins, so one wheel on the lawn already slows the car.
function Zone.slower(a: Kind, b: Kind): Kind
	return if rank[b] > rank[a] then b else a
end

-- Speed cap in km/h for a zone; nil on a road (the posted limit applies).
function Zone.capKmh(kind: Kind): number?
	return if kind == "Yard" then Zone.YardKmh elseif kind == "OffRoad" then Zone.OffRoadKmh else nil
end

return table.freeze(Zone)
