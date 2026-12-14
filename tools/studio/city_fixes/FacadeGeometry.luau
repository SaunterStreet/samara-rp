--!strict
-- Edit-only queries against the imported render triangles. A box collider may extend
-- several studs past a recessed entrance, so it cannot establish the facade plane.
local Geometry = {}
local cache: { [string]: EditableMesh } = {}
local sizes: { [string]: Vector3 } = {}
local centers: { [string]: Vector3 } = {}
local assets = game:GetService("AssetService")

local function meshFor(p: MeshPart): EditableMesh
	local id = p.MeshId
	local existing = cache[id]
	if existing then
		return existing
	end
	local mesh = assert(
		assets:CreateEditableMeshAsync(p.MeshContent),
		"Не удалось прочитать треугольники " .. id
	)
	cache[id], sizes[id], centers[id] = mesh, mesh:GetSize(), mesh:GetCenter()
	return mesh
end

function Geometry.release()
	for id, mesh in cache do
		mesh:Destroy()
		cache[id], sizes[id], centers[id] = nil, nil, nil
	end
end

local function intersects(start: Vector3, direction: Vector3, half: Vector3, limit: number): boolean
	local near, far = 0, limit
	for _, axis in { "X", "Y", "Z" } do
		local o, d, h = (start :: any)[axis], (direction :: any)[axis], (half :: any)[axis] + 0.012
		if math.abs(d) < 1e-6 then
			if math.abs(o) > h then
				return false
			end
		else
			local a, b = (-h - o) / d, (h - o) / d
			near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
			if near > far then
				return false
			end
		end
	end
	return true
end

-- The separate theatre repair preserves this postal parcel when its former shell is archived.
function Geometry.lot(city: Instance, row: any): Model?
	local layer = city:FindFirstChild(row.zone)
	local lots = layer and layer:FindFirstChild("CityV3")
	local model = lots and lots:FindFirstChild(row.name)
	if not model and row.zone == "Historic" and row.name == "stalinka_083" then
		local changes = city:FindFirstChild("EnvironmentFixes")
		local places = changes and changes:FindFirstChild("Places")
		local theatre = places and places:FindFirstChild("Theatre")
		model = theatre and theatre:FindFirstChild("Театральный дом")
	end
	return if model and model:IsA("Model") then model else nil
end

function Geometry.skin(model: Model): { MeshPart }
	local parts = {}
	for _, p in model:GetDescendants() do
		if
			p:IsA("MeshPart")
			and p.Transparency < 0.98
			and not p:GetAttribute("FacadeDetail")
			and not p:FindFirstAncestor("FacadeDetails")
			and not p.Name:match("^PolishSign")
		then
			table.insert(parts, p)
		end
	end
	return parts
end

function Geometry.ray(
	parts: { MeshPart },
	start: Vector3,
	direction: Vector3,
	distance: number
): any
	local best = nil
	for _, p in parts do
		local origin = p.CFrame:PointToObjectSpace(start)
		local dir = p.CFrame:VectorToObjectSpace(direction)
		if not intersects(origin, dir, p.Size / 2, distance) then
			continue
		end
		local mesh = meshFor(p)
		local raw = sizes[p.MeshId]
		local factor = Vector3.new(
			raw.X / math.max(p.Size.X, 0.001),
			raw.Y / math.max(p.Size.Y, 0.001),
			raw.Z / math.max(p.Size.Z, 0.001)
		)
		if math.min(factor.X, factor.Y, factor.Z) < 0.00001 then
			continue
		end
		local center = centers[p.MeshId]
		local face, hit = mesh:RaycastLocal(origin * factor + center, dir * factor * distance)
		if face then
			local point = p.CFrame:PointToWorldSpace((hit - center) / factor)
			local t = (point - start):Dot(direction)
			if t < -0.02 or t > distance then
				continue
			end
			local v = mesh:GetFaceVertices(face)
			local a, b, c = mesh:GetPosition(v[1]), mesh:GetPosition(v[2]), mesh:GetPosition(v[3])
			local normal =
				p.CFrame:VectorToWorldSpace(((b - a) / factor):Cross((c - a) / factor)).Unit
			if math.abs(normal:Dot(direction)) < 0.60 then
				continue
			end
			if normal:Dot(direction) > 0 then
				normal = -normal
			end
			best = { position = point, part = p, normal = normal, depth = t }
			distance = t
		end
	end
	return best
end

function Geometry.wall(parts: { MeshPart }, hint: Vector3, outward: Vector3, wide: boolean): any
	local lateral = Vector3.new(outward.Z, 0, -outward.X)
	local reach = 60
	local best, score = nil, math.huge
	for _, off in
		(if wide
			then { 0, -2.5, 2.5, -5, 5, -7.5, 7.5, -9, 9, -14, 14, -20, 20 }
			else { 0, -2, 2, -5, 5, -9, 9 })
	do
		local base = hint + lateral * off
		local center =
			Geometry.ray(parts, base + outward * reach + Vector3.yAxis * 4.0, -outward, 150)
		if not center then
			continue
		end
		local spread = 0
		for _, pos in
			{
				Vector2.new(-1.45, 2),
				Vector2.new(1.45, 2),
				Vector2.new(-1.45, 6.5),
				Vector2.new(1.45, 6.5),
			}
		do
			local ray = Geometry.ray(
				parts,
				base + outward * reach + lateral * pos.X + Vector3.yAxis * pos.Y,
				-outward,
				150
			)
			spread = math.max(
				spread,
				if ray then math.abs((ray.position - center.position):Dot(outward)) else 12
			)
		end
		local cost = math.abs(off) * 0.17
			+ math.abs(center.depth - reach) * 0.32
			+ spread * 3
			+ (1 - math.abs(outward:Dot(center.normal))) * 2
		if cost < score then
			score = cost
			best = {
				wall = Vector3.new(center.position.X, hint.Y, center.position.Z),
				mesh = center.part,
				spread = spread,
				normal = center.normal,
			}
		end
		if spread < 0.23 and math.abs(off) < 0.1 and math.abs(center.depth - reach) < 5 then
			break
		end
	end
	return best
end

return Geometry
