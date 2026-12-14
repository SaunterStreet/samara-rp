--!strict
local Fare = {}

-- The reservation and meter use the distance between server-observed endpoints.
function Fare.quote(
	studs: number,
	rate: { Base: number, Maximum: number, StudsPerRuble: number }
): number
	return math.clamp(rate.Base + math.floor(studs / rate.StudsPerRuble), rate.Base, rate.Maximum)
end

return table.freeze(Fare)
