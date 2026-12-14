--!strict

-- Visible street/garden rails, with colliders only at the modeled bars/posts.
-- No invisible perimeter wall, vehicle speed override or economic rule.
local Meshes = require(script.Parent.MeshLibrary)
local Boundary = {}

local function distance(p: Vector2, a: Vector2, b: Vector2): number
	local d = b - a
	return (p - a - d * math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 0.001), 0, 1)).Magnitude
end

function Boundary.fence(parent: Instance, a: Vector2, b: Vector2, name: string): Model?
	local length = (b - a).Magnitude
	if length < 2 then
		return nil
	end
	local mid, delta = (a + b) / 2, b - a
	local frame = CFrame.new(mid.X, 0.16, mid.Y)
		* CFrame.Angles(0, -math.atan2(delta.Y, delta.X), 0)
	local model = Meshes.place("GardenFence", parent, frame, Vector3.new(length / 12, 1, 1))
	model.Name = name
	model:SetAttribute("VisibleVehicleBoundary", true)
	local function collider(center: Vector3, size: Vector3)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Transparency = "ModeledRailCollider", true, 1
		p.CanCollide, p.CanTouch, p.CanQuery = true, false, true
		p.Size, p.CFrame, p.Parent = size, frame * CFrame.new(center), model
		p:SetAttribute("CollisionProxy", true)
	end
	for _, y in { 0.75, 1.9, 3.05 } do
		collider(Vector3.new(0, y, 0), Vector3.new(length, 0.22, 0.22))
	end
	-- Street rails are already continuous barriers at three heights. Duplicating
	-- every decorative post adds hundreds of colliders without closing a gap.
	-- Yard gate posts remain physical so the walking entrance matches its shape.
	if parent.Name ~= "StreetGardenBoundaries" then
		for _, x in { -length / 2, 0, length / 2 } do
			collider(Vector3.new(x, 1.8, 0), Vector3.new(0.24, 3.6, 0.28))
		end
	end
	return model
end

function Boundary.create(parent: Model, map: any)
	local folder = Instance.new("Model")
	folder.Name, folder.Parent = "StreetGardenBoundaries", parent
	local segments = {}
	for _, road in map.Roads do
		for i = 2, #road.Points do
			table.insert(segments, {
				a = Vector2.new(road.Points[i - 1][1], road.Points[i - 1][2]),
				b = Vector2.new(road.Points[i][1], road.Points[i][2]),
				road = road,
			})
		end
	end
	local function opening(p: Vector2, segment: any, runDistance: number): boolean
		-- Named crossings, driveways, parking and game entrances always take priority.
		for _, other in segments do
			local axis = other.b - other.a
			local along = (p - other.a):Dot(axis.Unit)
			-- A service T-junction opens only on its actual branch side. A round
			-- endpoint-radius test incorrectly opened the opposite grass as well.
			local branchSide = not other.road.Service
				or (along >= -2 and along <= axis.Magnitude + 2)
			if
				other ~= segment
				and branchSide
				and distance(p, other.a, other.b) < other.road.Width / 2 + 8
			then
				return true
			end
		end
		for _, parking in map.ParkingAreas do
			if
				math.abs(p.X - parking.X) < parking.W / 2 + 5
				and math.abs(p.Y - parking.Z) < parking.D / 2 + 5
			then
				return true
			end
		end
		for _, point in map.Locations do
			if (p - Vector2.new(point.X, point.Z)).Magnitude < 19 then
				return true
			end
		end
		for _, court in map.Courtyards do
			if court.Access then
				local a, b = court.Access[1], court.Access[2]
				if distance(p, Vector2.new(a[1], a[2]), Vector2.new(b[1], b[2])) < 8 then
					return true
				end
			end
		end
		-- Explicit walking gaps keep long blocks permeable. They are four studs wide;
		-- a bicycle-sized vehicle may negotiate a gate, but cannot freely cut the rail.
		return runDistance % 64 < 4
	end
	local runs = 0
	for _, segment in segments do
		if segment.road.Service then
			continue
		end
		local delta = segment.b - segment.a
		if delta.Magnitude < 10 then
			continue
		end
		local direction = delta.Unit
		local right = Vector2.new(direction.Y, -direction.X)
		for _, side in { -1, 1 } do
			local start: number? = nil
			local offset = right * side * (segment.road.Width / 2 + 0.85)
			local function flush(finish: number)
				if start and finish - start >= 3 then
					Boundary.fence(
						folder,
						segment.a + direction * start + offset,
						segment.a + direction * finish + offset,
						"StreetRail_" .. runs
					)
					runs += 1
				end
				start = nil
			end
			for d = 3, delta.Magnitude - 3, 2 do
				local p = segment.a + direction * d + offset
				if opening(p, segment, d) then
					flush(d - 1)
				elseif not start then
					start = d - 1
				elseif d - start > 36 then
					flush(d)
				end
			end
			flush(delta.Magnitude - 3)
		end
	end
	folder:SetAttribute("RailRuns", runs)
	return folder
end

return Boundary
