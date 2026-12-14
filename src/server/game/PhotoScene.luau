--!strict
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local Rules = require(script.Parent.PhotoRules)
local Spots = require(game:GetService("ReplicatedStorage").Shared.world.PostcardCatalog)
local Scene = {}
local function rgb(c: Color3): number
	return math.round(c.R * 255) * 65536 + math.round(c.G * 255) * 256 + math.round(c.B * 255)
end
local function vec(v: Vector3, scale: number): { number }
	return { math.round(v.X * scale), math.round(v.Y * scale), math.round(v.Z * scale) }
end
local function scope(p: Player): (Instance?, number)
	local interior = p:GetAttribute("InteriorId")
	if interior == "PlayerHome" then
		local homes = workspace:FindFirstChild("PrivateHomes")
		return homes and homes:FindFirstChild("Home_" .. tostring(p:GetAttribute("HomeOwnerId"))), 3
	elseif typeof(interior) == "string" then
		local rooms = workspace:FindFirstChild("Interiors")
		return rooms and rooms:FindFirstChild(interior), 2
	end
	return workspace:FindFirstChild("City"), 1
end
local function inside(room: Instance, point: Vector3): boolean
	if not room:IsA("Model") then
		return false
	end
	local cf, size = room:GetBoundingBox()
	local rel = cf:PointToObjectSpace(point):Abs()
	return rel.X <= size.X / 2 and rel.Y <= size.Y / 2 + 1 and rel.Z <= size.Z / 2
end
local function primitive(p: BasePart, origin: Vector3, meshBudget: boolean): any?
	if p.Size.Magnitude > 650 or p.Transparency > 0.88 then
		return nil
	end
	local size = vec(p.Size, 10)
	for index, n in size do
		size[index] = math.max(1, n)
	end
	local shape = 1
	if p:IsA("WedgePart") then
		shape = 4
	elseif p:IsA("Part") then
		if p.Shape == Enum.PartType.Cylinder then
			shape = 3
		elseif p.Shape == Enum.PartType.Ball then
			shape = 2
		end
	end
	local meshId, texture, scale = 0, 0, { 1000, 1000, 1000 }
	if meshBudget and p:IsA("MeshPart") then
		local id = tonumber(p.MeshId:match("^rbxassetid://(%d+)$"))
		local native = p.MeshSize
		if
			id
			and id > 0
			and id <= 9007199254740991
			and math.min(native.X, native.Y, native.Z) > 0
		then
			local factor = p.Size / native
			if math.max(factor.X, factor.Y, factor.Z) < 1000 then
				meshId, scale = id, vec(factor, 1000)
				texture = tonumber(p.TextureID:match("^rbxassetid://(%d+)$")) or 0
				if texture > 9007199254740991 then
					texture = 0
				end
			end
		end
	end
	local paint = p.Color
	if p:IsA("MeshPart") and meshId == 0 then
		local n = string.lower(p.Name)
		if n:find("foliage", 1, true) or n:find("leaves", 1, true) then
			shape, paint = 2, Color3.fromRGB(66, 102, 48)
		elseif n:find("trunk", 1, true) then
			paint = Color3.fromRGB(108, 86, 64)
		end
	end
	local x, y, z = p.CFrame:ToOrientation()
	return {
		shape,
		vec(p.Position - origin, 10),
		size,
		vec(Vector3.new(x, y, z), 180 / math.pi),
		rgb(paint),
		meshId,
		scale,
		texture,
	}
