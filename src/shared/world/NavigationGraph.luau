--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Active-world A*. Two temporary query nodes project onto edges; cached topology is immutable.
local Graph = {}
local function cross(a: Vector2, b: Vector2): number
	return a.X * b.Y - a.Y * b.X
end
local function project(p: Vector2, a: Vector2, b: Vector2): (Vector2, number)
	local d = b - a
	local t = math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 0.0001), 0, 1)
	return a + d * t, t
end
function Graph.new(roads: { any }, pedestrian: boolean?): any
	local source = {}
	for _, road in roads do
		if (road.Pedestrian == true) == (pedestrian == true) then
			for i = 2, #road.Points do
				local a, b = road.Points[i - 1], road.Points[i]
				local av, bv = Vector2.new(a[1], a[2]), Vector2.new(b[1], b[2])
				if (av - bv).Magnitude > 0.1 then
					table.insert(
						source,
						{ a = av, b = bv, width = road.Width or 14, cuts = { 0, 1 } }
					)
				end
			end
		end
	end
	-- Junction tiles end a side street's centre line at the curb of the street it
	-- joins, so the two lines never cross and the junction is missing from the graph.
	-- Carry each loose end on to the nearest centre line within reach of its curb.
	local welded = {}
	for _, segment in source do
		local ends = {}
		for _, p in { segment.a, segment.b } do
			local best, distance, attached = p, math.huge, false
			for _, other in source do
				if other ~= segment then
					local q = project(p, other.a, other.b)
					local d = (q - p).Magnitude
					if d <= 0.05 then
						attached = true
						break
					elseif d <= other.width / 2 + 8 and d < distance then
						best, distance = q, d
					end
				end
			end
			table.insert(ends, if attached then p else best)
		end
		welded[segment] = ends
	end
	for segment, ends in welded do
		if (ends[2] - ends[1]).Magnitude > 0.1 then
			segment.a, segment.b = ends[1], ends[2]
		end
	end
	for i = 1, #source do
		local a = source[i]
		local u = a.b - a.a
		for j = i + 1, #source do
			local b = source[j]
			local v = b.b - b.a
			local det = cross(u, v)
			if math.abs(det) > 0.00001 then
				local t, s = cross(b.a - a.a, v) / det, cross(b.a - a.a, u) / det
				if t >= 0 and t <= 1 and s >= 0 and s <= 1 then
					table.insert(a.cuts, t)
					table.insert(b.cuts, s)
				end
			elseif math.abs(cross(b.a - a.a, u)) < 0.01 then
				for _, p in { b.a, b.b } do
					local q, t = project(p, a.a, a.b)
					if (q - p).Magnitude < 0.05 then
						table.insert(a.cuts, t)
					end
				end
				for _, p in { a.a, a.b } do
					local q, t = project(p, b.a, b.b)
					if (q - p).Magnitude < 0.05 then
						table.insert(b.cuts, t)
					end
				end
			end
		end
	end
	local nodes, adj, edges, keys = {}, {}, {}, {}
	-- Independent CFrame -> endpoint round trips can land on opposite sides
	-- of a decimal boundary at the same junction. Weld only within 0.05 stud.
	local tolerance = 0.05
	local function node(p: Vector2): number
		local x, y = math.floor(p.X / tolerance), math.floor(p.Y / tolerance)
		for dx = -1, 1 do
			for dy = -1, 1 do
				local bucket = keys[string.format("%d:%d", x + dx, y + dy)]
				for _, id in bucket or {} do
					if (nodes[id] - p).Magnitude <= tolerance then
						return id
					end
				end
			end
		end
		table.insert(nodes, p)
		adj[#nodes] = {}
		local key = string.format("%d:%d", x, y)
		keys[key] = keys[key] or {}
		table.insert(keys[key], #nodes)
		return #nodes
	end
	for _, segment in source do
		table.sort(segment.cuts)
		for i = 2, #segment.cuts do
			local a = segment.a + (segment.b - segment.a) * segment.cuts[i - 1]
			local b = segment.a + (segment.b - segment.a) * segment.cuts[i]
			if (b - a).Magnitude < 0.05 then
				continue
			end
			local na, nb = node(a), node(b)
			local edge = { a = na, b = nb, width = segment.width, length = (b - a).Magnitude }
			table.insert(edges, edge)
			table.insert(adj[na], { to = nb, cost = edge.length, width = edge.width })
			table.insert(adj[nb], { to = na, cost = edge.length, width = edge.width })
		end
	end
	-- Overlapping road tiles whose centre lines stop a few studs short of each other
	-- still leave islands. Bridge any two pieces of separate islands that close.
	local parent = {}
	local function root(id: number): number
		while parent[id] and parent[id] ~= id do
			id = parent[id]
		end
		return id
	end
	for id = 1, #nodes do
		parent[id] = id
	end
	for _, edge in edges do
		parent[root(edge.a)] = root(edge.b)
	end
	local bridge = 16
	for i = 1, #nodes do
		for j = i + 1, #nodes do
			local gap = (nodes[i] - nodes[j]).Magnitude
			if gap <= bridge and root(i) ~= root(j) then
				local edge = { a = i, b = j, width = 8, length = math.max(gap, 0.05) }
				table.insert(edges, edge)
				table.insert(adj[i], { to = j, cost = edge.length, width = edge.width })
				table.insert(adj[j], { to = i, cost = edge.length, width = edge.width })
				parent[root(i)] = root(j)
			end
		end
	end
	local graph = { Nodes = nodes, Edges = edges }
	function graph.route(start: Vector2, goal: Vector2): any
		local function nearest(p: Vector2): any
			local best, distance = nil, math.huge
			for _, edge in edges do
				local q = project(p, nodes[edge.a], nodes[edge.b])
				local d = (q - p).Magnitude
				if d < distance then
					distance = d
					best = { edge = edge, point = q, distance = d }
				end
			end
			return best
		end
		local first, last = nearest(start), nearest(goal)
		if not first or not last then
			return nil
		end
		if pedestrian and (first.distance > 24 or last.distance > 24) then
			return nil
		end
		local virtualStart, virtualEnd = #nodes + 1, #nodes + 2
		local function position(id: number): Vector2
			if id == virtualStart then
				return first.point
			elseif id == virtualEnd then
				return last.point
			end
			return nodes[id]
		end
		local function neighbors(id: number): { any }
			if id == virtualEnd then
				return {}
			end
			local list = {}
			if id == virtualStart then
				for _, n in { first.edge.a, first.edge.b } do
					table.insert(list, {
						to = n,
						cost = (nodes[n] - first.point).Magnitude,
						width = first.edge.width,
					})
				end
				if first.edge == last.edge then
					table.insert(list, {
						to = virtualEnd,
						cost = (first.point - last.point).Magnitude,
						width = first.edge.width,
					})
				end
			else
				for _, e in adj[id] do
					table.insert(list, e)
				end
				if id == last.edge.a or id == last.edge.b then
					table.insert(list, {
						to = virtualEnd,
						cost = (nodes[id] - last.point).Magnitude,
						width = last.edge.width,
					})
				end
			end
			return list
		end
		local open = { [virtualStart] = true }
		local score = { [virtualStart] = 0 }
		local previous = {}
		local widths = {}
		local found = false
		while next(open) do
			local current, best = nil, math.huge
			for id in open do
				local f = score[id] + (position(id) - last.point).Magnitude
				if f < best then
					current, best = id, f
				end
			end
			if current == virtualEnd then
				found = true
				break
			end
			open[current] = nil
			for _, e in neighbors(current) do
				local cost = score[current] + e.cost
				if cost < (score[e.to] or math.huge) then
					score[e.to] = cost
					previous[e.to] = current
					widths[e.to] = e.width
					open[e.to] = true
				end
			end
		end
		if not found then
			return nil
		end
		local ids = { virtualEnd }
		local cursor = virtualEnd
		while cursor ~= virtualStart do
			cursor = previous[cursor]
			table.insert(ids, 1, cursor)
		end
		local points, lanes = {}, {}
		for i, id in ids do
			local p = position(id)
			if #points == 0 or (points[#points] - p).Magnitude > 0.05 then
				table.insert(points, p)
				if i > 1 then
					table.insert(lanes, widths[id] or 14)
				end
			end
		end
		local route = {
			Centerline = points,
			Widths = lanes,
			StartDistance = first.distance,
			EndDistance = last.distance,
		}
		local lanePoints = {}
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			local d = (b - a).Unit
			local offset = if pedestrian
				then Vector2.zero
				else Vector2.new(-d.Y, d.X) * (lanes[i - 1] or 14) / 4
			if #lanePoints == 0 or (lanePoints[#lanePoints] - (a + offset)).Magnitude > 0.1 then
				table.insert(lanePoints, a + offset)
			end
			table.insert(lanePoints, b + offset)
		end
		route.Points = lanePoints
		return route
	end
	return graph
end
function Graph.guidance(route: any): (number, string)
	local points = route.Centerline
	local distance = 0
	for i = 2, #points - 1 do
		distance += (points[i] - points[i - 1]).Magnitude
		local a, b = points[i] - points[i - 1], points[i + 1] - points[i]
		if a.Magnitude > 0.1 and b.Magnitude > 0.1 and a.Unit:Dot(b.Unit) < 0.87 then
			return distance,
				if cross(a, b) > 0
					then L10n.text("Text.61ff13331cab")
					else L10n.text("Text.52412c38fb39")
		end
	end
	return if #points > 1 then (points[#points] - points[1]).Magnitude else 0,
		L10n.text("Text.2ee360ce6772")
end
return Graph
