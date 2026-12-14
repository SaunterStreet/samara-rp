--!strict
-- Extend existing zebra stripes only over open asphalt, up to the curb of the same crossing.
local Ends = {}
local function key(x: number, z: number): string
	return math.floor(x / 24) .. "_" .. math.floor(z / 24)
end
local function indexPart(bins: any, p: BasePart)
	local s = p.Size * 0.5
	local x = p.CFrame.RightVector * s.X
	local z = p.CFrame.LookVector * s.Z
	local dx, dz = math.abs(x.X) + math.abs(z.X), math.abs(x.Z) + math.abs(z.Z)
	for i = math.floor((p.Position.X - dx - 2) / 24), math.floor((p.Position.X + dx + 2) / 24) do
		for j = math.floor((p.Position.Z - dz - 2) / 24), math.floor((p.Position.Z + dz + 2) / 24) do
			local id = i .. "_" .. j
			bins[id] = bins[id] or {}
			table.insert(bins[id], p)
		end
	end
end
local function overlaps(p: BasePart, at: Vector3, other: BasePart): boolean
	local r, f = p.CFrame.RightVector, p.CFrame.LookVector
	local a, b = other.CFrame.RightVector, other.CFrame.LookVector
	local delta = at - other.Position
	for _, axis in { r, f, a, b } do
		local one = math.abs(axis:Dot(r)) * p.Size.X * 0.5 + math.abs(axis:Dot(f)) * p.Size.Z * 0.5
		local two = math.abs(axis:Dot(a)) * other.Size.X * 0.5
			+ math.abs(axis:Dot(b)) * other.Size.Z * 0.5
		if math.abs(delta:Dot(axis)) > one + two + 0.06 then
			return false
		end
	end
	return true
end
function Ends.extend(
	eq: Instance,
	city: Instance,
	stripes: { BasePart },
	supported: any,
	height: any,
	areas: any,
	conflict: any
): any
	local bins = {}
	local q = table.clone(stripes)
	for _, p in eq.Paint:GetChildren() do
		if p:IsA("BasePart") then
			indexPart(bins, p)
		end
	end
	for _, p in eq.LaneArrows:GetDescendants() do
		if p:IsA("BasePart") then
			indexPart(bins, p)
		end
	end
	-- The owner and the old bridge also have independent, retained markings.
	for _, parent in { city.Roads.CityV3.VolgaBridge, city.Roads.Baked_Stage1 } do
		for _, p in parent:GetDescendants() do
			if
				p:IsA("BasePart")
				and p.Transparency < 0.95
				and (
					p.Name:find("Line")
					or p.Name:find("Zebra")
					or p.Name:find("Divider")
					or p.Name:find("Mark")
					or p.Name:find("Dash")
				)
			then
				indexPart(bins, p)
			end
		end
	end
	local added = 0
	for _, p in q do
		local side = p.CFrame.RightVector
		local nearby = {}
		for _, s in q do
			local d = s.Position - p.Position
			if
				s ~= p
				and d.Magnitude < 9
				and math.abs(d:Dot(p.CFrame.LookVector)) < 0.65
				and math.abs(s.CFrame.LookVector:Dot(p.CFrame.LookVector)) > 0.985
			then
				local k = d:Dot(side)
				if math.abs(k) > 2.4 and math.abs(k) < 5.25 then
					nearby[if k < 0 then -1 else 1] = math.abs(k)
				end
			end
		end
		if nearby[-1] and nearby[1] or not nearby[-1] and not nearby[1] then
			continue
		end
		if p.Size.Z < 4.9 or p.Size.Z > 9 then
			continue
		end
		local sign = if nearby[-1] then 1 else -1
		local step = nearby[-sign]
		for i = 1, 3 do
			local offset = side * step * sign * i
			local pos = p.Position + offset
			if math.abs(pos.Z + 684) < 19 and pos.X > -2000 and pos.X < 2460 then
				break
			end
			local gap = step - (p.Size.X / 2)
			-- The path across the gap must stay paved too; a narrow traffic island must interrupt the zebra.
			if
				not supported(p, offset)
				or not supported(p, offset - side * gap * 0.5 * sign)
				or conflict(p, offset, areas)
			then
				break
			end
			local occupied = false
			for _, s in bins[key(pos.X, pos.Z)] or {} do
				if overlaps(p, pos, s) then
					occupied = true
					break
				end
			end
			if occupied then
				break
			end
			local h = height(pos)
			if not h then
				break
			end
			local stripe = p:Clone()
			stripe.CFrame += Vector3.new(offset.X, h + 0.034 - stripe.Position.Y, offset.Z)
			stripe.Parent = eq.Paint
			indexPart(bins, stripe)
			table.insert(stripes, stripe)
			added += 1
		end
	end
	return { added = added }
end
return Ends
