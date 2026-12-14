--!strict

-- Public geometry only. Stops, fares, permissions and rewards are checked by
-- server services. None of these functions authorizes movement or a payout.
local Layout = require(script.Parent.ProductionLayout)
local Core = require(script.Parent.WorldGeography)
local Registry = require(script.Parent.CityRegistry).active()
local Routes = {}
local compiled = {}

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1e8
end

local function flat(raw: any): Vector3
	if typeof(raw) == "Vector3" then
		assert(finite(raw.X) and finite(raw.Y) and finite(raw.Z), "Invalid route vector")
		return Vector3.new(raw.X, 0, raw.Z)
	end
	assert(type(raw) == "table" and finite(raw[1]) and finite(raw[2]), "Invalid route coordinate")
	return Vector3.new(raw[1], 0, raw[2])
end

function Routes.compile(raw: any, loop: boolean): any
	assert(type(raw) == "table" and #raw >= 2 and #raw <= 512, "Route requires2..512 points")
	local points, segments, length = {}, {}, 0
	for _, p in raw do
		table.insert(points, flat(p))
	end
	if loop and (points[#points] - points[1]).Magnitude > 0.001 then
		table.insert(points, points[1])
	end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local distance = (b - a).Magnitude
		assert(distance >= 0.01, "Consecutive route points overlap")
		table.insert(
			segments,
			table.freeze({
				A = a,
				B = b,
				Length = distance,
				Start = length,
				Direction = (b - a).Unit,
			})
		)
		length += distance
	end
	assert(length > 1 and length < 100000, "Route length outside supported bounds")
	return table.freeze({
		Points = table.freeze(points),
		Segments = table.freeze(segments),
		Length = length,
		Loop = loop,
	})
end

function Routes.get(id: string): any
	if compiled[id] then
		return compiled[id]
	end
	local source = Layout.Routes[id]
	assert(source, "Unknown transit route: " .. id)
	compiled[id] = Routes.compile(source.Points, source.Loop == true)
	return compiled[id]
end

function Routes.normalize(route: any, progress: number): number
	assert(finite(progress), "Invalid route progress")
	return if route.Loop then progress % route.Length else math.clamp(progress, 0, route.Length)
end

function Routes.sample(route: any, progress: number): (Vector3, Vector3)
	local distance = Routes.normalize(route, progress)
	for _, segment in route.Segments do
		if distance <= segment.Start + segment.Length + 0.0001 then
			return segment.A + segment.Direction * math.clamp(
				distance - segment.Start,
				0,
				segment.Length
			),
				segment.Direction
		end
	end
	local last = route.Segments[#route.Segments]
	return last.B, last.Direction
end

function Routes.delta(route: any, from: number, to: number): number
	assert(finite(from) and finite(to), "Invalid progress difference")
	local difference = to - from
	if route.Loop then
		difference = (difference + route.Length / 2) % route.Length - route.Length / 2
	end
	return difference
end

function Routes.ahead(route: any, from: number, to: number): number
	assert(finite(from) and finite(to), "Invalid stop progress")
	return if route.Loop then (to - from) % route.Length else math.max(0, to - from)
end

function Routes.project(route: any, position: Vector3, hint: number?, window: number?): any?
	local p = flat(position)
	assert(hint == nil or finite(hint), "Invalid route projection hint")
	assert(
		window == nil or (finite(window) and window > 0 and window <= 1000),
		"Invalid route search window"
	)
	local best, bestDistance = nil, math.huge
	for index, segment in route.Segments do
		local along = math.clamp((p - segment.A):Dot(segment.Direction), 0, segment.Length)
		local progress = segment.Start + along
		if hint ~= nil and math.abs(Routes.delta(route, hint, progress)) > (window or 80) then
			continue
		end
		local q = segment.A + segment.Direction * along
		local distance = (p - q).Magnitude
		if distance < bestDistance then
			bestDistance = distance
			best = {
				Position = q,
				Direction = segment.Direction,
				Progress = Routes.normalize(route, progress),
				Distance = distance,
				Segment = index,
			}
		end
	end
	return best
end

local graph: any = nil
local function cross(a: Vector3, b: Vector3): number
	return a.X * b.Z - a.Z * b.X
end

function Routes.roadGraph(): any
	if graph then
		return graph
	end
	if Registry then
		local nodes, edges = {}, {}
		for _, p in Registry.RoadGraph.nodes do
			table.insert(nodes, Vector3.new(p[1], 0, p[2]))
		end
		for _, e in Registry.RoadGraph.edges do
			table.insert(edges, { e[1], e[2] })
		end
		graph = { Nodes = nodes, Edges = edges, Directed = true }
		return graph
	end
	local raw = {}
	for _, row in Layout.Roads do
		table.insert(raw, { A = flat(row.A), B = flat(row.B), Cuts = { 0, 1 } })
	end
	for _, road in Core.Roads do
		if road.Pedestrian then
			continue
		end
		for i = 2, #road.Points do
			table.insert(
				raw,
				{ A = flat(road.Points[i - 1]), B = flat(road.Points[i]), Cuts = { 0, 1 } }
			)
		end
	end
	assert(#raw <= 1024, "Road graph segment budget exceeded")
	for i, a in raw do
		local u = a.B - a.A
		for j = i + 1, #raw do
			local b = raw[j]
			local v = b.B - b.A
			local determinant = cross(u, v)
			if math.abs(determinant) > 0.00001 then
				local t, s = cross(b.A - a.A, v) / determinant, cross(b.A - a.A, u) / determinant
				if t >= -0.00001 and t <= 1.00001 and s >= -0.00001 and s <= 1.00001 then
					table.insert(a.Cuts, math.clamp(t, 0, 1))
					table.insert(b.Cuts, math.clamp(s, 0, 1))
				end
			else
				-- A T endpoint on a collinear sampled line must split that line too.
				for _, p in { b.A, b.B } do
					local t = (p - a.A):Dot(u) / u:Dot(u)
					if t > 0 and t < 1 and (a.A + u * t - p).Magnitude < 0.001 then
						table.insert(a.Cuts, t)
					end
				end
				for _, p in { a.A, a.B } do
					local s = (p - b.A):Dot(v) / v:Dot(v)
					if s > 0 and s < 1 and (b.A + v * s - p).Magnitude < 0.001 then
						table.insert(b.Cuts, s)
					end
				end
			end
		end
	end
	local nodes, edges, nodeIds, edgeIds = {}, {}, {}, {}
	local function node(p: Vector3): number
		local key = math.round(p.X * 1000) .. ":" .. math.round(p.Z * 1000)
		if not nodeIds[key] then
			table.insert(nodes, p)
			nodeIds[key] = #nodes
		end
		return nodeIds[key]
	end
	for _, row in raw do
		table.sort(row.Cuts)
		local previous: number? = nil
		for _, t in row.Cuts do
			local id = node(row.A:Lerp(row.B, t))
			if previous and previous ~= id then
				local a, b = math.min(previous, id), math.max(previous, id)
				local key = a .. ":" .. b
				if not edgeIds[key] then
					table.insert(edges, table.freeze({ a, b }))
					edgeIds[key] = true
				end
			end
			previous = id
		end
	end
	assert(#nodes <= 2048 and #edges <= 4096, "Road graph node/edge budget exceeded")
	graph = table.freeze({ Nodes = table.freeze(nodes), Edges = table.freeze(edges) })
	return graph
end

function Routes.drivingPath(from: Vector3, to: Vector3): ({ Vector3 }?, string)
	if Registry then
		return require(script.Parent.CityRoadPath).find(Registry.RoadGraph, from, to)
	end
	local first, last = flat(from), flat(to)
	local road = Routes.roadGraph()
	local function snap(p: Vector3): any
		local best = { Distance = math.huge }
		for _, edge in road.Edges do
			local a, b = road.Nodes[edge[1]], road.Nodes[edge[2]]
			local d = b - a
			local t = math.clamp((p - a):Dot(d) / d:Dot(d), 0, 1)
			local q = a + d * t
			local distance = (p - q).Magnitude
			if distance < best.Distance then
				best = { Distance = distance, Position = q, Edge = edge }
			end
		end
		return best
	end
	local a, b = snap(first), snap(last)
	if a.Distance > 90 or b.Distance > 90 then
		return nil, "EndpointOutsideRoadAccess"
	end
	local count = #road.Nodes
	local startId, finishId = count + 1, count + 2
	local nodes, adjacent = table.clone(road.Nodes), {}
	for _ = 1, count + 2 do
		table.insert(adjacent, {})
	end
	nodes[startId], nodes[finishId] = a.Position, b.Position
	local function edge(x: number, y: number)
		local distance = (nodes[x] - nodes[y]).Magnitude
		table.insert(adjacent[x], { y, distance })
		table.insert(adjacent[y], { x, distance })
	end
	for _, pair in road.Edges do
		edge(pair[1], pair[2])
	end
	for _, id in a.Edge do
		edge(startId, id)
	end
	for _, id in b.Edge do
		edge(finishId, id)
	end
	if a.Edge[1] == b.Edge[1] and a.Edge[2] == b.Edge[2] then
		edge(startId, finishId)
	end
	local distances, previous, visited = { [startId] = 0 }, {}, {}
	for _ = 1, count + 2 do
		local current, lowest = nil, math.huge
		for id, value in distances do
			if not visited[id] and value < lowest then
				current, lowest = id, value
			end
		end
		if not current or current == finishId then
			break
		end
		visited[current] = true
		for _, pair in adjacent[current] do
			local candidate = lowest + pair[2]
			if candidate < (distances[pair[1]] or math.huge) then
				distances[pair[1]], previous[pair[1]] = candidate, current
			end
		end
	end
	if not distances[finishId] then
		return nil, "DisconnectedRoadAccess"
	end
	local reverse, cursor = {}, finishId
	while cursor do
		table.insert(reverse, nodes[cursor])
		cursor = previous[cursor]
	end
	local path = {}
	for i = #reverse, 1, -1 do
		local p = reverse[i] + Vector3.new(0, 0.3, 0)
		if #path == 0 or (path[#path] - p).Magnitude > 0.01 then
			while #path >= 2 do
				local u, v = path[#path] - path[#path - 1], p - path[#path]
				if u:Dot(v) <= 0 or math.abs(cross(u.Unit, v.Unit)) > 0.0001 then
					break
				end
				table.remove(path)
			end
			table.insert(path, p)
		end
	end
	if #path < 2 or #path > 96 then
		return nil, "RoadPathVertexBudget"
	end
	return path, "RoadPath"
end

return table.freeze(Routes)
