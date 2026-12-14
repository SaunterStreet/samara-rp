--!nocheck
-- RoadBuilder: плавные дороги, трасса, переходники и мосты по точкам.
-- 1) Поставь точки: require(game.ServerStorage.RoadBuilder).point() — красный кубик перед камерой.
--    Первую ставь у конца существующей дороги — она притянется. Высота точки = высота дороги (подними Move — будет насыпь/мост).
-- 2) Выдели точки ПО ПОРЯДКУ (Ctrl/Cmd+клик) и в Command Bar:
--    require(game.ServerStorage.RoadBuilder).build("R2")      -- узкая 2 полосы
--    require(game.ServerStorage.RoadBuilder).build("R4", 120) -- широкая, радиус поворотов 120
--    require(game.ServerStorage.RoadBuilder).build("HW", 200) -- трасса 2+2 с отбойником
--    require(game.ServerStorage.RoadBuilder).taper("R2")      -- 2 точки: плавный переход от дороги у 1-й точки к R2
local M = {}

local C_ASP = Color3.fromRGB(62, 63, 66)
local C_SIDE = Color3.fromRGB(176, 172, 164)
local C_LINE = Color3.fromRGB(235, 235, 230)
local C_CONC = Color3.fromRGB(160, 158, 152)

local P = {
	R2 = { asphalt = 24, side = 7, sideKind = "walk", lines = { { 0, "dash" } }, median = 0, radius = 60 },
	R4 = { asphalt = 48, side = 14, sideKind = "walk", lines = { { -0.6, "solid" }, { 0.6, "solid" }, { -12, "dash" }, { 12, "dash" } }, median = 0, radius = 100 },
	HW = { asphalt = 62, side = 3, sideKind = "verge", lines = { { -27, "solid" }, { 27, "solid" }, { -15, "dash" }, { 15, "dash" }, { -3.6, "solid" }, { 3.6, "solid" } }, median = 2, radius = 200 },
}
P.YD = { asphalt = 12, side = 1, sideKind = "curb", lines = {}, median = 0, radius = 20, worn = true }
P.YD2 = { asphalt = 18, side = 1, sideKind = "curb", lines = {}, median = 0, radius = 25, worn = true }
P.WALK = { asphalt = 6, side = 0, sideKind = "verge", lines = {}, median = 0, radius = 12, pave = true }
M.Profiles = P

local function part(parent, name, size, cf, color, mat, collide)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, mat
	p.Anchored, p.CanCollide, p.TopSurface, p.BottomSurface = true, collide ~= false, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if collide == false then p.CanQuery, p.CanTouch, p.CastShadow = false, false, false end
	p.Parent = parent
	return p
end

local function terrainY(pos, ignoreWater)
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain }
	rp.IgnoreWater = ignoreWater
	local r = workspace:Raycast(Vector3.new(pos.X, pos.Y + 400, pos.Z), Vector3.new(0, -1200, 0), rp)
	return r and r.Position.Y or 0
end

local function roadEnds(exclude)
	local ends = {}
	for _, a in workspace.City.Roads:GetDescendants() do
		if a:IsA("BasePart") and a.Name == "Asphalt" and not (exclude and a:IsDescendantOf(exclude)) then
			local alongZ = a:GetAttribute("RoadAxis") == "Z" or a.Size.Z >= a.Size.X
			local axis = alongZ and a.CFrame.LookVector or a.CFrame.RightVector
			local len = alongZ and a.Size.Z or a.Size.X
			local width = alongZ and a.Size.X or a.Size.Z
			for _, s in { 1, -1 } do
				local e = a.Position + axis * s * len / 2
				local probe = e + axis * s * 1.5
				local covered = false
				for _, q in workspace:GetPartBoundsInBox(CFrame.new(probe), Vector3.new(0.5, 3, 0.5)) do
					if q ~= a and q.Name == "Asphalt" then covered = true break end
				end
				if not covered then
					table.insert(ends, { pos = Vector3.new(e.X, a.Position.Y + a.Size.Y / 2, e.Z), dir = (axis * s * Vector3.new(1, 0, 1)).Unit, width = width })
				end
			end
		end
	end
	return ends
end

local function profileForWidth(w)
	if math.abs(w - 24) < 2 then return "R2" elseif math.abs(w - 48) < 2 then return "R4" elseif math.abs(w - 62) < 3 then return "HW" end
end

