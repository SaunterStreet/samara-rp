--!strict
local Shared = game.ReplicatedStorage.Shared
local Routes = require(Shared.world.CityRoadPath)
local Theme = require(script.Parent.Parent.ui.Theme)
local Navigation = {}
local spacing = 18
local function flat(p: Vector3): Vector3
	return Vector3.new(p.X, 0, p.Z)
end
local function nearest(path: { Vector3 }, pos: Vector3): (number, number, number)
	local at, distance, offset = 1, math.huge, 0
	for i = 1, #path - 1 do
		local a, b = flat(path[i]), flat(path[i + 1])
		local d = b - a
		local t = math.clamp((flat(pos) - a):Dot(d) / math.max(0.001, d:Dot(d)), 0, 1)
		local gap = (flat(pos) - a - d * t).Magnitude
		if gap < distance then
			at, distance, offset = i, gap, t * d.Magnitude
		end
	end
	return at, distance, offset
end
function Navigation.new(registry: any)
	-- The pin remains on the actual entrance. The road polyline ends in its signed parking lane.
	local curbs: { [Vector3]: Vector3 } = {}
	for _, address in registry.ServiceAddresses.DepotIntro or {} do
		curbs[address.Position] = address.Parking
	end
	local path: { Vector3 } = {}
	local destination: Vector3? = nil
	local origin: Vector3? = nil
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "LocalQuestArrows", workspace
	local pieces: { Part } = {}
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.RespectCanCollide = true
	local roadFilter: Instance? = nil
	local walk = RaycastParams.new()
	walk.FilterType = Enum.RaycastFilterType.Exclude
	walk.RespectCanCollide = true
	local function clearArrows()
		for _, piece in pieces do
			piece:Destroy()
		end
		table.clear(pieces)
		if roadFilter then
			ray.FilterDescendantsInstances = {}
			roadFilter = nil
		end
	end
	local count, elapsed = 0, 0
	local function bar(a: Vector3, b: Vector3)
		count += 1
		local p = pieces[count]
		if not p then
			p = Instance.new("Part")
			p.Name = "RouteChevron"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
				true, false, false, false, false
			p.Material, p.Color = Enum.Material.Neon, Theme.Colors.HUDAccessory
			p.Parent = folder
			pieces[count] = p
		end
		p.Transparency = 0.18
		p.Size = Vector3.new(0.34, 0.07, (a - b).Magnitude)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	local api = {}
	function api.update(dt: number, pos: Vector3, goal: Vector3?, inside: boolean): { Vector3 }
		elapsed += dt
		if elapsed < 0.28 and goal == destination then
			return path
		end
		elapsed = 0
		local i, gap, along = nearest(path, pos)
		if
			goal ~= destination
			or (goal and origin and gap > 18 and (flat(pos) - flat(origin)).Magnitude > 16)
		then
			destination, origin = goal, pos
			path = if goal and goal.Y > -150
				then Routes.find(registry.RoadGraph, pos, curbs[goal] or goal) or {}
				else {}
			i, gap, along = nearest(path, pos)
		end
		count = 0
		-- Close to the goal (the station door at spawn, a shop across the square) the road
		-- graph either has no route or leads round the block. Draw a straight trail on any
		-- walkable ground so a child can simply follow it to the door.
		-- In a vehicle the arrows stay on the roads to the kerb; the straight walking trail
		-- is only for the last stretch on foot, so it never leads a car over pavements.
		local character = game:GetService("Players").LocalPlayer.Character
		local human = character and character:FindFirstChildOfClass("Humanoid")
		local onFoot = not (human and human.SeatPart)
		if
			not inside
			and onFoot
			and goal
			and goal.Y > -150
			and (flat(goal) - flat(pos)).Magnitude < 90
		then
			walk.FilterDescendantsInstances = if character
				then { folder, character }
				else { folder }
			local from, to = flat(pos), flat(goal)
			local length = (to - from).Magnitude
			if length > 7 then
				local forward = (to - from) / length
				local right = Vector3.new(-forward.Z, 0, forward.X)
				local d = 5
				while d < length - 3 and count < 48 do
					local xz = from + forward * d
					local hit = workspace:Raycast(
						xz + Vector3.yAxis * (pos.Y + 6),
						-Vector3.yAxis * 30,
						walk
					)
					if hit and hit.Normal.Y > 0.8 then
						local q = hit.Position + Vector3.yAxis * 0.13
						bar(q - right * 1.2 - forward * 1.1, q + forward * 0.5)
						bar(q + right * 1.2 - forward * 1.1, q + forward * 0.5)
					end
					d += 6
				end
			end
			for n = count + 1, #pieces do
				pieces[n].Transparency = 1
			end
			return path
		end
		local city = workspace:FindFirstChild("City")
		local roads = city and city:FindFirstChild("Roads")
		if inside or not roads or #path < 2 then
			clearArrows()
			return path
		end
		if gap < 125 then
			if roadFilter ~= roads then
				roadFilter = roads
				ray.FilterDescendantsInstances = { roads }
			end
			local nextAt = along + 6
			local travelled = 0
			for k = i, #path - 1 do
				local a, b = flat(path[k]), flat(path[k + 1])
				local length = (b - a).Magnitude
				if length < 0.01 then
					continue
				end
				local forward = (b - a) / length
				local right = Vector3.new(-forward.Z, 0, forward.X)
				while nextAt <= length and travelled < spacing * 12 do
					local xz = a + forward * nextAt
					local hit = workspace:Raycast(
						xz + Vector3.yAxis * (math.max(pos.Y, 0) + 21),
						-Vector3.yAxis * 65,
						ray
					)
					if
						hit
						and hit.Normal.Y > 0.9
						and (
							hit.Material == Enum.Material.Asphalt
							or hit.Instance.Name:lower():find("asphalt", 1, true)
						)
					then
						local q = hit.Position + Vector3.yAxis * 0.13
						bar(q - right * 1.65 - forward * 1.5, q + forward * 0.7)
						bar(q + right * 1.65 - forward * 1.5, q + forward * 0.7)
					end
					nextAt += spacing
					travelled += spacing
				end
				if travelled >= spacing * 12 then
					break
				end
				nextAt -= length
			end
		end
		for n = count + 1, #pieces do
			pieces[n].Transparency = 1
		end
		return path
	end
	function api.destroy()
		clearArrows()
		folder:Destroy()
	end
	return api
end
return Navigation
