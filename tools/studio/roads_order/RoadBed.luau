--!strict
-- Edit only. Every lowered column is inside the old paved footprint, at the measured grass ridge.
-- Original solid material and occupancy are written to ServerStorage before terrain is changed.
local Storage = game:GetService("ServerStorage")
local HTTP = game:GetService("HttpService")
local RoadBed = {}
local V = Vector3.new
local label = "SouthernPavementVoxels"
local cap = 80 / 255
local function region(span: any): Region3
	return Region3.new(V(span[2], -4, span[1]), V(span[3], 0, span[1] + 4))
end
local function surfaces(city: Instance): RaycastParams
	local roads = city.Roads
	local v3 = roads.CityV3
	local list: { Instance } = { v3.Asphalt }
	for _, g in { roads.Baked_Stage1, v3.VolgaBridge, v3.EnvironmentSurfaces } do
		for _, p in g:GetDescendants() do
			if p:IsA("BasePart") and (p.Name:match("^Asphalt") or p.Name == "BridgeDeck") then
				table.insert(list, p)
			end
		end
	end
	local r = RaycastParams.new()
	r.FilterType, r.FilterDescendantsInstances, r.RespectCanCollide =
		Enum.RaycastFilterType.Include, list, true
	return r
end
function RoadBed.levelPaint(city: Instance): number
	local r = surfaces(city)
	local function top(x: number, z: number): number?
		for _, d in
			{
				{ 0, 0 },
				{ 0.03, 0 },
				{ -0.03, 0 },
				{ 0, 0.03 },
				{ 0, -0.03 },
				{ 0.12, 0.12 },
				{
					-0.12,
					-0.12,
				},
			}
		do
			local hit = workspace:Raycast(V(x + d[1], 80, z + d[2]), V(0, -160, 0), r)
			-- A collision backing is recessed under a joint. Keep probing the visible wearing surface.
			if hit and hit.Instance.Name ~= "AsphaltSubgrade" then
				return hit.Position.Y
			end
		end
		return nil
	end
	local changed = 0
	for _, p in city.Roads.OrderEquipment.Paint:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		local edge = p.CFrame.LookVector * p.Size.Z / 2
		local a, b = p.Position - edge, p.Position + edge
		local mid = top(p.Position.X, p.Position.Z)
		local y0 = top(a.X, a.Z) or mid
		local y1 = top(b.X, b.Z) or mid
		assert(y0 and y1, "Нет покрытия под " .. p:GetFullName())
		local from, to = V(a.X, y0 + 0.034, a.Z), V(b.X, y1 + 0.034, b.Z)
		if math.abs(a.Y - from.Y) > 0.008 or math.abs(b.Y - to.Y) > 0.008 then
			local direction = to - from
			local center = (from + to) / 2
			p.Size = V(p.Size.X, p.Size.Y, direction.Magnitude)
			p.CFrame = CFrame.lookAt(center, center + direction)
			changed += 1
		end
	end
	return changed
end
local function archive(): Folder
	local root = Storage:FindFirstChild("_archive")
	if not root then
		root = Instance.new("Folder")
		root.Name = "_archive"
		root.Parent = Storage
	end
	local f = root:FindFirstChild(label)
	if f and f:IsA("Folder") then
		return f
	end
	local fresh = Instance.new("Folder")
	fresh.Name, fresh.Parent = label, root
	return fresh
end
-- At these five cul-de-sacs the last two studs blend into the unpaved parcel.
-- Finish the line before the cap, preserving the original city terrain beyond it.
local ends = {
	{ 1090, 1500, 0.1873899, 0.9822856, 24 },
	{ 290, 1530, 0.1744273, 0.9846701, 12 },
	{ 2320, 1540, -0.1900219, 0.9817799, 12 },
	{ -2145, 1490, -0.5263546, 0.8502651, 12 },
	{ -1450, 1580, 0.0322413, 0.9994801, 12 },
}
local joins = {
	{
		-665,
		{
			{ -1959, -1959 },
			{ -1715, -1712 },
			{ -1706, -1706 },
			{ -1235, -1232 },
			{ -1226, -1226 },
			{ -335, -332 },
			{ 415, 418 },
			{ 648, 652 },
			{ 654, 658 },
			{ 660, 663 },
			{ 1349, 1349 },
			{ 2050, 2053 },
			{ 2059, 2059 },
			{ 2325, 2328 },
		},
	},
	{
		-703,
		{
			{ -1716, -1716 },
			{ -1236, -1236 },
			{ -755, -752 },
			{ 195, 195 },
			{ 197, 197 },
			{ 199, 201 },
			{ 203, 205 },
			{ 631, 632 },
			{ 634, 634 },
			{ 639, 639 },
			{ 641, 643 },
			{ 645, 646 },
			{ 850, 853 },
			{ 1345, 1348 },
			{ 2329, 2329 },
		},
	},
}
local function supportJoins(city: Instance): number
	local asphalt = city.Roads.CityV3.Asphalt
	if asphalt:FindFirstChild("TramPlatformJoins") then
		return 0
	end
	local layer = Instance.new("Folder")
	layer.Name = "TramPlatformJoins"
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, { asphalt }, true
	local function hit(x: number, z: number): boolean
		return workspace:Raycast(V(x, 5, z), V(0, -7, 0), ray) ~= nil
	end
	for _, row in joins do
		local z = row[1]
		for _, interval in row[2] do
			local first: number? = nil
			for i = 0, (interval[2] - interval[1] + 2) * 8 do
				local x = interval[1] - 1 + i / 8
				if
					i < (interval[2] - interval[1] + 2) * 8
					and not hit(x, z)
					and hit(x, z - 0.16)
					and hit(x, z + 0.16)
				then
					first = first or x
				elseif first ~= nil then
					local p = Instance.new("Part")
					p.Name, p.Anchored, p.CanTouch, p.CastShadow =
						"AsphaltSubgrade", true, false, false
					p.Material, p.Color = Enum.Material.Asphalt, Color3.fromRGB(69, 69, 69)
					p.Size = V(x - first + 0.13, 0.14, 0.34)
					p.Position = V((x + first) / 2 - 0.063, 0.63, z)
					p.Parent = layer
					first = nil
				end
			end
		end
	end
	layer.Parent = asphalt
	return #layer:GetChildren()
