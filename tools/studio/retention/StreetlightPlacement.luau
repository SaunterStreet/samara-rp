--!strict
-- Ground-oriented optics beside tall walls, measured from the imported hull.
-- User-built lamps remain in their original folders. Missing functional markers
-- are placed with the ordinary hand-built city marker contract.
local Placement = {}
local WALL_REACH = 29
local MIN_WALL_HEIGHT = 40
type Hull = { cf: CFrame, half: Vector3 }
local function hull(model: Model): Hull?
	local pivot = model:GetPivot()
	local lo, hi = Vector3.one * 1e6, Vector3.one * -1e6
	for _, p in model:GetChildren() do
		if not p:IsA("MeshPart") or p.Transparency >= 1 or p:GetAttribute("PaletteMesh") then
			continue
		end
		local cf = pivot:ToObjectSpace(p.CFrame)
		local half = p.Size * 0.5
		local extent = cf.RightVector:Abs() * half.X
			+ cf.UpVector:Abs() * half.Y
			+ cf.LookVector:Abs() * half.Z
		lo = lo:Min(cf.Position - extent)
		hi = hi:Max(cf.Position + extent)
	end
	if hi.Y <= lo.Y then
		return nil
	end
	return { cf = pivot * CFrame.new((lo + hi) * 0.5), half = (hi - lo) * 0.5 }
end
local function cutoff(at: Vector3, hulls: { Hull }): boolean
	for _, bounds in hulls do
		local localAt = bounds.cf:PointToObjectSpace(at)
		if
			bounds.half.Y * 2 < MIN_WALL_HEIGHT
			or localAt.Y < -bounds.half.Y - 4
			or localAt.Y > bounds.half.Y - 12
		then
			continue
		end
		local dx = math.max(0, math.abs(localAt.X) - bounds.half.X)
		local dz = math.max(0, math.abs(localAt.Z) - bounds.half.Z)
		if dx * dx + dz * dz <= WALL_REACH * WALL_REACH then
			return true
		end
	end
	return false
end
local function lampMarker(folder: Instance, id: string, point: Vector3): Part
	local old = folder:FindFirstChild("Streetlight_" .. id)
	if old then
		assert(old:IsA("Part") and old:GetAttribute("Id") == id, "Streetlight marker name occupied")
		return old
	end
	local p = Instance.new("Part")
	p.Name, p.Size, p.Position = "Streetlight_" .. id, Vector3.one * 0.4, point
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Transparency =
		true, false, false, false, false, 1
	p:SetAttribute("Id", id)
	p.Parent = folder
	return p
end
function Placement.apply(city: Instance, dry: boolean)
	local markers = city:FindFirstChild("Markers")
	local folder = markers and markers:FindFirstChild("Streetlight")
	local summary = { count = 0, cutoff = 0, supplemental = 0, added = 0 }
	if not folder then
		return summary
	end
	local buildings: { Hull } = {}
	local places: { Vector3 } = {}
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(places, p.Position)
		end
	end
	for _, zone in city:GetChildren() do
		local cityV3 = zone:FindFirstChild("CityV3")
		if cityV3 then
			for _, m in cityV3:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("CityBuilding") == true then
					local box = hull(m)
					if box then
						table.insert(buildings, box)
					end
				end
			end
		end
	end
	for _, zoneName in { "Center", "ClaudeFix" } do
		local zone = city:FindFirstChild(zoneName)
		if not zone then
			continue
		end
		for _, model in zone:GetDescendants() do
			if
				not model:IsA("Model")
				or (model.Name ~= "street_lamp_01" and model.Name ~= "In_Moscow_Lamp_Post")
			then
				continue
			end
			local box = hull(model)
			if not box then
				continue
			end
			local origin = box.cf.Position
			local height = (
				box.cf.RightVector:Abs() * box.half.X
				+ box.cf.UpVector:Abs() * box.half.Y
				+ box.cf.LookVector:Abs() * box.half.Z
			).Y * 2
			local point = origin + Vector3.yAxis * (height * 0.38)
			local nearby = false
			for _, previous in places do
				local dx, dz = point.X - previous.X, point.Z - previous.Z
				if dx * dx + dz * dz < 6 * 6 and math.abs(previous.Y - point.Y) < 7 then
					nearby = true
					break
				end
			end
			if not nearby then
				table.insert(places, point)
				summary.added += 1
				if not dry then
					local id = string.format(
						"OwnerLamp_%d_%d",
						math.round(point.X * 10),
						math.round(point.Z * 10)
					)
					lampMarker(folder, id, point)
				end
			end
		end
	end
	for _, p in folder:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		summary.count += 1
		if string.match(p.Name, "^Streetlight_OwnerLamp_") then
			summary.supplemental += 1
		end
		local down = cutoff(p.Position, buildings)
		if down then
			summary.cutoff += 1
		end
		if not dry then
			p:SetAttribute("FacadeCutoff", if down then true else nil)
		end
	end
	return summary
end
return table.freeze(Placement)
