--!strict
-- Align generated parcels and sidewalk furniture with the actual walkable surface.
local Grade = {}
local UP = Vector3.yAxis
local probes = {
	Vector2.zero,
	Vector2.new(-0.78, -0.78),
	Vector2.new(0.78, -0.78),
	Vector2.new(-0.78, 0.78),
	Vector2.new(0.78, 0.78),
}

local function ground(params: RaycastParams, point: Vector3): number?
	local hit = workspace:Raycast(point + UP * 14, -UP * 56, params)
	return if hit
			and hit.Normal.Y > 0.60
			and hit.Material ~= Enum.Material.Water
		then hit.Position.Y
		else nil
end

local function bottom(model: Model): number
	local low = math.huge
	for _, part in model:GetDescendants() do
		if
			part:IsA("MeshPart")
			and part.Transparency < 1
			and not part:GetAttribute("FacadeDetail")
		then
			local cf, h = part.CFrame, part.Size / 2
			low = math.min(
				low,
				cf.Y
					- math.abs(cf.XVector.Y) * h.X
					- math.abs(cf.YVector.Y) * h.Y
					- math.abs(cf.ZVector.Y) * h.Z
			)
		end
	end
	if low == math.huge then
		local cf, size = model:GetBoundingBox()
		return cf.Y - size.Y / 2
	end
	return low
end

local function gradeWalk(walk: BasePart, params: RaycastParams)
	local a = walk.CFrame * Vector3.new(0, 0, walk.Size.Z / 2)
	local b = walk.CFrame * Vector3.new(0, 0, -walk.Size.Z / 2)
	local yA, yB = ground(params, a), ground(params, b)
	if not yA or not yB then
		return
	end
	local rise = walk.Size.Y / 2
	a = Vector3.new(a.X, yA + rise + 0.025, a.Z)
	b = Vector3.new(b.X, yB + rise + 0.025, b.Z)
	if (a - b).Magnitude < 0.1 then
		return
	end
	walk.Size = Vector3.new(walk.Size.X, walk.Size.Y, (a - b).Magnitude)
	walk.CFrame = CFrame.lookAt((a + b) / 2, b)
end

function Grade.apply(city: Instance): any
	assert(not game:GetService("RunService"):IsRunning(), "Требуется Edit")
	local supports = city:FindFirstChild("SitePads") or Instance.new("Folder")
	supports.Name = "SitePads"
	supports.Parent = city
	local groundParams = RaycastParams.new()
	groundParams.FilterType = Enum.RaycastFilterType.Include
	groundParams.FilterDescendantsInstances = { workspace.Terrain, city.Roads, supports }
	-- Concrete pads fill two existing foundation gaps. All owner models are read-only.
	local made = 0
	for _, name in { "Workshop", "Dorm" } do
		if supports:FindFirstChild(name) then
			continue
		end
		local owner = city.Center:FindFirstChild(name) :: Model
		local cf, sz = owner:GetBoundingBox()
		local low = bottom(owner)
		local groundY = ground(groundParams, Vector3.new(cf.X, low, cf.Z))
		if not groundY or low - groundY < 0.4 then
			continue
		end
		local slab = Instance.new("Part")
		slab.Name = name
		slab.Anchored = true
		slab.Material = Enum.Material.Concrete
		slab.Color = Color3.fromRGB(105, 103, 97)
		slab.TopSurface, slab.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		slab.Size = Vector3.new(sz.X - 0.14, low - groundY + 0.02, sz.Z - 0.14)
		slab.CFrame = CFrame.new(cf.X, low - slab.Size.Y / 2, cf.Z) * cf.Rotation
		slab.Parent = supports
		made += 1
	end
	local moved, walks, markers = 0, 0, 0
	local links = {}
	for _, kind in { "Streetlight", "Address" } do
		local group = city.Markers:FindFirstChild(kind)
		if group then
			for _, p in group:GetChildren() do
				if p:IsA("BasePart") then
					table.insert(links, p)
				end
			end
		end
	end
	for _, m in city:GetDescendants() do
		if not m:IsA("Model") or not m:GetAttribute("PaletteSource") then
			continue
		end
		if not m.Parent or (m.Parent.Name ~= "CityV3" and m.Parent.Name ~= "CourtyardLife") then
			continue
		end
		local cf, sz = m:GetBoundingBox()
		local foot = bottom(m)
		local levels = {}
		for _, v in probes do
			local projected = cf.Position
				+ cf.XVector * (v.X * sz.X / 2)
				+ cf.ZVector * (v.Y * sz.Z / 2)
			local y = ground(groundParams, Vector3.new(projected.X, foot, projected.Z))
			if y then
				table.insert(levels, y)
			end
		end
		table.sort(levels)
		if #levels == 0 then
			continue
		end
		local dy = levels[math.ceil(#levels / 2)] + 0.025 - foot
		if (foot < levels[1] - 0.35 or foot > levels[#levels] + 0.35) and math.abs(dy) > 0.35 then
			m:PivotTo(m:GetPivot() + UP * dy)
			local src = m:GetAttribute("PaletteSource")
			for _, mk in links do
				if Vector2.new(mk.Position.X - cf.X, mk.Position.Z - cf.Z).Magnitude < 3.6 then
					local lamp = mk.Parent
						and mk.Parent.Name == "Streetlight"
						and src:lower():find("lamp", 1, true)
					local post = mk:GetAttribute("Job") == "Postal"
						and src:lower():find("postbox", 1, true)
					if lamp or post then
						mk.CFrame += UP * dy
						markers += 1
					end
				end
			end
			moved += 1
		end
		if m:GetAttribute("CityBuilding") then
			local walk = m:FindFirstChild("Подход")
				or m:FindFirstChild("Площадь управы")
			if walk and walk:IsA("BasePart") then
				gradeWalk(walk, groundParams)
				walks += 1
			end
		end
	end
	return { models = moved, paths = walks, alignedMarkers = markers, ownerPads = made }
end
-- Target only existing parcels which failed the render-shell support test. The
-- street-end of the path and the house number must survive a foundation lift.
function Grade.alignShells(city: Instance, palette: Instance, lots: { Model }): number
	assert(not game:GetService("RunService"):IsRunning(), "Требуется Edit")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain, city.Roads, city.SitePads }
	local audit = require(script.Parent.GeometryAudit)
	local moved = 0
	for _, lot in lots do
		assert(lot:IsDescendantOf(city) and not lot:IsDescendantOf(city.Center))
		local source = palette.Buildings:FindFirstChild(lot:GetAttribute("PaletteSource"))
		assert(source and source:IsA("Model"))
		local cf, size = lot:GetBoundingBox()
		cf, size = audit.shellBounds(lot, source, cf, size)
		local base = cf.Y - size.Y / 2
		local levels = {}
		for _, v in probes do
			local y =
				ground(params, cf * Vector3.new(v.X * size.X / 2, -size.Y / 2, v.Y * size.Z / 2))
			if y then
				table.insert(levels, y)
			end
		end
		assert(#levels == #probes)
		table.sort(levels)
		if base < levels[1] - 0.35 or base > levels[#levels] + 0.35 then
			local shift = levels[math.ceil(#levels / 2)] + 0.025 - base
			lot:PivotTo(lot:GetPivot() + UP * shift)
			local walk = lot:FindFirstChild("Подход")
			if walk and walk:IsA("BasePart") then
				gradeWalk(walk, params)
			end
			moved += 1
		end
	end
	return moved
end

return Grade