end
function RoadBed.finish(city: Instance): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local backups = archive()
	local saved = backups:FindFirstChild("TerminalPaint") or Instance.new("Folder")
	saved.Name, saved.Parent = "TerminalPaint", backups
	local trimmed, archived = 0, 0
	for _, p in city.Roads.OrderEquipment.Paint:GetChildren() do
		if not p:IsA("BasePart") or (p.Name ~= "CenterSolid" and p.Name ~= "LaneDash") then
			continue
		end
		for _, k in ends do
			local origin, axis = V(k[1], p.Position.Y, k[2]), V(k[3], 0, k[4]).Unit
			local offset = p.Position - origin
			if
				math.abs(offset:Dot(V(-axis.Z, 0, axis.X))) > k[5]
				or math.abs(offset:Dot(axis)) > p.Size.Z / 2 + 5
			then
				continue
			end
			local edge = p.CFrame.LookVector * p.Size.Z / 2
			local a, b = p.Position - edge, p.Position + edge
			local da, db = (a - origin):Dot(axis), (b - origin):Dot(axis)
			if math.max(da, db) < -4.24 then
				continue
			end
			if math.min(da, db) > -4.48 then
				p.Parent = saved
				archived += 1
				break
			end
			local cut = a:Lerp(b, (-4.25 - da) / (db - da))
			if da > db then
				a = cut
			else
				b = cut
			end
			local copy = p:Clone()
			copy.Parent = saved
			local mid = (a + b) / 2
			p.Size = V(p.Size.X, p.Size.Y, (b - a).Magnitude)
			p.CFrame = CFrame.lookAt(mid, mid + b - a)
			trimmed += 1
			break
		end
	end
	return { trimmed = trimmed, archived = archived, supports = supportJoins(city) }
end
function RoadBed.install(city: Instance, spans: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local backup = archive()
	local terrain = workspace.Terrain
	local count = 0
	for _, s in spans do
		local name = string.format("R_%d_%d_%d", s[1], s[2], s[3])
		local bounds = region(s)
		local c = terrain:ReadVoxelChannels(
			bounds,
			4,
			{ "SolidMaterial", "SolidOccupancy", "LiquidOccupancy" }
		)
		local snapshot = backup:FindFirstChild(name) :: StringValue?
		local entry = if snapshot then HTTP:JSONDecode(snapshot.Value) else { span = s, old = {} }
		local dirtied = false
		for i = 1, #c.SolidOccupancy do
			local mat = c.SolidMaterial[i][1][1]
			local occupancy = c.SolidOccupancy[i][1][1]
			-- Earlier undisturbed grass has 0.506. Preserve it. The overfilled
			-- southern bed has 1.00, with a short transition to normal density.
			if
				mat == Enum.Material.Grass
				and occupancy > 0.51
				and c.LiquidOccupancy[i][1][1] == 0
			then
				local key = tostring(i)
				if entry.old[key] == nil then
					entry.old[key] = { mat.Name, occupancy }
				end
				c.SolidOccupancy[i][1][1] = cap
				dirtied = true
				count += 1
			end
		end
		if dirtied then
			if not snapshot then
				snapshot = Instance.new("StringValue")
				snapshot.Name = name
			end
			snapshot.Value = HTTP:JSONEncode(entry)
			snapshot.Parent = backup
			-- Only the solid occupancy channel is changed; water and materials retain their values.
			terrain:WriteVoxelChannels(
				bounds,
				4,
				{ SolidOccupancy = c.SolidOccupancy, SolidMaterial = c.SolidMaterial }
			)
		end
	end
	return {
		cells = count,
		paint = RoadBed.levelPaint(city),
		ends = RoadBed.finish(city),
		backup = backup:GetFullName(),
	}
end
function RoadBed.restore(): number
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local folder = archive()
	local cells = 0
	for _, v in folder:GetChildren() do
		if not v:IsA("StringValue") then
			continue
		end
		local entry = HTTP:JSONDecode(v.Value)
		local bounds = region(entry.span)
		local terrain = workspace.Terrain
		local channels = terrain:ReadVoxelChannels(bounds, 4, { "SolidMaterial", "SolidOccupancy" })
		local changed = false
		for k, old in entry.old do
			local i = assert(tonumber(k), "Неверный индекс voxel")
			if
				channels.SolidMaterial[i][1][1].Name == old[1]
				and math.abs(channels.SolidOccupancy[i][1][1] - cap) < 0.002
			then
				channels.SolidOccupancy[i][1][1] = old[2]
				changed = true
				cells += 1
			end
		end
		if changed then
			terrain:WriteVoxelChannels(
				bounds,
				4,
				{ SolidOccupancy = channels.SolidOccupancy, SolidMaterial = channels.SolidMaterial }
			)
		end
	end
	return cells
end
return RoadBed