end
-- Imported visual meshes can have CanQuery off. For a hit on an authored box collider,
-- intersect the sibling facade's actual oriented bounds before describing it.
local function facade(
	collider: BasePart,
	root: Instance,
	start: Vector3,
	direction: Vector3,
	cache: any
): BasePart?
	local group = collider:FindFirstAncestor("Colliders")
	local model = group and group.Parent
	if not model or model == root or not model:IsA("Model") or not model:IsDescendantOf(root) then
		return nil
	end
	local items = cache[model]
	if not items then
		items = {}
		for _, item in model:GetDescendants() do
			if #items >= 110 then
				break
			end
			if
				item:IsA("BasePart")
				and item.Anchored
				and item.Transparency < 0.88
				and not item:IsDescendantOf(group)
			then
				table.insert(items, item)
			end
		end
		cache[model] = items
	end
	local closest, chosen = direction.Magnitude, nil
	for _, piece in items do
		local o = piece.CFrame:PointToObjectSpace(start)
		local d = piece.CFrame:VectorToObjectSpace(direction.Unit)
		local half = piece.Size * 0.5
		local a, b = 0, closest
		for _, axis in { "X", "Y", "Z" } do
			local position, step, edge = (o :: any)[axis], (d :: any)[axis], (half :: any)[axis]
			if math.abs(step) < 0.00001 then
				if math.abs(position) > edge then
					b = -1
					break
				end
			else
				local t0, t1 = (-edge - position) / step, (edge - position) / step
				a, b = math.max(a, math.min(t0, t1)), math.min(b, math.max(t0, t1))
				if b < a then
					break
				end
			end
		end
		if a <= b and a < closest then
			closest, chosen = a, piece
		end
	end
	return chosen
end
local function tint(c: Model, name: string, alt: Color3): number
	local part = c:FindFirstChild(name)
	return rgb(if part and part:IsA("BasePart") then part.Color else alt)
end
local function clothing(c: Model, body: BasePart): (number, number, any)
	local shirt = tint(c, "UpperTorso", Color3.fromRGB(80, 113, 129))
	local pants = tint(c, "LeftUpperLeg", Color3.fromRGB(48, 62, 79))
	local classic = c:FindFirstChildOfClass("Shirt")
	local legs = c:FindFirstChildOfClass("Pants")
	-- The two first-party starter garments have a printed colour over the underlying body colour.
	-- Only this pigment is stored. Unknown player clothing never introduces an asset reference.
	if classic and classic.ShirtTemplate:match("%d+$") == "144076435" then
		shirt = 0x279F9C
	end
	if legs and legs.PantsTemplate:match("%d+$") == "144076511" then
		pants = 0xB86856
	end
	local hair = -1
	for _, item in c:GetChildren() do
		if item:IsA("Accessory") and item.AccessoryType == Enum.AccessoryType.Hair then
			local h = item:FindFirstChild("Handle")
			if h and h:IsA("BasePart") and h.Transparency < 0.8 then
				hair = if item.Name == "Kate Hair"
					then 0xA84421
					elseif math.abs(h.Color.R - h.Color.B) < 0.05 then 0x634533
					else rgb(h.Color)
				break
			end
		end
	end
	local extras = {}
	for _, name in { "FactionUniform", "ShiftUniform", "CityOutfit" } do
		local layer = c:FindFirstChild(name)
		if not layer then
			continue
		end
		for _, g in layer:GetChildren() do
			if #extras >= 10 then
				break
			end
			if not g:IsA("BasePart") or g.Transparency >= 0.8 or g.Size.Magnitude > 5.8 then
				continue
			end
			local localCF = body.CFrame:ToObjectSpace(g.CFrame)
			if localCF.Position.Magnitude > 4.8 then
				continue
			end
			local x, y, z = localCF:ToOrientation()
			local dims = vec(g.Size, 100)
			for i, n in dims do
				dims[i] = math.max(1, n)
			end
			local shape = if g:IsA("Part") and g.Shape == Enum.PartType.Ball
				then 2
				elseif g:IsA("Part") and g.Shape == Enum.PartType.Cylinder then 3
				else 1
			table.insert(extras, {
				shape,
				vec(localCF.Position, 100),
				dims,
				vec(Vector3.new(x, y, z), 180 / math.pi),
				rgb(g.Color),
			})
		end
	end
	return shirt, pants, { hair, extras }
