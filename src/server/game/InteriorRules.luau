--!strict

local Rules = {}
Rules.Range = 9
Rules.Cooldown = 1.2

function Rules.allowed(
	now: number,
	ready: number,
	distance: number,
	seated: boolean,
	alive: boolean
): boolean
	return alive and not seated and now >= ready and distance >= 0 and distance <= Rules.Range
end

function Rules.route(currentRoom: string?, requestedRoom: string, exiting: boolean): boolean
	return if exiting then currentRoom == requestedRoom else currentRoom == nil
end

-- A waypoint has to be in the same physical space as the player. A different
-- underground interior can be several kilometres away in world coordinates.
function Rules.nextWaypoint<T>(
	currentRoom: string?,
	requestedRoom: string,
	hasDoor: boolean,
	inside: T?,
	entrance: T?,
	currentExit: T?
): T?
	if currentRoom then
		return if currentRoom == requestedRoom then inside else currentExit
	end
	return if hasDoor then entrance else inside
end

function Rules.door<T>(exiting: boolean, source: T, entry: T?): T?
	return if exiting then entry else source
end
function Rules.mayMove(active: number?, faded: number?, token: number, elapsed: number): boolean
	return active == token and faded == token and elapsed >= 0.3 and elapsed <= 7
end

function Rules.outsideOffset(x: number, z: number): (number, number, number)
	local length = math.sqrt(x * x + z * z)
	if length < 0.001 then
		return 0, 0.8, 4
	end
	return x * 4 / length, 0.8, z * 4 / length
end

return table.freeze(Rules)
