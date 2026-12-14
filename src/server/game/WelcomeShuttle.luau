--!strict
local RunService = game:GetService("RunService")
local RoadPath = require(game.ReplicatedStorage.Shared.world.CityRoadPath)
local Shuttle = { Seconds = 25 }
type Path = { Points: { Vector3 }, Ends: { number }, Length: number }

-- Pick an existing pedestrian deck with open water directly beyond its railing.
-- The normal transit stop remains the fallback for cities without this bridge.
function Shuttle.waterfront(roads: Instance?, stop: Vector3): (Vector3, Vector3, RaycastParams?)
	local bridge = roads and roads:FindFirstChild("VolgaBridge", true)
	if not bridge then
		return stop, -Vector3.zAxis, nil
	end
	local deck = bridge:FindFirstChild("BridgeDeck")
	if not deck or not deck:IsA("BasePart") then
		return stop, -Vector3.zAxis, nil
	end
	local water = RaycastParams.new()
	water.FilterType, water.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, { workspace.Terrain }
	local deckParts, closest = {}, math.huge
	local landing, direction = stop, -Vector3.zAxis
	for _, part in bridge:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		if part.Name == "BridgeDeck" then
			table.insert(deckParts, part)
		end
		if part.Name ~= "Footpath" then
			continue
		end
		local side = part.CFrame.RightVector
		if (part.Position - deck.Position):Dot(side) < 0 then
			side = -side
		end
		local point = part.CFrame:PointToWorldSpace(Vector3.new(0, part.Size.Y * 0.5, 0))
		local hit =
			workspace:Raycast(point + side * 36 + Vector3.yAxis * 30, -Vector3.yAxis * 100, water)
		local distance = (point - stop).Magnitude
		if hit and hit.Material == Enum.Material.Water and distance < closest then
			landing, direction, closest = point, Vector3.new(side.X, 0, side.Z).Unit, distance
		end
	end
	local surface = RaycastParams.new()
	surface.FilterType, surface.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, deckParts
	return landing, direction, surface
end

-- A station square can border an isolated service lane. Board on the nearest
-- connected road serving both platforms, including the reverse direction.
local function sharedRoads(graph: any, from: Vector3, to: Vector3): any
	local roots, groups = {}, {}
	local function root(i: number): number
		while roots[i] and roots[i] ~= i do
			i = roots[i]
		end
		return i
	end
	for _, e in graph.edges do
		if not e[5] then
			roots[root(e[1])] = root(e[2])
		end
	end
	local function distance(p: Vector2, a: Vector2, b: Vector2): number
		local d = b - a
		local projection = if d:Dot(d) > 0 then math.clamp((p - a):Dot(d) / d:Dot(d), 0, 1) else 0
		return (p - (a + d * projection)).Magnitude
	end
	local start, finish = Vector2.new(from.X, from.Z), Vector2.new(to.X, to.Z)
	for _, e in graph.edges do
		if e[5] then
			continue
		end
		local id = root(e[1])
		local group = groups[id]
		if not group then
			group = { first = math.huge, last = math.huge, edges = {} }
			groups[id] = group
		end
		local a, b =
			Vector2.new(table.unpack(graph.nodes[e[1]])),
			Vector2.new(table.unpack(graph.nodes[e[2]]))
		group.first = math.min(group.first, distance(start, a, b))
		group.last = math.min(group.last, distance(finish, a, b))
		table.insert(group.edges, e)
	end
	local best
	for _, group in groups do
		if
			group.first <= 320
			and group.last <= 320
			and (not best or group.first + group.last < best.first + best.last)
		then
			best = group
		end
	end
	return if best then { nodes = graph.nodes, edges = best.edges } else nil
end

