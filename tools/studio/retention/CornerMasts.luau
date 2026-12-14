--!strict
-- Keep each imported sign face and each working signal. Move their existing assemblies onto
-- shared street corners. Signal bindings depend on model identity and JunctionId.
local Corners = {}
local function horizontal(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
local function survey(entry: Model, head: boolean): any
	local pivot, size = entry:GetBoundingBox()
	local mast = entry:FindFirstChild("Mast")
	local face = entry:FindFirstChild("Housing") or entry:FindFirstChild("Visual", true)
	return {
		model = entry,
		head = head,
		ground = if mast and mast:IsA("BasePart")
			then mast.Position.Y - mast.Size.X / 2
			else pivot.Y - size.Y / 2,
		anchor = if mast and mast:IsA("BasePart")
			then horizontal(mast.Position)
			else horizontal(pivot.Position),
		facing = if face and face:IsA("BasePart")
			then horizontal(face.CFrame.LookVector)
			else horizontal(pivot.LookVector),
		top = pivot.Y + size.Y / 2,
	}
end
local function pole(parent: Instance, base: Vector3, height: number)
	local p = Instance.new("Part")
	p.Name, p.Size, p.Shape = "SharedMast", Vector3.new(height, 0.92, 0.92), Enum.PartType.Cylinder
	p.CFrame = CFrame.new(base + Vector3.yAxis * height / 2) * CFrame.Angles(0, 0, math.pi / 2)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Material, p.Color, p.Parent = Enum.Material.Metal, Color3.fromRGB(118, 129, 130), parent
end
local function anchorSets(rows: { any }): { any }
	table.sort(rows, function(a, b)
		if a.head ~= b.head then
			return a.head
		end
		return a.model.Name < b.model.Name
	end)
	local points = { rows[1] }
	while #points < 3 do
		local selected = nil
		local farthest = 0.01
		for _, entry in rows do
			local distance = math.huge
			for _, item in points do
				distance = math.min(distance, (entry.anchor - item.anchor).Magnitude)
			end
			if distance > farthest then
				selected, farthest = entry, distance
			end
		end
		if not selected then
			break
		end
		table.insert(points, selected)
	end
	local grouped = {}
	for i, point in points do
		grouped[i] = { at = point, rows = {} }
	end
	for _, entry in rows do
		local chosen, distance = 1, math.huge
		for i, item in points do
			local nextDistance = (entry.anchor - item.anchor).Magnitude
			if nextDistance < distance then
				chosen, distance = i, nextDistance
			end
		end
		table.insert(grouped[chosen].rows, entry)
	end
	return grouped
end
local function join(group: any, layer: Instance, archive: Instance, report: any)
	if #group.rows < 2 then
		return
	end
	local site = group.at
	local base = site.anchor + Vector3.yAxis * site.ground
	local slots = {}
	local height = 0
	for _, row in group.rows do
		local m = row.model
		local transport = m:GetAttribute("SignalGroup")
		local isPed = transport == "Pedestrian"
		local level = if row.head then (if isPed then 6.1 else 10.4) else 9.4
		for _ = 1, #group.rows + 1 do
			local clear = true
			for _, used in slots do
				if
					math.abs(level - used.level) < 3.4
					and (not row.head or row.facing:Dot(used.face) > 0.45)
				then
					clear = false
					break
				end
			end
			if clear then
				break
			end
			level += 3.55
		end
		table.insert(slots, { level = level, face = row.facing })
		local target = base + Vector3.yAxis * level
		local centre = if row.head then (m.Housing :: BasePart).Position.Y else row.top - 1.45
		local move = site.anchor - row.anchor + Vector3.yAxis * (target.Y - centre)
		m:PivotTo(m:GetPivot() + move)
		if row.camera then
			row.camera:PivotTo(row.camera:GetPivot() + move)
			report.cameraBrackets += 1
		end
		if row.head then
			for _, name in { "Mast", "Foot" } do
				local old = m:FindFirstChild(name)
				if old then
					old:SetAttribute("OriginalMount", m.Name)
					old.Parent = archive
				end
			end
			report.signalHeads += 1
		else
			report.signFaces += 1
		end
		height = math.max(height, level - 0.4)
		m:SetAttribute("SharedCornerMast", true)
	end
	pole(layer, base, height)
	report.masts += 1
	report.replaced += #group.rows - 1
end
function Corners.install(city: Instance, layer: Instance, archive: Instance): any
	local equipment = city.Roads.OrderEquipment
	local junctions = {}
	for _, j in equipment.Junctions:GetChildren() do
		local at = j:GetAttribute("At")
		if typeof(at) == "Vector3" then
			table.insert(junctions, { pos = horizontal(at), id = j.Name })
		end
	end
	assert(#junctions == 18, "Junction positions missing")
	local corners = {}
	local cameras = {}
	for _, m in equipment.Cameras:GetChildren() do
		if m:IsA("Model") and m:FindFirstChild("Mount") and not m:FindFirstChild("Mast") then
			table.insert(cameras, m)
		end
	end
	for _, typeName in { "Heads", "Signs" } do
		for _, m in equipment[typeName]:GetChildren() do
			if not m:IsA("Model") then
				continue
			end
			local row = survey(m, typeName == "Heads")
			if row.head and (m:GetAttribute("SignalGroup") or ""):find("^Vehicle") then
				for _, camera in cameras do
					if (horizontal(camera.Mount.Position) - row.anchor).Magnitude < 1.45 then
						row.camera = camera
						break
					end
				end
			end
			local chosen = nil
			local distance = 69
			for _, j in junctions do
				local gap = (j.pos - row.anchor).Magnitude
				if gap < distance and (not row.head or m:GetAttribute("JunctionId") == j.id) then
					chosen, distance = j, gap
				end
			end
			if not chosen then
				continue
			end
			local rel = row.anchor - chosen.pos
			local key = chosen.id
				.. (if rel.X < 0 then "W" else "E")
				.. (if rel.Z < 0 then "N" else "S")
			corners[key] = corners[key] or {}
			table.insert(corners[key], row)
		end
	end
	local report = {
		surveyed = 0,
		adjusted = 0,
		masts = 0,
		replaced = 0,
		signFaces = 0,
		signalHeads = 0,
		cameraBrackets = 0,
		maximumBefore = 0,
		maximumAfter = 0,
	}
	for _, rows in corners do
		report.surveyed += 1
		report.maximumBefore = math.max(report.maximumBefore, #rows)
		if #rows > 3 then
			report.adjusted += 1
			local groups = anchorSets(rows)
			for _, group in groups do
				join(group, layer, archive, report)
			end
			report.maximumAfter = math.max(report.maximumAfter, #groups)
		else
			report.maximumAfter = math.max(report.maximumAfter, #rows)
		end
	end
	return report
end
return Corners
