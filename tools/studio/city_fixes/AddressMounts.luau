--!strict
local Geometry = require(script.Parent.FacadeGeometry)
local Sightline = require(script.Parent.SignSightline)
local Address = {}
local masonry: { [string]: { [string]: boolean } } = {}
local function set(source: string, names: { string })
	local ids = {}
	for _, n in names do
		ids[n] = true
	end
	masonry[source] = ids
end
set("Center_Merchant_Brick", { "F_00", "F_01", "F_02" })
for _, source in { "Center_Stalinka_Avenue", "Center_Stalinka_Corner", "Center_Merchant_Corner" } do
	set(source, { "F_01", "F_03" })
end
set("Night_house_wood_gable_Sand", { "F_00" })
set("Night_house_wood_old", { "F_02" })
set("Night_house_brick", { "F_00" })
set("Night_house_wood_ornate", { "F_00", "F_07" })
set("In_Soviet_Summer_Cottage_Dacha", { "F_02" })
set("Night_house_dacha_Sage", { "F_02", "F_07" })
set("panel-9-box", { "F_00", "F_01", "F_02", "F_03" })
set("panel-9-pivdennyy", { "F_00" })
set("In_House_Aparment_Russia", { "F_00" })
local shifts = {}
for _, x in
	{ 0, -2, 2, -4, 4, -7, 7, -10, 10, -14, 14, -18, 18, -22, 22, -28, 28, -34, 34, -42, 42 }
do
	for _, y in { 0, 1.0, -1.0, 2.1, -2.1, 3.25, -3.25, 4.6, 5.85, 7.2, 8.5, 10.0 } do
		table.insert(shifts, { x, y, math.abs(x) * 0.57 + math.abs(y) * 0.83 })
	end
end
table.sort(shifts, function(a, b)
	return a[3] < b[3]
end)
local function wall(id: string?, name: string): boolean
	local allowed = masonry[id or ""]
	return not allowed or allowed[name:sub(1, 4)] == true
end
local function suitable(
	parts: { MeshPart },
	source: string,
	cf: CFrame,
	size: Vector3,
	floor: number,
	door: CFrame?
): boolean
	if door then
		local p = door:PointToObjectSpace(cf.Position)
		if math.abs(p.Z) < 2.0 and math.abs(p.X) < 3.0 + size.X / 2 and p.Y - size.Y / 2 < 9.0 then
			return false
		end
	end
	local n = cf.ZVector
	for _, offset in
		{
			Vector2.zero,
			Vector2.new(-0.44, -0.40),
			Vector2.new(0.44, -0.40),
			Vector2.new(-0.44, 0.40),
			Vector2.new(0.44, 0.40),
		}
	do
		local pt = cf:PointToWorldSpace(Vector3.new(size.X * offset.X, size.Y * offset.Y, 0))
		local hit = Geometry.ray(parts, pt + n * 1.0, -n, 2.3)
		if not hit or not wall(source, hit.part.Name) then
			return false
		end
		local depth = (pt - hit.position):Dot(n)
		if depth < 0.075 or depth > 0.58 then
			return false
		end
	end
	return Sightline.clear(parts, cf, size, floor)
end

local function grade(lot: Model, plate: BasePart, door: CFrame?): number
	if door then
		return door.Y
	end
	local approach = lot:FindFirstChild("Подход")
	if approach and approach:IsA("BasePart") then
		return approach.Position.Y + approach.Size.Y / 2
	end
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Include
	q.FilterDescendantsInstances = { workspace.Terrain, workspace.City.Roads }
	local hit = workspace:Raycast(plate.Position + Vector3.yAxis * 30, -Vector3.yAxis * 85, q)
	return if hit then hit.Position.Y else 0.15
end