-- Round intersections inside the road width so a window passenger can follow the bend.
function Shuttle.path(graph: any, from: Vector3, to: Vector3, deck: RaycastParams?): Path?
	if not graph or not graph.nodes or not graph.edges then
		return nil
	end
	local connected = sharedRoads(graph, from, to)
	if not connected then
		return nil
	end
	local raw = RoadPath.find(connected, from, to)
	if not raw then
		return nil
	end
	local function surface(point: Vector3): Vector3
		local hit = if deck
			then workspace:Raycast(point + Vector3.yAxis * 42, -Vector3.yAxis * 48, deck)
			else nil
		return if hit then Vector3.new(point.X, hit.Position.Y, point.Z) else point
	end
	local points, ends = { surface(raw[1]) }, { 0 }
	local length = 0
	local function append(point: Vector3)
		local previous = points[#points]
		local steps = math.max(1, math.ceil((point - previous).Magnitude / 36))
		for n = 1, steps do
			local sample = surface(previous:Lerp(point, n / steps))
			local segment = (sample - points[#points]).Magnitude
			if segment > 0.05 then
				length += segment
				table.insert(points, sample)
				table.insert(ends, length)
			end
		end
	end
	for i = 2, #raw - 1 do
		local corner = raw[i]
		local before, after = raw[i - 1] - corner, raw[i + 1] - corner
		local radius = math.min(10, before.Magnitude * 0.35, after.Magnitude * 0.35)
		local entry, exit = corner + before.Unit * radius, corner + after.Unit * radius
		append(entry)
		for step = 1, 6 do
			local t = step / 6
			append(entry:Lerp(corner, t):Lerp(corner:Lerp(exit, t), t))
		end
	end
	append(raw[#raw])
	return if length > 1 then { Points = points, Ends = ends, Length = length } else nil
end

local function at(path: Path, distance: number): Vector3
	local ends = path.Ends
	local i = 1
	while i < #ends - 1 and ends[i + 1] < distance do
		i += 1
	end
	return path.Points[i]:Lerp(
		path.Points[i + 1],
		math.clamp((distance - ends[i]) / (ends[i + 1] - ends[i]), 0, 1)
	)
end

local function pose(path: Path, elapsed: number): CFrame
	local t = math.clamp(elapsed / Shuttle.Seconds, 0, 1)
	-- A short ramp leaving and approaching each platform, constant pace along the avenue.
	local ramp = 0.09
	local fraction = if t < ramp
		then t * t / (2 * ramp)
		elseif t > 1 - ramp then 1 - ramp - (1 - t) ^ 2 / (2 * ramp)
		else t - ramp / 2
	local d = path.Length * fraction / (1 - ramp)
	local point = at(path, d)
	local dir = (at(path, math.min(path.Length, d + 2)) - at(path, math.max(0, d - 2))).Unit
	return CFrame.lookAt(point, point + dir)
end

local function cabin(id: string): (Model, Seat)
	local m = Instance.new("Model")
	m.Name, m.ModelStreamingMode = id, Enum.ModelStreamingMode.Atomic
	local teal, cream, metal =
		Color3.fromRGB(43, 113, 120), Color3.fromRGB(232, 228, 208), Color3.fromRGB(63, 75, 77)
	local function panel(name: string, size: Vector3, position: Vector3, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position, p.Color = name, size, position, color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material, p.Parent = Enum.Material.SmoothPlastic, m
		return p
	end
	local floor = panel("Floor", Vector3.new(8.6, 0.4, 20), Vector3.new(0, 1.7, 0), metal)
	m.PrimaryPart = floor
	for _, side in { -1, 1 } do
		panel("LowerBody", Vector3.new(0.25, 2.45, 20), Vector3.new(side * 4.2, 2.9, 0), teal)
		panel("WindowSill", Vector3.new(0.34, 0.22, 20), Vector3.new(side * 4.2, 4.15, 0), cream)
		for _, z in { -9.8, -5.8, -1.8, 2.2, 6.2, 9.8 } do
			panel(
				"WindowFrame",
				Vector3.new(0.20, 3.6, 0.16),
				Vector3.new(side * 4.2, 5.8, z),
				cream
			)
		end
		for _, z in { -6.2, 6.2 } do
			local wheel = panel(
				"Wheel",
				Vector3.new(0.62, 2.9, 2.9),
				Vector3.new(side * 4.12, 1.45, z),
				metal
			)
			wheel.Shape = Enum.PartType.Cylinder
		end
		for _, z in { -4.9, 0, 5 } do
			panel("Bench", Vector3.new(2.5, 0.35, 1.9), Vector3.new(side * 2.35, 2.95, z), teal)
			panel(
				"Backrest",
				Vector3.new(2.5, 2.15, 0.27),
				Vector3.new(side * 2.35, 3.85, z + 0.92),
				teal
			)
		end
	end
	panel("Roof", Vector3.new(8.7, 0.4, 20.1), Vector3.new(0, 7.65, 0), cream)
	for _, z in { -9.92, 9.92 } do
		panel("EndBody", Vector3.new(8.45, 2.4, 0.25), Vector3.new(0, 2.9, z), teal)
		for _, x in { -3.0, 3.0 } do
			panel(
				"Light",
				Vector3.new(1, 0.32, 0.08),
				Vector3.new(x, 3.36, z * 1.014),
				if z < 0 then Color3.fromRGB(255, 234, 184) else Color3.fromRGB(203, 84, 71)
			)
		end
	end
	local seat = Instance.new("Seat")
	seat.Name, seat.Size, seat.Position =
		"TourPassenger", Vector3.new(2, 0.3, 1.65), Vector3.new(2.35, 3.14, 0)
	seat.Anchored, seat.Transparency, seat.CanTouch = true, 1, false
	seat.CanCollide, seat.CanQuery, seat.Parent = false, false, m
	return m, seat
end

function Shuttle.ride(
	player: Player,
	path: Path,
	remote: RemoteEvent,
	leg: number,
	finished: () -> ()
): (() -> ())?
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum or hum.Health <= 0 then
		return nil
	end
	local m, seat = cabin("WelcomeShuttle_" .. player.UserId)
	local function move(t: number)
		m:PivotTo(pose(path, t) * CFrame.new(0, 1.7, 0))
	end
	move(0)
	m.Parent = workspace
	local canJump = hum:GetStateEnabled(Enum.HumanoidStateType.Jumping)
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	char:PivotTo(seat.CFrame * CFrame.new(0, 2.5, 0))
	seat:Sit(hum)
	local start = workspace:GetServerTimeNow()
	remote:FireClient(player, "Tour", { Leg = leg, Start = start, Seconds = Shuttle.Seconds })
	local connection: RBXScriptConnection?
	local alive = true
	local function stop()
		if not alive then
			return
		end
		alive = false
		if connection then
			connection:Disconnect()
		end
		if hum.Parent then
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, canJump)
			hum.Sit = false
		end
		m:Destroy()
	end
	connection = RunService.Heartbeat:Connect(function()
		local t = workspace:GetServerTimeNow() - start
		if not m.Parent or player.Character ~= char or hum.Health <= 0 or t >= Shuttle.Seconds then
			stop()
			finished()
			return
		end
		move(t)
		if hum.SeatPart ~= seat then
			seat:Sit(hum)
		end
	end)
	return stop
end
return Shuttle
