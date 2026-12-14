--!strict
local lines = require("../../src/shared/world/TransitLineRegistry")
local rail = {
	RoutePosition = { 2015, 1.2, -691 },
	Direction = { X = -1, Z = 0 },
	PlatformLength = 54,
	BoardingLength = 54,
}
local function at(stop: any, x: number, y: number, z: number): boolean
	return lines.containsVehicle(stop, { X = x, Y = y, Z = z } :: any)
end
assert(at(rail, 2029.55, 4, -691), "The cab on Tram3 stopped at this actual boarding edge")
assert(
	at(rail, 1988, 4, -691) and not at(rail, 1987.9, 4, -691),
	"Both tests must respect the platform end"
)
assert(not at(rail, 2029.55, 4, -679), "The return track does not board outbound riders")
assert(
	not at(rail, 2015, 12, -691) and not at(rail, 0 / 0, 4, -691),
	"Elevation and invalid coordinates fail closed"
)
local road =
	{ RoutePosition = { 3, 0.8, -8 }, Direction = { X = 0.6, Z = 0.8 }, PlatformLength = 34 }
assert(at(road, 15, 2, 8), "A full bus can open its doors along the boarding edge")
assert(not at(road, -5, 2, -2), "A neighboring lane on a diagonal road cannot board passengers")
