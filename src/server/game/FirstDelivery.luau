--!strict
-- A straight-line distance is a lower bound. Once it exceeds the best actual
-- journey, all remaining addresses can be skipped without another graph search.
local First = {}
function First.nearest(candidates: { any }, lower: (any) -> number, length: (any) -> number?): any?
	local rows = {}
	for _, address in candidates do
		table.insert(rows, { address = address, distance = lower(address) })
	end
	table.sort(rows, function(a, b)
		if a.distance == b.distance then
			return a.address.Id < b.address.Id
		end
		return a.distance < b.distance
	end)
	local winner = nil
	local shortest = math.huge
	for _, row in rows do
		if row.distance > shortest then
			break
		end
		local cost = length(row.address)
		if
			cost
			and (cost < shortest or (cost == shortest and winner and row.address.Id < winner.Id))
		then
			shortest, winner = cost, row.address
		end
	end
	return winner
end
function First.forOrder(
	regular: { any },
	ticket: number,
	completed: number?,
	introductory: () -> any?
): any
	if completed == 0 then
		local first = introductory()
		if first then
			return first
		end
	end
	return regular[ticket % #regular + 1]
end

return table.freeze(First)
