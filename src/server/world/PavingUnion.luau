--!strict
-- Exact union of axis-aligned paving rectangles, with disjoint interiors.
local Union = {}
export type Rect = { x0: number, x1: number, z0: number, z1: number }
function Union.rectangles(input: { Rect }): { Rect }
	local xs, seen = {}, {}
	for _, r in input do
		for _, x in { r.x0, r.x1 } do
			if not seen[x] then
				seen[x] = true
				table.insert(xs, x)
			end
		end
	end
	table.sort(xs)
	local output: { Rect } = {}
	local active: { [string]: Rect } = {}
	for i = 2, #xs do
		local x0, x1 = xs[i - 1], xs[i]
		local spans: { { number } } = {}
		for _, r in input do
			if r.x0 < x1 and r.x1 > x0 then
				table.insert(spans, { r.z0, r.z1 })
			end
		end
		table.sort(spans, function(a, b)
			return a[1] < b[1]
		end)
		local merged: { { number } } = {}
		for _, span in spans do
			local previous = merged[#merged]
			if previous and span[1] <= previous[2] then
				previous[2] = math.max(previous[2], span[2])
			else
				table.insert(merged, { span[1], span[2] })
			end
		end
		local nextActive: { [string]: Rect } = {}
		for _, span in merged do
			local key = tostring(span[1]) .. ":" .. tostring(span[2])
			local previous = active[key]
			if previous and previous.x1 == x0 then
				previous.x1 = x1
				nextActive[key] = previous
			else
				local r = { x0 = x0, x1 = x1, z0 = span[1], z1 = span[2] }
				table.insert(output, r)
				nextActive[key] = r
			end
		end
		active = nextActive
	end
	return output
end
return Union