local function snapPoint(p, ends)
	local best, bd = nil, 16
	for _, e in ends do
		local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(e.pos.X, 0, e.pos.Z)).Magnitude
		if d < bd then best, bd = e, d end
	end
	return best
end

local function surfaceY(pt)
	local g = terrainY(pt.Position, false)
	local bottom = pt.Position.Y - pt.Size.Y / 2
	if bottom - g < 3 then return g + 0.8 end
	return pt.Position.Y
end

local function samplePath(pts, radius)
	local n = #pts
	local segs = {}
	local cur = pts[1]
	for i = 2, n - 1 do
		local a, b, c = pts[i - 1], pts[i], pts[i + 1]
		local d1 = (Vector3.new(b.X - a.X, 0, b.Z - a.Z)).Unit
		local d2 = (Vector3.new(c.X - b.X, 0, c.Z - b.Z)).Unit
		local cosT = math.clamp(d1:Dot(d2), -1, 1)
		local turn = math.acos(cosT)
		if turn < math.rad(1) then continue end
		local L1 = (Vector3.new(b.X - a.X, 0, b.Z - a.Z)).Magnitude
		local L2 = (Vector3.new(c.X - b.X, 0, c.Z - b.Z)).Magnitude
		local r = radius
		local T = r * math.tan(turn / 2)
		local maxT = math.min(L1 * (i == 2 and 1 or 0.5), L2 * (i == n - 1 and 1 or 0.5))
		if T > maxT then T = maxT r = T / math.tan(turn / 2) end
		local p1 = Vector3.new(b.X, 0, b.Z) - d1 * T
		local p2 = Vector3.new(b.X, 0, b.Z) + d2 * T
		local left = Vector3.new(-d1.Z, 0, d1.X)
		local cA, cB = p1 + left * r, p1 - left * r
		local center = math.abs((p2 - cA).Magnitude - r) < math.abs((p2 - cB).Magnitude - r) and cA or cB
		local v1 = p1 - center
		local function rotY(v, ang) return CFrame.Angles(0, ang, 0):VectorToWorldSpace(v) end
		local sign = ((center + rotY(v1, turn)) - p2).Magnitude < ((center + rotY(v1, -turn)) - p2).Magnitude and 1 or -1
		table.insert(segs, { kind = "line", a = Vector3.new(cur.X, 0, cur.Z), b = p1 })
		table.insert(segs, { kind = "arc", c = center, r = r, p1 = p1, p2 = p2, turn = turn, sign = sign })
		cur = p2
	end
	table.insert(segs, { kind = "line", a = Vector3.new(cur.X, 0, cur.Z), b = Vector3.new(pts[n].X, 0, pts[n].Z) })
	local S = {}
	for _, s in segs do
		if s.kind == "line" then
			local L = (s.b - s.a).Magnitude
			if L > 0.05 then
				local d = (s.b - s.a).Unit
				local steps = math.max(1, math.ceil(L / 76))
				for k = 0, steps - 1 do
					table.insert(S, { a = s.a + d * (L * k / steps), b = s.a + d * (L * (k + 1) / steps), arc = false })
				end
			end
		else
			local steps = math.max(2, math.ceil(math.deg(s.turn) / 4))
			local v1 = s.p1 - s.c
			for k = 0, steps - 1 do
				local t0, t1 = s.turn * k / steps, s.turn * (k + 1) / steps
				local a = s.c + CFrame.Angles(0, s.sign * t0, 0):VectorToWorldSpace(v1)
				local b = s.c + CFrame.Angles(0, s.sign * t1, 0):VectorToWorldSpace(v1)
				table.insert(S, { a = a, b = b, arc = true, r = s.r, dt = s.turn / steps })
			end
		end
	end
	return S
end

