--!strict
local Tags = game:GetService("CollectionService")
local Http = game:GetService("HttpService")
local Garland = {}
local colors = {
	Color3.fromHex("EAB654"),
	Color3.fromHex("C86550"),
	Color3.fromHex("86C6B6"),
	Color3.fromHex("E6D29F"),
}
local function wire(group: Instance, a: Vector3, b: Vector3, r: number)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame =
		"Cord", Vector3.new(r, r, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b)
	p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(68, 79, 67)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
		true, false, false, false, false
	p.Parent = group
end
local function strand(parent: Instance, name: string, a: Vector3, b: Vector3, street: boolean)
	local group = Instance.new("Model")
	group.Name, group.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	local depth = if street then 0.65 else 0.24
	local mid = (a + b) / 2 - Vector3.yAxis * depth
	wire(group, a, mid, if street then 0.075 else 0.035)
	wire(group, mid, b, if street then 0.075 else 0.035)
	local count = if street then 9 else 5
	for i = 0, count - 1 do
		local t = (i + 0.4) / count
		local at = if t < 0.5 then a:Lerp(mid, 2 * t) else mid:Lerp(b, (t - 0.5) * 2)
		local bulb = Instance.new("Part")
		bulb.Name, bulb.Shape, bulb.Size, bulb.Position =
			"FestiveBulb",
			Enum.PartType.Ball,
			if street then Vector3.new(0.42, 0.54, 0.42) else Vector3.new(0.18, 0.25, 0.18),
			at - Vector3.yAxis * (if street then 0.17 else 0.09)
		bulb.Material, bulb.Color = Enum.Material.Neon, colors[1 + i % #colors]
		bulb.Anchored, bulb.CanCollide, bulb.CanTouch, bulb.CanQuery, bulb.CastShadow =
			true, false, false, false, false
		bulb.Parent = group
	end
	group.Parent = parent
end
function Garland.windows(city: Instance, decor: Instance, center: Vector3): number
	local meshes = Tags:GetTagged("SamaraHomeGlazing")
	local good = {}
	for _, p in meshes do
		if p:IsA("MeshPart") and p:IsDescendantOf(city) then
			table.insert(good, p)
		end
	end
	table.sort(good, function(a, b)
		return (a.Position - center).Magnitude < (b.Position - center).Magnitude
	end)
	local n, occupied = 0, {}
	for _, mesh in good do
		if n >= 22 then
			break
		end
		local owner = mesh:FindFirstAncestorWhichIsA("Model")
		if owner and occupied[owner] then
			continue
		end
		local json = mesh:GetAttribute("EveningPanes")
		if type(json) ~= "string" then
			continue
		end
		local ok, cells = pcall(Http.JSONDecode, Http, json)
		if not ok or type(cells) ~= "table" or not cells[1] then
			continue
		end
		local cell = cells[1]
		local v = Vector3.new(cell[1], cell[2], cell[3]) * mesh.Size
		local right = Vector3.new(cell[4], cell[5], cell[6]) * mesh.Size
		local up = Vector3.new(cell[7], cell[8], cell[9]) * mesh.Size
		if right.Magnitude < 1 or up.Magnitude < 1 or right:Cross(up).Magnitude < 0.01 then
			continue
		end
		local normal = right:Cross(up).Unit
		if normal:Dot(v) < 0 then
			normal = -normal
		end
		local top = v + up * 0.43 + normal * 0.14
		strand(
			decor,
			"WindowGarland",
			mesh.CFrame:PointToWorldSpace(top - right * 0.49),
			mesh.CFrame:PointToWorldSpace(top + right * 0.49),
			false
		)
		if owner then
			occupied[owner] = true
		end
		n += 1
	end
	return n
end
function Garland.streets(city: Instance, decor: Instance, center: Vector3): number
	local lamps = {}
	for _, v in city:GetDescendants() do
		if not v:IsA("Model") then
			continue
		end
		local id = v.Name:lower()
		if
			not (
				id:find("lamppost", 1, true)
				or id:find("lamp_post", 1, true)
				or id:find("streetlamp", 1, true)
				or id:find("streetlight", 1, true)
				or id:find("light_pole", 1, true)
				or id:find("street_light", 1, true)
				or id:find("street_lamp", 1, true)
			)
		then
			continue
		end
		local cf, sz = v:GetBoundingBox()
		if sz.Y >= 7 and sz.Y < 45 and math.max(sz.X, sz.Z) < sz.Y * 1.1 then
			table.insert(lamps, cf.Position + Vector3.yAxis * (sz.Y * 0.39))
		end
	end
	table.sort(lamps, function(a, b)
		return (a - center).Magnitude < (b - center).Magnitude
	end)
	local used, n = {}, 0
	local line = RaycastParams.new()
	line.RespectCanCollide = true
	for i, a in lamps do
		if n >= 16 then
			break
		end
		if used[i] then
			continue
		end
		local best: number? = nil
		local distance = 73
		for j = i + 1, math.min(i + 35, #lamps) do
			local b = lamps[j]
			local d = (b - a).Magnitude
			if not used[j] and d > 13 and d < distance and math.abs(a.Y - b.Y) < 2.5 then
				local unit = (b - a).Unit
				if not workspace:Raycast(a + unit * 2, (b - a) - unit * 4, line) then
					best, distance = j, d
				end
			end
		end
		if best then
			used[i], used[best] = true, true
			strand(decor, "StreetGarland", a, lamps[best], true)
			n += 1
		end
	end
	return n
end
return Garland
