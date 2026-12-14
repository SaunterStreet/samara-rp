--!strict
-- Studio geometry audit. The rays intersect uploaded source triangles;
-- MeshPart collision fidelity and manual building collision boxes are irrelevant.
local Assets = game:GetService("AssetService")
local Survey = {}
type Piece = {
	mesh: EditableMesh,
	objectFromModel: CFrame,
	inverseSize: Vector3,
	lo: Vector3,
	hi: Vector3,
	name: string,
}
local function crossSection(pieces: { Piece }, axisName: string, spacing: number)
	local lateral = if axisName == "Z" then Vector3.xAxis else Vector3.zAxis
	local axis = if axisName == "Z" then Vector3.zAxis else Vector3.xAxis
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in pieces do
		lo, hi = lo:Min(p.lo), hi:Max(p.hi)
	end
	local minU, maxU = lo:Dot(lateral), hi:Dot(lateral)
	local minD, maxD = lo:Dot(axis), hi:Dot(axis)
	local nx, ny = math.ceil((maxU - minU) / spacing), math.ceil((hi.Y - lo.Y) / spacing)
	local dx, dy = (maxU - minU) / nx, (hi.Y - lo.Y) / ny
	local start = lateral * minU + Vector3.yAxis * lo.Y + axis * (maxD + 1)
	local rays = {}
	for _, p in pieces do
		local c, inv = p.objectFromModel, p.inverseSize
		table.insert(rays, {
			mesh = p.mesh,
			origin = c:PointToWorldSpace(start) * inv,
			dx = c:VectorToWorldSpace(lateral * dx) * inv,
			dy = c:VectorToWorldSpace(Vector3.yAxis * dy) * inv,
			ray = c:VectorToWorldSpace(-axis * (maxD - minD + 2)) * inv,
			l = (p.lo:Dot(lateral) - minU) / dx,
			r = (p.hi:Dot(lateral) - minU) / dx,
			b = (p.lo.Y - lo.Y) / dy,
			t = (p.hi.Y - lo.Y) / dy,
		})
	end
	local rows = {}
	for y = 1, ny do
		local row, previous, count = {}, nil, 0
		for x = 1, nx do
			local u, v = x - 0.5, y - 0.5
			local hit = false
			for _, p in rays do
				if
					u >= p.l
					and u <= p.r
					and v >= p.b
					and v <= p.t
					and p.mesh:RaycastLocal(p.origin + p.dx * u + p.dy * v, p.ray)
				then
					hit = true
					break
				end
			end
			if hit ~= previous and count > 0 then
				table.insert(row, if previous then count else -count)
				count = 0
			end
			count += 1
			previous = hit
		end
		table.insert(row, if previous then count else -count)
		table.insert(rows, row)
	end
	return {
		width = nx,
		height = ny,
		origin = { minU, lo.Y },
		step = { dx, dy },
		axis = axisName,
		rows = rows,
	}
end
function Survey.project(model: Model, axisName: string, spacing: number?)
	assert(game:GetService("RunService"):IsStudio(), "Use Studio to inspect the source mesh")
	assert(axisName == "X" or axisName == "Z", "Axis must be X or Z")
	local step = spacing or 0.28
	assert(step >= 0.1 and step <= 2, "Sample spacing must be 0.1–2 studs")
	local pivot = model:GetPivot()
	local pieces: { Piece } = {}
	local ok, result = pcall(function()
		for _, part in model:GetChildren() do
			if
				not part:IsA("MeshPart")
				or part.Transparency >= 1
				or part:GetAttribute("PaletteMesh")
			then
				continue
			end
			local mesh = Assets:CreateEditableMeshAsync(part.MeshContent)
			assert(mesh, "Editable mesh memory limit on " .. part:GetFullName())
			local t, h = pivot:ToObjectSpace(part.CFrame), part.Size * 0.5
			local extent = t.RightVector:Abs() * h.X
				+ t.UpVector:Abs() * h.Y
				+ t.LookVector:Abs() * h.Z
			table.insert(pieces, {
				mesh = mesh,
				objectFromModel = part.CFrame:ToObjectSpace(pivot),
				inverseSize = part.MeshSize / part.Size,
				lo = t.Position - extent,
				hi = t.Position + extent,
				name = part.Name,
			})
		end
		assert(#pieces > 0, "No source facade mesh found in " .. model:GetFullName())
		return crossSection(pieces, axisName, step)
	end)
	for _, p in pieces do
		p.mesh:Destroy()
	end
	if not ok then
		error(tostring(result), 2)
	end
	return result
end
-- Candidate rectangles are narrow voids flanked by geometry in the scan. Review
-- balconies, eaves and doors before inserting an interior backing.
function Survey.findSlits(section: any): { any }
	local grid = {}
	for y, runs in section.rows do
		local row = buffer.create(section.width)
		local x = 0
		for _, n in runs do
			if n > 0 then
				buffer.fill(row, x, 1, n)
			end
			x += math.abs(n)
		end
		grid[y] = row
	end
	local suspects = {}
	for _, vertical in { true, false } do
		local across = if vertical then section.width else section.height
		local along = if vertical then section.height else section.width
		local acrossStep = if vertical then section.step[1] else section.step[2]
		local alongStep = if vertical then section.step[2] else section.step[1]
		local active = {}
		local function finish(v: any, last: number)
			if (last - v.start + 1) * alongStep < 2.1 then
				return
			end
			local u0, v0, u1, v1 = v.l, v.start, v.r, last
			if not vertical then
				u0, v0, u1, v1 = v0, u0, v1, u1
			end
			if
				u0 < 2
				or u1 >= section.width - 2
				or v0 * section.step[2] < 6
				or v1 > section.height * 0.96
			then
				return
			end
			table.insert(suspects, {
				u = section.origin[1] + (u0 + u1 + 1) * 0.5 * section.step[1],
				y = section.origin[2] + (v0 + v1 + 1) * 0.5 * section.step[2],
				width = (u1 - u0 + 1) * section.step[1],
				height = (v1 - v0 + 1) * section.step[2],
			})
		end
		for v = 0, along do
			local seen = {}
			local open = nil
			local prev = false
			if v < along then
				for u = 0, across - 1 do
					local hit = if vertical
						then buffer.readu8(grid[v + 1], u) > 0
						else buffer.readu8(grid[u + 1], v) > 0
					if prev and not hit then
						open = u
					end
					if hit and open then
						if (u - open) * acrossStep <= 1.4 then
							local key = open * across + u
							seen[key] = true
							if not active[key] then
								active[key] = { l = open, r = u - 1, start = v }
							end
						end
						open = nil
					end
					prev = hit
				end
			end
			for key, vdata in active do
				if not seen[key] then
					finish(vdata, v - 1)
					active[key] = nil
				end
			end
		end
	end
	return suspects
end
return table.freeze(Survey)
