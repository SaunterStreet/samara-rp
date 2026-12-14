--!strict

-- Private authored exception. Public address data and client payloads grant no radius.
local Access = {}
local First = require(script.Parent.FirstDelivery)
local Roads = require(game.ReplicatedStorage.Shared.world.CityRoadPath)
local cachedList: any
local cachedOrigin: Vector3?
local cachedAddress: any
function Access.introductory(city: any, origin: Vector3): any?
	if not city.manual or not city.registry or not city.registry.RoadGraph then
		return nil
	end
	if
		city.deliveries == cachedList
		and cachedOrigin
		and (origin - cachedOrigin).Magnitude < 2
		and cachedAddress
	then
		return cachedAddress
	end
	local function flat(a: Vector3, b: Vector3): number
		return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
	end
	local function lower(a: any): number
		return flat(origin, a.Position)
	end
	local function driveAndWalk(a: any, curb: Vector3): number?
		local line = Roads.find(city.registry.RoadGraph, origin, curb)
		if not line then
			return nil
		end
		local d = flat(origin, line[1]) + flat(line[#line], curb) + flat(curb, a.Position)
		for i = 2, #line do
			d += flat(line[i - 1], line[i])
		end
		return d
	end
	local best = First.nearest(city.registry.ServiceAddresses.DepotIntro or {}, lower, function(a)
		local length = driveAndWalk(a, a.Parking)
		return if length and length >= 150 and length <= 550 then length else nil
	end)
	if not best then
		best = First.nearest(city.deliveries, lower, function(a)
			return driveAndWalk(a, a.Position)
		end)
	end
	cachedList, cachedOrigin, cachedAddress = city.deliveries, origin, best
	return best
end
function Access.forOrder(city: any, origin: Vector3, ticket: number, completed: number?): any
	return First.forOrder(city.deliveries, ticket, completed, function()
		return Access.introductory(city, origin)
	end)
end

local registry = require(game:GetService("ReplicatedStorage").Shared.world.CityRegistry).active()
function Access.pickup(city: any): Vector3
	return city.locations.CourierLoading or city.locations.Depot
end

function Access.curb(city: any, player: Player): Vector3?
	if city.entryFor then
		return city.entryFor("Pizzeria", player)
			or (if city.manual then Access.pickup(city) else nil)
	end
	return Access.pickup(city)
end

local function finite(value: number): boolean
	return value == value and math.abs(value) < math.huge
end

function Access.vehicleDistance(
	id: string,
	x: number,
	y: number,
	z: number,
	baseDistance: number
): number
	assert(
		finite(baseDistance) and baseDistance > 0 and baseDistance <= 90,
		"Courier base vehicle distance must be finite and within (0,90]"
	)
	if registry then
		return baseDistance
	end
	if id == "leningrad34" and finite(x) and finite(y) and finite(z) then
		local dx, dy, dz = x + 103, y - 1, z - 45
		if dx * dx + dy * dy + dz * dz <= 0.01 ^ 2 then
			return 90
		end
	end
	return baseDistance
end

-- B-004: безопасная точка, куда ведёт маркер, пока адрес закрыт для машин
-- (пешеходная улица со столбиками): остановиться у дороги и идти пешком.
function Access.via(id: string): Vector3?
	if registry then
		return nil
	end
	if id == "leningrad34" then
		return Vector3.new(-103, 1, -30)
	end
	return nil
end

return table.freeze(Access)