local function heightProfile(ctrl, ys)
	local cum = { 0 }
	for i = 2, #ctrl do cum[i] = cum[i - 1] + (Vector3.new(ctrl[i].X - ctrl[i - 1].X, 0, ctrl[i].Z - ctrl[i - 1].Z)).Magnitude end
	local total = cum[#cum]
	return function(t)
		local d = t * total
		for i = 2, #cum do
			if d <= cum[i] + 1e-6 then
				local f = (d - cum[i - 1]) / math.max(cum[i] - cum[i - 1], 1e-6)
				return ys[i - 1] + (ys[i] - ys[i - 1]) * f
			end
		end
		return ys[#ys]
	end
end

local function buildPieces(folder, S, prof, hAt, widthAt)
	local total = 0
	for _, s in S do total += (s.b - s.a).Magnitude end
	local run, flip = 0, 0
	for idx, s in S do
		local L = (s.b - s.a).Magnitude
		local d = (s.b - s.a).Unit
		local tm = (run + L / 2) / total
		local y0, y1 = hAt(run / total), hAt((run + L) / total)
		local y = (y0 + y1) / 2
		local asp, side = widthAt(tm)
		local half = asp / 2 + side
		local extra = s.arc and (2 * half * math.tan(s.dt / 2) + 0.4) or 0.02
		local len = L + extra
		local mid = (s.a + s.b) / 2
		local pitch = math.atan2(y1 - y0, L)
		flip = 1 - flip
		local eps = flip * 0.004
		local base = CFrame.lookAt(Vector3.new(mid.X, y, mid.Z), Vector3.new(mid.X, y, mid.Z) + d) * CFrame.Angles(pitch, 0, 0)
		local g = Instance.new("Model") g.Name = "Seg" .. idx
		part(g, "Asphalt", Vector3.new(asp, 1, len), base * CFrame.new(0, -0.5 + eps, 0), prof.pave and C_SIDE or (prof.worn and Color3.fromRGB(88, 88, 86) or C_ASP), prof.pave and Enum.Material.Pavement or Enum.Material.Asphalt):SetAttribute("RoadAxis", "Z")
		if side > 0.05 then
			local sh = prof.sideKind == "walk" and 0.6 or (prof.sideKind == "curb" and 0.35 or 0.15)
			for _, sgn in { -1, 1 } do
				part(g, prof.sideKind == "walk" and "Sidewalk" or (prof.sideKind == "curb" and "Curb" or "Verge"), Vector3.new(side, 1 + sh, len), base * CFrame.new(sgn * (asp / 2 + side / 2), -1 + (1 + sh) / 2 + eps, 0), C_SIDE, Enum.Material.Pavement)
			end
		end
		local ground = terrainY(Vector3.new(mid.X, y, mid.Z), false)
		if y - ground > 5 then
			part(g, "Deck", Vector3.new(asp + side * 2, 3, len), base * CFrame.new(0, -2.5, 0), C_CONC, Enum.Material.Concrete)
			for _, sgn in { -1, 1 } do
				part(g, "Parapet", Vector3.new(1, 2.6, len), base * CFrame.new(sgn * (half - 0.5), 1.3 + (prof.sideKind == "walk" and 0.6 or 0.15), 0), C_CONC, Enum.Material.Concrete)
			end
			if math.floor((run + L) / 60) > math.floor(run / 60) then
				local bottom = terrainY(Vector3.new(mid.X, y, mid.Z), true) - 4
				local hgt = (y - 4) - bottom
				if hgt > 1 then
					part(g, "Pillar", Vector3.new(math.min(asp, 24) * 0.5, hgt, 6), CFrame.new(mid.X, bottom + hgt / 2, mid.Z) * CFrame.lookAt(Vector3.zero, d).Rotation, C_CONC, Enum.Material.Concrete)
				end
			end
		end
		if prof.median > 0 and asp > 50 then
			part(g, "Barrier", Vector3.new(prof.median * 0.6, 2.4, len), base * CFrame.new(0, 1.2, 0), C_CONC, Enum.Material.Concrete)
		end
		local k = asp / prof.asphalt
		for _, ln in prof.lines do
			local off = ln[1] * k
			if math.abs(off) < asp / 2 - 0.5 then
				if ln[2] == "solid" then
					part(g, "Line", Vector3.new(0.4, 0.05, len), base * CFrame.new(off, 0.03, 0), C_LINE, Enum.Material.SmoothPlastic, false)
				else
					local p0 = run
					local t = p0
					while t < p0 + L do
						local cyc = t % 19
						if cyc < 9.5 then
							local e = math.min(p0 + L, t + (9.5 - cyc))
							local a0, a1 = t - p0, e - p0
							if a1 - a0 > 0.4 then
								part(g, "Line", Vector3.new(0.6, 0.05, a1 - a0), base * CFrame.new(off, 0.03, L / 2 - (a0 + a1) / 2), C_LINE, Enum.Material.SmoothPlastic, false)
							end
							t = e
						else
							t += 19 - cyc
						end
					end
				end
			end
		end
		g.Parent = folder
		run += L
	end
	return total
end

local HS = game:GetService("HttpService")
local function store()
	local s = game.ServerStorage:FindFirstChild("_RoadCuts")
	if not s then s = Instance.new("Folder") s.Name = "_RoadCuts" s.Parent = game.ServerStorage end
	return s
end
local function idOf(m)
	local id = m:GetAttribute("RoadId")
	if not id then id = HS:GenerateGUID(false) m:SetAttribute("RoadId", id) end
	return id
end
local function restoreCuts(id)
	for _, d in workspace.City:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("CutBy") == id then d:Destroy() end
	end
	for _, o in store():GetChildren() do
		if o:GetAttribute("CutBy") == id then
			local ref = o:FindFirstChild("_Parent")
			if ref and ref.Value and ref.Value.Parent then local par = ref.Value ref:Destroy() o:SetAttribute("CutBy", nil) o.Parent = par else o:Destroy() end
		end
	end
end
M.restoreCuts = restoreCuts

local function longAxis(p)
	if p.Size.Z >= p.Size.X then return p.CFrame.LookVector, p.Size.Z, Vector3.new(0, 0, 1) end
	return p.CFrame.RightVector, p.Size.X, Vector3.new(1, 0, 0)
end

local function cutPart(p, c, w, id)
	local ax, len, lax = longAxis(p)
	local s = (c - p.Position):Dot(ax)
	local a0, a1 = -len / 2, len / 2
	local c0, c1 = math.max(a0, s - w / 2), math.min(a1, s + w / 2)
	if c1 <= c0 then return end
	local function piece(u0, u1)
		if u1 - u0 < 0.2 then return end
		local q = p:Clone()
		for _, ch in q:GetChildren() do ch:Destroy() end
		q.Size = p.Size * (Vector3.one - lax) + lax * (u1 - u0)
		q.CFrame = p.CFrame + ax * ((u0 + u1) / 2)
		q:SetAttribute("CutBy", id)
		q.Parent = p.Parent
	end
	piece(a0, c0)
	piece(c1, a1)
	local ref = Instance.new("ObjectValue") ref.Name = "_Parent" ref.Value = p.Parent ref.Parent = p
	p:SetAttribute("CutBy", id)
	p.Parent = store()
end

local function isEdgePart(q) return q:IsA("BasePart") and (q.Name == "Sidewalk" or q.Name == "Curb" or q.Name == "Verge") end

local function newPart(parent, name, size, cf, color, mat, id, collide)
	local q = part(parent, name, size, cf, color, mat, collide)
	q:SetAttribute("CutBy", id)
	return q
end

local function planTri(parent, name, R, a, La, b, Lb, top, th, color, mat, id)
	local Y, Z = a, -b
	local X = Y:Cross(Z)
	local w = Instance.new("WedgePart")
	w.Name, w.Anchored, w.Color, w.Material = name, true, color, mat
	w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	w.Size = Vector3.new(th, La, Lb)
	local ctr = R + a * (La / 2) + b * (Lb / 2)
	w.CFrame = CFrame.fromMatrix(Vector3.new(ctr.X, top - th / 2, ctr.Z), X, Y, Z)
	w:SetAttribute("CutBy", id)
	w.Parent = parent
	return w
end

local function nearestEdge(P, exclude)
	local best, bd
	for _, a in workspace.City.Roads:GetDescendants() do
		if a:IsA("BasePart") and a.Name == "Asphalt" and not (exclude and a:IsDescendantOf(exclude)) and not a:GetAttribute("CutBy") then
			local ax, len = longAxis(a)
			local loc = P - a.Position
			local along = loc:Dot(ax)
			if math.abs(along) <= len / 2 + 2 then
				local perp = (ax:Cross(Vector3.yAxis)).Unit
				local across = loc:Dot(perp)
				local half = (a.Size.X + a.Size.Z - len) / 2
				local dist = math.abs(across) - half
				if dist > -half and (not bd or dist < bd) then
					bd = dist
					local side = across >= 0 and 1 or -1
					local n = perp * side
					local E = a.Position + ax * along + n * half
					best = { E = Vector3.new(E.X, a.Position.Y + a.Size.Y / 2, E.Z), t = (ax * Vector3.new(1, 0, 1)).Unit, n = (n * Vector3.new(1, 0, 1)).Unit, part = a }
				end
			end
		end
	end
	return best
end

local function cutEdgeStrip(E, t, n, L, maxDepth, id, exclude)
	local cuts = {}
	for _, q in workspace.City:GetDescendants() do
		if isEdgePart(q) and not q:GetAttribute("CutBy") and not (exclude and q:IsDescendantOf(exclude)) then
			local rel = q.Position - E
			local along, across = rel:Dot(t), rel:Dot(n)
			local _, len = longAxis(q)
			if across > -1 and across < maxDepth and math.abs(along) < L / 2 + len / 2 then
				table.insert(cuts, q)
			end
		end
	end
	local w = 0
	for _, q in cuts do
		w = math.max(w, math.min(q.Size.X, q.Size.Z))
		cutPart(q, E, L, id)
	end
	return w
end

local function takeCube()
	local f = workspace.City.Roads:FindFirstChild("_NewRoadPoints")
	local pts = f and f:GetChildren() or {}
	table.sort(pts, function(x, y) return (x:GetAttribute("Order") or 0) < (y:GetAttribute("Order") or 0) end)
	local p = pts[#pts]
	if not p then warn("RoadBuilder: поставь кубик командой point() у края дороги, где нужен карман") return end
	local pos = p.Position
	f:Destroy()
	return pos
end

local function bay(kind, count)
	local P0 = takeCube()
	if not P0 then return end
	local ed = nearestEdge(P0)
	if not ed then warn("RoadBuilder: рядом нет дороги") return end
	local CH = game:GetService("ChangeHistoryService")
	local rec = CH:TryBeginRecording("RoadBay")
	local m = Instance.new("Model")
	m.Name = kind == "bus" and "BusBay" or "ParkingBay"
	m:SetAttribute("Bay", kind)
	local id = idOf(m)
	local t, n = ed.t, ed.n
	local E = ed.E + t * (P0 - ed.E):Dot(t)
	local top = ed.E.Y
	local D, L, T = 18, (count or 6) * 9.5 + 1, 0
	if kind == "bus" then D, L, T = 11, 46, 18 end
	local sideW = cutEdgeStrip(E, t, n, L + 2 * T, math.max(D, 9), id, m)
	if sideW < 0.5 then sideW = 0 end
	local isWalk = sideW > 2
	local sideH = isWalk and 0.6 or 0.35
	local base = CFrame.lookAt(Vector3.new(E.X, top, E.Z), Vector3.new(E.X, top, E.Z) + n)
	newPart(m, "Asphalt", Vector3.new(L, 1, D), base * CFrame.new(0, -0.5, -D / 2), C_ASP, Enum.Material.Asphalt, id)
	if T > 0 then
		for _, sg in { -1, 1 } do
			local R = E + t * sg * (L / 2)
			planTri(m, "Asphalt", Vector3.new(R.X, 0, R.Z), n, D, t * sg, T, top, 1, C_ASP, Enum.Material.Asphalt, id)
			if sideW > 0 then
				local R2 = E + t * sg * (L / 2 + T) + n * D
				planTri(m, "Sidewalk", Vector3.new(R2.X, 0, R2.Z), -n, D, -t * sg, T, top + sideH, 1 + sideH, C_SIDE, Enum.Material.Pavement, id)
			end
		end
	end
	if sideW > 0 then
		newPart(m, isWalk and "Sidewalk" or "Curb", Vector3.new(L + 2 * T + (T > 0 and 0 or 2 * sideW), 1 + sideH, sideW), base * CFrame.new(0, -1 + (1 + sideH) / 2, -(D + sideW / 2)), C_SIDE, Enum.Material.Pavement, id)
		if T == 0 then
			for _, sg in { -1, 1 } do
				newPart(m, isWalk and "Sidewalk" or "Curb", Vector3.new(sideW, 1 + sideH, D), base * CFrame.new(sg * (L / 2 + sideW / 2), -1 + (1 + sideH) / 2, -D / 2), C_SIDE, Enum.Material.Pavement, id)
			end
		end
	end
	if kind == "bus" then
		newPart(m, "Line", Vector3.new(L, 0.05, 0.4), base * CFrame.new(0, 0.03, -0.3), Color3.fromRGB(230, 200, 40), Enum.Material.SmoothPlastic, id, false)
		local shelter = workspace.Palette:FindFirstChild("Night_bus_stop_russian", true)
		if shelter then
			local s = shelter:Clone()
			local back = base * CFrame.new(0, 0, -(D + sideW + 1))
			s:PivotTo(CFrame.lookAt(back.Position, back.Position + n))
			local c2, s2 = s:GetBoundingBox()
			s:PivotTo(s:GetPivot() + n * (s2.Z / 2) + Vector3.new(0, (top + sideH) - (c2.Y - s2.Y / 2), 0))
			s.Parent = m
		end
	else
		for i = 0, (count or 6) do
			local u = -L / 2 + 0.5 + i * 9.5
			newPart(m, "Line", Vector3.new(0.4, 0.05, D - 3), base * CFrame.new(u, 0.03, -(3 + (D - 3) / 2)), C_LINE, Enum.Material.SmoothPlastic, id, false)
		end
	end
	m.Parent = workspace.City.Roads
	if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
	game:GetService("Selection"):Set({ m })
	print("RoadBuilder: карман готов. Удалить с возвратом бордюра: выдели и RoadBuilder.remove()")
	return m
end
function M.parking(count) return bay("parking", count) end
function M.busbay() return bay("bus") end

function M.remove()
	for _, s in game:GetService("Selection"):Get() do
		local m = s
		while m and m.Parent ~= workspace.City.Roads do m = m.Parent end
		if m and m:GetAttribute("RoadId") then restoreCuts(m:GetAttribute("RoadId")) m:Destroy() end
	end
end

local function joinEnds(road, S)
	if #S == 0 then return end
	local id = idOf(road)
	local prof = P[road:GetAttribute("RoadProfile")]
	local W = prof.asphalt + 2 * prof.side
	for _, e in { { S[1].a, (S[1].a - S[1].b).Unit }, { S[#S].b, (S[#S].b - S[#S].a).Unit } } do
		local E0, d = e[1], Vector3.new(e[2].X, 0, e[2].Z).Unit
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { workspace.City.Roads }
		local y = nil
		for _, c in road:GetChildren() do
			if c.Name:sub(1, 3) == "Seg" then
				local a = c:FindFirstChild("Asphalt")
				if a and (Vector3.new(a.Position.X, 0, a.Position.Z) - E0).Magnitude < 60 then y = a.Position.Y + 0.5 break end
			end
		end
		y = y or 0.8
		local origin = Vector3.new(E0.X, y + 0.25, E0.Z) - d * 15
		local hit = nil
		local o = origin
		for _ = 1, 6 do
			local r = workspace:Raycast(o, d * 40, rp)
			if not r then break end
			if r.Instance:IsDescendantOf(road) then o = r.Position + d * 0.1 else hit = r break end
		end
		if hit and isEdgePart(hit.Instance) then
			local q = hit.Instance
			local short = math.min(q.Size.X, q.Size.Z)
			local Eg = Vector3.new(E0.X, y + 0.25, E0.Z)
			local ahead = (hit.Position - Eg):Dot(d)
			local start = ahead > 0 and Eg or (hit.Position - d * 0.3)
			local stop = hit.Position + d * (short + 0.6)
			local far = (stop - start):Dot(d)
			local mid = start + d * (far / 2)
			newPart(road, "Asphalt", Vector3.new(W, 1, far), CFrame.lookAt(Vector3.new(mid.X, y - 0.5, mid.Z), Vector3.new(mid.X, y - 0.5, mid.Z) + d), C_ASP, Enum.Material.Asphalt, id)
			for _, z in workspace:GetPartBoundsInBox(CFrame.lookAt(mid, mid + d), Vector3.new(W, 6, far)) do
				if isEdgePart(z) and not z:IsDescendantOf(road) and z:GetAttribute("CutBy") ~= id then
					cutPart(z, mid, W + 1, id)
				end
			end
		end
	end
end
M._joinEnds = joinEnds
local lastS = {}

local function pointsOf(road)
	local f = road:FindFirstChild("Points")
	local pts = {}
	if f then for _, p in f:GetChildren() do if p:IsA("BasePart") then table.insert(pts, p) end end end
	table.sort(pts, function(x, y) return (x:GetAttribute("Order") or 0) < (y:GetAttribute("Order") or 0) end)
	return pts
end

local function roadOf(inst)
	while inst and inst ~= workspace do
		if inst:IsA("Model") and inst:GetAttribute("RoadProfile") then return inst end
		inst = inst.Parent
	end
end

local function selectedRoad()
	for _, s in game:GetService("Selection"):Get() do local r = roadOf(s) if r then return r end end
end

local function prep(pts, ends)
	local ctrl, ys = {}, {}
	for i, p in pts do
		local e = (i == 1 or i == #pts) and snapPoint(p.Position, ends) or nil
		if e and i == #pts then table.insert(ctrl, e.pos + e.dir * 8) table.insert(ys, e.pos.Y) end
		if e then
			table.insert(ctrl, e.pos) table.insert(ys, e.pos.Y)
			if i == 1 then table.insert(ctrl, e.pos + e.dir * 8) table.insert(ys, e.pos.Y) end
		else
			table.insert(ctrl, p.Position) table.insert(ys, surfaceY(p))
		end
	end
	return ctrl, ys
end

local building = {}
local function rebuild(road)
	if building[road] then return end
	building[road] = true
	local profName = road:GetAttribute("RoadProfile")
	local taperFrom = road:GetAttribute("TaperFrom")
	local radius = road:GetAttribute("Radius")
	local pts = pointsOf(road)
	for _, c in road:GetChildren() do if c.Name:sub(1, 3) == "Seg" then c:Destroy() end end
	restoreCuts(idOf(road))
	if #pts >= 2 then
		local ends = roadEnds(road)
		local ctrl, ys = prep(pts, ends)
		local segs = Instance.new("Folder")
		if taperFrom then
			local A, B = P[taperFrom], P[profName]
			local S0 = samplePath(ctrl, 30)
			local S = {}
			for _, s in S0 do
				local L = (s.b - s.a).Magnitude
				local n = math.max(1, math.ceil(L / 6))
				local d = (s.b - s.a) / n
				for k = 0, n - 1 do table.insert(S, { a = s.a + d * k, b = s.a + d * (k + 1), arc = s.arc, dt = (s.dt or 0) / n }) end
			end
			local mix = { asphalt = A.asphalt, side = A.side, sideKind = (A.sideKind == "walk" or B.sideKind == "walk") and "walk" or A.sideKind, lines = { { 0, "solid" } }, median = 0, worn = A.worn, pave = A.pave }
			buildPieces(segs, S, mix, heightProfile(ctrl, ys), function(t)
				local f = t * t * (3 - 2 * t)
				return A.asphalt + (B.asphalt - A.asphalt) * f, A.side + (B.side - A.side) * f
			end)
		else
			local prof = P[profName]
			local S = samplePath(ctrl, radius or prof.radius) lastS[road] = S
			buildPieces(segs, S, prof, heightProfile(ctrl, ys), function() return prof.asphalt, prof.side end)
		end
		for _, c in segs:GetChildren() do c.Parent = road end
		segs:Destroy()
		if lastS[road] then joinEnds(road, lastS[road]) lastS[road] = nil end
	end
	building[road] = nil
end
M.rebuild = function(road) road = road or selectedRoad() if road then rebuild(road) end end

local watched = setmetatable({}, { __mode = "k" })
local pending = {}
local function watchPoint(p)
	if watched[p] then return end
	watched[p] = true
	p:GetPropertyChangedSignal("CFrame"):Connect(function()
		local road = roadOf(p)
		if not road or pending[road] then return end
		pending[road] = true
		task.delay(0.15, function() pending[road] = nil if road.Parent then rebuild(road) end end)
	end)
end
function M.live()
	for _, r in workspace.City.Roads:GetDescendants() do
		if r:IsA("BasePart") and r.Name == "RoadPoint" then watchPoint(r) end
	end
	local f = workspace.City.Roads
	if not watched[f] then
		watched[f] = true
		f.DescendantAdded:Connect(function(d) if d:IsA("BasePart") and d.Name == "RoadPoint" then watchPoint(d) end end)
	end
end

local function newPoint(parent, pos, order)
	local m = part(parent, "RoadPoint", Vector3.new(3, 3, 3), CFrame.new(pos), Color3.fromRGB(255, 70, 70), Enum.Material.Neon, false)
	m.CanQuery = true
	m:SetAttribute("Order", order)
	local tag = Instance.new("BillboardGui") tag.Name = "Num" tag.Size = UDim2.fromOffset(36, 36) tag.AlwaysOnTop = true tag.StudsOffset = Vector3.new(0, 4, 0)
	local t = Instance.new("TextLabel") t.Size = UDim2.fromScale(1, 1) t.BackgroundTransparency = 1 t.Text = tostring(order) t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1) t.TextStrokeTransparency = 0 t.Font = Enum.Font.GothamBold t.Parent = tag
	tag.Parent = m
	return m
end

local function cameraGround()
	local c = workspace.CurrentCamera
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { workspace.Terrain, workspace.City }
	local r = workspace:Raycast(c.CFrame.Position, c.CFrame.LookVector * 2000, rp)
	if r then return r.Position + Vector3.new(0, 1.5, 0) end
	local l = (c.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
	local p = c.CFrame.Position + l * 40
	return Vector3.new(p.X, terrainY(p, false) + 1.5, p.Z)
end

function M.point()
	M.live()
	local road = selectedRoad()
	local parent, order
	if road then
		parent = road.Points
		local pts = pointsOf(road)
		order = (#pts > 0 and pts[#pts]:GetAttribute("Order") or 0) + 1
	else
		parent = workspace.City.Roads:FindFirstChild("_NewRoadPoints")
		if not parent then parent = Instance.new("Folder") parent.Name = "_NewRoadPoints" parent.Parent = workspace.City.Roads end
		order = #parent:GetChildren() + 1
	end
	local m = newPoint(parent, cameraGround(), order)
	if road then rebuild(road) game:GetService("Selection"):Set({ road }) else game:GetService("Selection"):Set({ m }) end
	return m
end

function M.build(profName, radius)
	M.live()
	local src = workspace.City.Roads:FindFirstChild("_NewRoadPoints")
	local pts = {}
	if src then for _, p in src:GetChildren() do if p:IsA("BasePart") then table.insert(pts, p) end end end
	table.sort(pts, function(x, y) return (x:GetAttribute("Order") or 0) < (y:GetAttribute("Order") or 0) end)
	if #pts < 2 then warn("RoadBuilder: сначала поставь минимум 2 кубика командой point()") return end
	local first = snapPoint(pts[1].Position, roadEnds())
	profName = profName or (first and profileForWidth(first.width)) or "R2"
	if not P[profName] then warn("RoadBuilder: профили R2, R4, HW, YD, YD2, WALK") return end
	local road = Instance.new("Model") road.Name = "Road_" .. profName
	road:SetAttribute("RoadProfile", profName)
	if radius then road:SetAttribute("Radius", radius) end
	src.Name = "Points" src.Parent = road
	road.Parent = workspace.City.Roads
	rebuild(road)
	M.live()
	game:GetService("Selection"):Set({ road })
	print(("RoadBuilder: дорога %s готова. Двигай красные кубики — дорога перестроится сама."):format(profName))
	return road
end

function M.taper(toName, fromName)
	M.live()
	local src = workspace.City.Roads:FindFirstChild("_NewRoadPoints")
	local pts = src and src:GetChildren() or {}
	if #pts ~= 2 then warn("RoadBuilder.taper: нужно ровно 2 кубика (первый у конца дороги)") return end
	table.sort(pts, function(x, y) return (x:GetAttribute("Order") or 0) < (y:GetAttribute("Order") or 0) end)
	local first = snapPoint(pts[1].Position, roadEnds())
	fromName = fromName or (first and profileForWidth(first.width))
	if not (P[fromName or ""] and P[toName or ""]) then warn("RoadBuilder.taper: пример taper(\"R2\") — первый кубик поставь у конца дороги") return end
	local road = Instance.new("Model") road.Name = ("Taper_%s_to_%s"):format(fromName, toName)
	road:SetAttribute("RoadProfile", toName) road:SetAttribute("TaperFrom", fromName)
	src.Name = "Points" src.Parent = road
	road.Parent = workspace.City.Roads
	rebuild(road)
	game:GetService("Selection"):Set({ road })
	return road
end

function M.set(profName, radius)
	local road = selectedRoad()
	if not road then warn("RoadBuilder.set: выдели дорогу") return end
	if profName then road:SetAttribute("RoadProfile", profName) road.Name = "Road_" .. profName road:SetAttribute("TaperFrom", nil) end
	if radius then road:SetAttribute("Radius", radius) end
	rebuild(road)
end

function M.hide(on)
	for _, d in workspace.City.Roads:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "RoadPoint" then
			d.Transparency = on == false and 0 or 1
			local n = d:FindFirstChild("Num") if n then n.Enabled = on == false end
		end
	end
end
function M.show() M.hide(false) end

return M
