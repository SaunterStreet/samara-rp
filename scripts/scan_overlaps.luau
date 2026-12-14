--!strict
-- Run in Studio Edit Command Bar: paste this source. Read-only, no auto-deletion.
-- Box faces are exact for block Parts. Mesh bounding boxes are not surfaces;
-- meshes are checked only for exact duplicate instance geometry.
local world = workspace:FindFirstChild("SamaraDistrict")
assert(world, "Generate SamaraDistrict in Edit first")
local groups: { [string]: { any } } = {}
local duplicates: { [string]: BasePart } = {}
local findings = {}
local pairs: { [string]: number } = {}
local total, comparisons, skipped = 0, 0, 0
local orientation: { [string]: number } = { Top = 0, Side = 0, Bottom = 0, Duplicate = 0 }
local topPairs: { [string]: number } = {}
local function report(kind: string, a: BasePart, b: BasePart, face: any?)
	total += 1
	local category = if not face then "Duplicate" elseif face.outward.Y > 0.99 then "Top" elseif face.outward.Y < -0.99 then "Bottom" else "Side"
	orientation[category] += 1
	if category == "Top" then
		local pair = a.Name .. "/" .. b.Name
		topPairs[pair] = (topPairs[pair] or 0) + 1
	end
	local pair = a.Name .. "/" .. b.Name
	pairs[pair] = (pairs[pair] or 0) + 1
	if #findings < 100 and category ~= "Bottom" then
		table.insert(findings, { Kind = kind, Face = category, Plane = if face then tostring(face.c) else nil, A = a:GetFullName(), B = b:GetFullName(), PositionA = tostring(a.Position), PositionB = tostring(b.Position) })
	end
end
local function key(v: Vector3): string
	return string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z)
end
local function overlaps(a: any, b: any): boolean
	local delta = b.c - a.c
	for _, axis in { a.u, a.v, b.u, b.v } do
		local ra = math.abs(axis:Dot(a.u)) * a.w + math.abs(axis:Dot(a.v)) * a.h
		local rb = math.abs(axis:Dot(b.u)) * b.w + math.abs(axis:Dot(b.v)) * b.h
		if math.abs(delta:Dot(axis)) >= ra + rb - 0.01 then
			return false
		end
	end
	return true
end
for index, object in world:GetDescendants() do
	if index % 500 == 0 then
		task.wait()
	end
	if not object:IsA("BasePart") or object.Transparency >= 0.99 then
		continue
	end
	local p = object
	local identity = p.ClassName .. "|" .. (if p:IsA("Part") then tostring(p.Shape) else "")
		.. "|" .. key(p.Position) .. "|" .. key(p.Size) .. "|" .. key(p.CFrame.RightVector) .. "|" .. key(p.CFrame.UpVector)
	if p:IsA("MeshPart") then
		identity ..= p.MeshId
	end
	if duplicates[identity] then
		report("Duplicate", duplicates[identity], p)
	else
		duplicates[identity] = p
	end
	if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block then
		skipped += 1
		continue
	end
	local axes = { p.CFrame.RightVector, p.CFrame.UpVector, -p.CFrame.LookVector }
	local sizes = { p.Size.X, p.Size.Y, p.Size.Z }
	for i = 1, 3 do
		local u, v = i % 3 + 1, (i + 1) % 3 + 1
		for _, sign in { -1, 1 } do
			local n = axes[i]
			local outward = n * sign
			local c = p.Position + n * sizes[i] * sign / 2
			if n.X < -0.0001 or (math.abs(n.X) < 0.0001 and n.Y < -0.0001)
				or (math.abs(n.X) < 0.0001 and math.abs(n.Y) < 0.0001 and n.Z < 0) then
				n = -n
			end
			local distance = n:Dot(c)
			local bucket = math.floor(distance / 0.01)
			local face = { p = p, c = c, n = n, outward = outward, u = axes[u], v = axes[v], w = sizes[u] / 2, h = sizes[v] / 2 }
			for offset = -1, 1 do
				local id = key(n) .. ":" .. tostring(bucket + offset)
				for _, other in groups[id] or {} do
					comparisons += 1
					if comparisons % 5000 == 0 then task.wait() end
					if other.p ~= p and outward:Dot(other.outward) > 0.9999 and math.abs(n:Dot(other.c) - distance) < 0.01 and overlaps(face, other) then
						report("CoplanarBoxFaces", other.p, p, face)
					end
				end
			end
			local id = key(n) .. ":" .. tostring(bucket)
			groups[id] = groups[id] or {}
			table.insert(groups[id], face)
		end
	end
end
return { Candidates = total, First100 = findings, CountsByNames = pairs, Orientations = orientation, TopPairs = topPairs, NonBoxSurfacesSkipped = skipped }