function Address.fit(lot: Model, plate: BasePart): (CFrame?, Vector3?)
	local parts = Geometry.skin(lot)
	local prior = plate.CFrame
	local source = lot:GetAttribute("PaletteSource")
	local details = plate.Parent
	local door = details:GetAttribute("WallFrame")
	if typeof(door) ~= "CFrame" then
		door = nil
	end
	local floor = grade(lot, plate, door)
	if suitable(parts, source, prior, plate.Size, floor, door) then
		return prior, plate.Size
	end
	local widths = if plate.Size.X > 4.0 then { plate.Size.X, 6.4, 5.25, 4.4 } else { plate.Size.X }
	for _, width in widths do
		local size =
			Vector3.new(width, if width > 3 and width < 5 then 1.6 else plate.Size.Y, plate.Size.Z)
		for _, shift in shifts do
			local seed = prior:PointToWorldSpace(Vector3.new(shift[1], shift[2], 0))
			if seed.Y - size.Y / 2 < floor + 2.45 then
				continue
			end
			local hit = Geometry.ray(parts, seed + prior.ZVector * 27, -prior.ZVector, 48)
			if not hit or not wall(source, hit.part.Name) then
				continue
			end
			for _, offset in { 0.18, 0.36 } do
				local cf = prior.Rotation + (hit.position + prior.ZVector * offset)
				if suitable(parts, source, cf, size, floor, door) then
					return cf, size
				end
			end
		end
	end
	-- A carved timber street frontage can be entirely windows and a low roof.
	-- Mount a corner address on the nearest solid return, facing along the street.
	for _, width in if plate.Size.X > 4 then { 6.4, 5.25, 4.4 } else { plate.Size.X } do
		local size =
			Vector3.new(width, if width > 3 and width < 5 then 1.6 else plate.Size.Y, plate.Size.Z)
		for _, inset in { 0, 2.5, 5, 8, 12, 16, 20, 25, 30 } do
			for _, y in { 5.5, 7.1, 4.1, 8.7, 9.95, 3.6, 11.3 } do
				for _, side in { 1, -1 } do
					local out = prior.RightVector * side
					local seed = prior.Position - prior.ZVector * inset
					seed = Vector3.new(seed.X, floor + y, seed.Z)
					local h = Geometry.ray(parts, seed + out * 65, -out, 125)
					if not h or not wall(source, h.part.Name) then
						continue
					end
					local n = h.normal * Vector3.new(1, 0, 1)
					if n.Magnitude < 0.6 or n.Unit:Dot(out) < 0.85 then
						continue
					end
					n = n.Unit
					local cf = CFrame.fromMatrix(
						h.position + n * 0.19,
						Vector3.new(n.Z, 0, -n.X),
						Vector3.yAxis,
						n
					)
					if suitable(parts, source, cf, size, floor, door) then
						return cf, size
					end
				end
			end
		end
	end
	return nil, nil
end

-- Precomputed proposals from Studio Play save an additional exhaustive search in Edit.
-- Every candidate still needs a geometric check against the currently installed shell.
function Address.install(city: Instance, rows: any, proposals: any): any
	assert(
		city == workspace.City and not game:GetService("RunService"):IsRunning(),
		"Требуется Edit"
	)
	local result: any = { checked = 0, changed = 0, compact = 0, errors = {} }
	for _, r in rows do
		if not r.number then
			continue
		end
		local lot = Geometry.lot(city, r)
		local details = lot and lot:FindFirstChild("FacadeDetails")
		local plate = details and details:FindFirstChild("AddressPlate")
		if not lot or not plate or not plate:IsA("BasePart") then
			table.insert(
				result.errors,
				{ r.zone, r.name, "Нет адресной таблички" }
			)
			continue
		end
		local key = r.zone .. "/" .. r.name
		local proposed = proposals[key]
		local cf, size = plate.CFrame, plate.Size
		if proposed and proposed[3] == lot:GetAttribute("PaletteSource") then
			cf = cf.Rotation + Vector3.new(proposed[4], proposed[5], proposed[6])
			local w = proposed[7]
			size = Vector3.new(w, if w > 3 and w < 5 then 1.6 else size.Y, size.Z)
		end
		local door = details:GetAttribute("WallFrame")
		if typeof(door) ~= "CFrame" then
			door = nil
		end
		if
			not suitable(
				Geometry.skin(lot),
				lot:GetAttribute("PaletteSource"),
				cf,
				size,
				grade(lot, plate, door),
				door
			)
		then
			cf, size = Address.fit(lot, plate)
		end
		if not cf or not size then
			table.insert(
				result.errors,
				{ r.zone, r.name, "Нет свободного простенка" }
			)
			continue
		end
		result.checked += 1
		if
			(cf.Position - plate.Position).Magnitude >= 0.012
			or (size - plate.Size).Magnitude >= 0.01
		then
			plate.CFrame, plate.Size = cf, size
			result.changed += 1
		end
		if r.corner and size.X < 7 then
			result.compact += 1
		end
	end
	Geometry.release()
	return result
end

function Address.review(city: Instance, rows: any, write: boolean): any
	assert(
		city == workspace.City and (not write or not game:GetService("RunService"):IsRunning()),
		"Запись возможна только в Edit"
	)
	local report: any = { checked = 0, unchanged = 0, changed = {}, failures = {} }
	for _, r in rows do
		if not r.number then
			continue
		end
		local lot = Geometry.lot(city, r)
		local folder = lot and lot:FindFirstChild("FacadeDetails")
		local plate = folder and folder:FindFirstChild("AddressPlate")
		if not lot or not plate or not plate:IsA("BasePart") then
			table.insert(report.failures, { r.zone, r.name, "Нет адреса" })
			continue
		end
		local cf, size = Address.fit(lot, plate)
		report.checked += 1
		if not cf or not size then
			table.insert(
				report.failures,
				{ r.zone, r.name, "Нет свободного простенка" }
			)
			continue
		end
		if
			(cf.Position - plate.Position).Magnitude < 0.012
			and (size - plate.Size).Magnitude < 0.01
		then
			report.unchanged += 1
			continue
		end
		table.insert(
			report.changed,
			{ r.zone, r.name, lot:GetAttribute("PaletteSource"), cf.X, cf.Y, cf.Z, size.X }
		)
		if write then
			plate.CFrame, plate.Size = cf, size
		end
	end
	Geometry.release()
	return report
end
return Address