end
function Scene.capture(
	p: Player,
	id: string,
	camera: any,
	filter: number,
	poses: any
): (any?, string)
	if not Rules.camera(camera) or not table.find({ 1, 2, 3, 4 }, filter) then
		return nil, "Invalid"
	end
	local character = p.Character
	local head = character and character:FindFirstChild("Head")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local root, zone = scope(p)
	if
		not head
		or not head:IsA("BasePart")
		or not human
		or human.Health <= 0
		or human.SeatPart
		or not root
	then
		return nil, "Unavailable"
	end
	local origin = head.Position
	local offset = Vector3.new(camera[1], camera[2], camera[3]) / 10
	local at = origin + offset
	if
		(zone > 1 and (not inside(root, origin) or not inside(root, at)))
		or (zone == 1 and origin.Y < -150)
	then
		return nil, "Blocked"
	end
	local wall = RaycastParams.new()
	wall.FilterDescendantsInstances = { character :: Model }
	wall.RespectCanCollide = true
	local obstruction = if offset.Magnitude > 0.05
		then workspace:Raycast(origin, offset, wall)
		else nil
	if obstruction and obstruction.Distance < offset.Magnitude - 0.16 then
		return nil, "Blocked"
	end
	local shot = CFrame.new(at)
		* CFrame.fromOrientation(math.rad(camera[5]), math.rad(camera[4]), 0)
	local geometry = RaycastParams.new()
	geometry.FilterType = Enum.RaycastFilterType.Include
	geometry.FilterDescendantsInstances = if zone == 1
		then { root, workspace.Terrain }
		else { root }
	local ground = workspace:Raycast(origin, Vector3.new(0, -150, 0), geometry)
	local function colorOf(hit: RaycastResult?): Color3
		if not hit then
			return Color3.fromRGB(112, 127, 99)
		end
		if hit.Instance:IsA("Terrain") then
			return workspace.Terrain:GetMaterialColor(hit.Material)
		end
		return hit.Instance.Color
	end
	local spot = 0
	local landmarks = if zone == 1 then root:FindFirstChild("PostcardSpots") else nil
	if landmarks then
		local distance = 70
		for i, landmark in Spots do
			local mark = landmarks:FindFirstChild(landmark.Id)
			if mark and mark:IsA("BasePart") then
				local gap = (origin - mark.Position).Magnitude
				if gap < distance then
					distance, spot = gap, i
				end
			end
		end
	end
	local frame = {
		Spot = spot,
		Id = id,
		When = os.time(),
		Light = math.floor(Lighting.ClockTime * 60) % 1440,
		Zone = zone,
		Location = if zone == 1 then vec(origin, 1) else { 0, 0, 0 },
		Camera = table.clone(camera),
		Filter = filter,
		Ground = rgb(colorOf(ground)),
		GroundY = if ground
			then math.clamp(math.round((ground.Position.Y - origin.Y) * 10), -2000, 0)
			else -53,
		Parts = {},
		Actors = {},
	}
	local seen: { [BasePart]: boolean } = {}
	local meshes = 0
	local facadeCache = {}
	local tan = math.tan(math.rad(camera[6]) / 2)
	-- Intersect a fixed grid of sight lines. Cost is independent of total city size.
	for _, y in { 0, 0.40, -0.42, 0.78, -0.82 } do
		for _, x in { 0, -0.52, 0.52, -0.96, 0.96, -1.38, 1.38 } do
			if #frame.Parts >= Rules.MaxParts then
				break
			end
			local direction = shot:VectorToWorldSpace(Vector3.new(x * tan, y * tan, -1).Unit) * 175
			local hit = workspace:Raycast(at, direction, geometry)
			if not hit or hit.Instance:IsA("Terrain") then
				continue
			end
			local part: BasePart? = hit.Instance
			if part and part.Transparency > 0.88 then
				part = facade(part, root, at, direction, facadeCache)
				if not part then
					local skip = RaycastParams.new()
					local ignored: { Instance } = { character :: Model, hit.Instance }
					for _ = 1, 3 do
						skip.FilterDescendantsInstances = ignored
						local behind = workspace:Raycast(at, direction, skip)
						if not behind or behind.Instance:IsA("Terrain") then
							break
						end
						local candidate = behind.Instance
						if not candidate:IsDescendantOf(root) or candidate.Transparency > 0.88 then
							table.insert(ignored, candidate)
						else
							part = candidate
							break
						end
					end
				end
			end
			if part and not seen[part] and part.Anchored then
				seen[part] = true
				local row = primitive(part, origin, meshes < 8)
				if row then
					table.insert(frame.Parts, row)
					if row[6] > 0 then
						meshes += 1
					end
				end
			end
		end
	end
	-- Silhouettes and skinny trunks can fall between grid rays. Fill remaining slots from the
	-- photographed frustum, with an occlusion ray and an explicit cap on overlap results.
	if #frame.Parts < Rules.MaxParts then
		local bounds = OverlapParams.new()
		bounds.FilterType = Enum.RaycastFilterType.Include
		bounds.FilterDescendantsInstances = { root }
		bounds.MaxParts = 900
		local found = workspace:GetPartBoundsInBox(
			shot * CFrame.new(0, 0, -115),
			Vector3.new(340, 180, 230),
			bounds
		)
		local ranked = {}
		for _, part in found do
			if seen[part] or not part.Anchored or part.Transparency > 0.80 then
				continue
			end
			local size = part.Size
			if size.Y < 0.65 or size.Magnitude < 1.2 or size.Magnitude > 260 then
				continue
			end
			local v = shot:PointToObjectSpace(part.Position)
			if
				v.Z >= -1
				or math.abs(v.X) > -v.Z * tan * 1.85
				or math.abs(v.Y) > -v.Z * tan * 1.05
			then
				continue
			end
			local score = math.min(size.Y * 1.7, size.Magnitude) / (-v.Z + 8)
			table.insert(ranked, { part = part, score = score })
		end
		table.sort(ranked, function(a, b)
			return a.score > b.score
		end)
		local used = {}
		for index, entry in ranked do
			if index > 80 or #frame.Parts >= Rules.MaxParts then
				break
			end
			local part = entry.part
			local model = part:FindFirstAncestorWhichIsA("Model") or part
			if (used[model] or 0) >= 5 then
				continue
			end
			local to = part.Position - at
			local hit = workspace:Raycast(at, to, geometry)
			if
				hit
				and hit.Distance < to.Magnitude - math.min(part.Size.Magnitude * 0.52, 8)
				and hit.Instance ~= part
				and not hit.Instance:IsDescendantOf(model)
			then
				continue
			end
			local row = primitive(part, origin, meshes < 8)
			if row then
				seen[part] = true
				used[model] = (used[model] or 0) + 1
				table.insert(frame.Parts, row)
				if row[6] > 0 then
					meshes += 1
				end
			end
		end
	end
	local candidates = Players:GetPlayers()
	table.sort(candidates, function(a, b)
		if a == p then
			return b ~= p
		elseif b == p then
			return false
		end
		return a.UserId < b.UserId
	end)
	for _, other in candidates do
		if #frame.Actors >= Rules.MaxActors then
			break
		end
		local c = other.Character
		local body = c and c:FindFirstChild("HumanoidRootPart")
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if
			not c
			or not body
			or not body:IsA("BasePart")
			or not h
			or h.Health <= 0
			or scope(other) ~= root
		then
			continue
		end
		local v = body.Position - origin
		local projected = shot:PointToObjectSpace(body.Position)
		if
			v.Magnitude > 90
			or projected.Z >= -0.05
			or math.abs(projected.X) > (-projected.Z * tan * 1.9 + 1)
			or math.abs(projected.Y) > (-projected.Z * tan + 2)
		then
			continue
		end
		local toward = body.Position - at
		wall.FilterDescendantsInstances = { character :: Model, c }
		local block = workspace:Raycast(at, toward, wall)
		if block and block.Distance < toward.Magnitude - 0.5 then
			continue
		end
		local _, yaw, _ = body.CFrame:ToOrientation()
		local pose = poses[other]
		local shirt, pants, look = clothing(c, body)
		table.insert(frame.Actors, {
			other.UserId,
			vec(v, 10),
			math.round(math.deg(yaw)),
			if pose and pose.untilTime > os.clock() then pose.index else 1,
			tint(c, "Head", Color3.fromRGB(210, 160, 122)),
			shirt,
			pants,
			look,
		})
	end
	return frame, "Saved"
end
return Scene
