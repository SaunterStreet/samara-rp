--!strict
-- Directed lane topology exported from the accepted RoadGraph. No gameplay authority.
local Path = {}
function Path.find(graph: any, from: Vector3, to: Vector3): ({ Vector3 }?, string)
	local nodes, edges = graph.nodes, graph.edges
	local function position(id: number): Vector3
		local p = nodes[id]
		return Vector3.new(p[1], 0.8, p[2])
	end
	-- Forward-star adjacency indexes refer to the original edge rows. Zero terminates a list.
	local heads = buffer.create(#nodes * 4)
	local links = buffer.create(#edges * 4)
	for i, e in edges do
		local offset = (e[1] - 1) * 4
		buffer.writeu32(links, (i - 1) * 4, buffer.readu32(heads, offset))
		buffer.writeu32(heads, offset, i)
	end
	local function snap(source: Vector3): (number, Vector3, number, number)
		local flat = Vector3.new(source.X, 0.8, source.Z)
		local bestEdge, bestPoint, bestT, bestSq = 0, Vector3.zero, 0, math.huge
		for i, e in edges do
			if e[5] then
				continue
			end
			local a = position(e[1])
			local delta = position(e[2]) - a
			local lengthSq = delta:Dot(delta)
			if lengthSq == 0 then
				continue
			end
			local t = math.clamp((flat - a):Dot(delta) / lengthSq, 0, 1)
			local point = a + delta * t
			local gap = point - flat
			local sq = gap:Dot(gap)
			if sq < bestSq then
				bestEdge, bestPoint, bestT, bestSq = i, point, t, sq
			end
		end
		return bestEdge, bestPoint, bestT, bestSq
	end
	local function reverse(a: number, b: number): boolean
		local i = buffer.readu32(heads, (b - 1) * 4)
		while i ~= 0 do
			local e = edges[i]
			if e[2] == a and not e[5] then
				return true
			end
			i = buffer.readu32(links, (i - 1) * 4)
		end
		return false
	end
	local ai, fromRoad, at, aDist = snap(from)
	local bi, toRoad, bt, bDist = snap(to)
	if ai == 0 or bi == 0 or aDist > 320 ^ 2 or bDist > 320 ^ 2 then
		return nil, "EndpointOutsideRoadAccess"
	end
	local a, b = edges[ai], edges[bi]
	local reverseA, reverseB = reverse(a[1], a[2]), reverse(b[1], b[2])
	local start, finish = #nodes + 1, #nodes + 2
	local distances, previous, visited = { [start] = 0 }, {}, {}
	local function relax(current: number, nextNode: number, length: number)
		local candidate = distances[current] + length
		if candidate < (distances[nextNode] or math.huge) then
			distances[nextNode], previous[nextNode] = candidate, current
		end
	end
	relax(start, a[2], (fromRoad - position(a[2])).Magnitude)
	if reverseA then
		relax(start, a[1], (fromRoad - position(a[1])).Magnitude)
	end
	if
		(a[1] == b[1] and a[2] == b[2] and (reverseA or at <= bt))
		or (a[1] == b[2] and a[2] == b[1] and (reverseA or at <= 1 - bt))
	then
		relax(start, finish, (toRoad - fromRoad).Magnitude)
	end
	visited[start] = true
	for _ = 1, #nodes do
		local current: number? = nil
		local lowest = math.huge
		for id, distance in distances do
			if not visited[id] and distance < lowest then
				current, lowest = id, distance
			end
		end
		if not current or current == finish then
			break
		end
		visited[current] = true
		local here = position(current)
		if current == b[1] or (reverseB and current == b[2]) then
			relax(current, finish, (toRoad - here).Magnitude)
		end
		local i = buffer.readu32(heads, (current - 1) * 4)
		while i ~= 0 do
			local nextNode = edges[i][2]
			relax(current, nextNode, (position(nextNode) - here).Magnitude)
			i = buffer.readu32(links, (i - 1) * 4)
		end
	end
	if not distances[finish] then
		return nil, "DisconnectedRoadAccess"
	end
	local reversePath, cursor = {}, finish
	while cursor do
		table.insert(
			reversePath,
			if cursor == start
				then fromRoad
				elseif cursor == finish then toRoad
				else position(cursor)
		)
		cursor = previous[cursor]
	end
	local result = {}
	for i = #reversePath, 1, -1 do
		local p = reversePath[i]
		if #result > 0 and (p - result[#result]).Magnitude < 0.01 then
			continue
		end
		while #result >= 2 do
			local u, v = result[#result] - result[#result - 1], p - result[#result]
			if u:Dot(v) <= 0 or u.Unit:Cross(v.Unit).Magnitude > 0.001 then
				break
			end
			table.remove(result)
		end
		table.insert(result, p)
	end
	if #result < 2 or #result > 96 then
		return nil, "RoadPathVertexBudget"
	end
	return result, "RoadPath"
end
return table.freeze(Path)
