--!strict
local Priority = {}
function Priority.rank(
	address: unknown,
	active: unknown,
	step: number?,
	completed: number?,
	ownerId: number?,
	viewerId: number?,
	liveBoarding: boolean?
): number?
	if ownerId ~= nil and ownerId ~= viewerId then
		return nil
	end
	if type(address) == "string" then
		return if active == address then 2 else nil
	end
	if step and step ~= (completed or 0) + 1 then
		return nil
	end
	-- An open vehicle shares its platform with the static timetable.
	return if liveBoarding then 1.5 else 1
end

function Priority.distance(raw: number, exit: boolean): number
	-- The showroom display is half a stud nearer than the exit at SpawnIn.
	-- A player who steps up to the display can still select it.
	return if exit then math.max(0, raw - 1.75) else raw
end
return table.freeze(Priority)
