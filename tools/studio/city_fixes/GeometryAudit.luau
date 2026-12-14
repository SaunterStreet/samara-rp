--!strict
-- Read-only snapshot of the saved scene's model transforms and ground support.
-- Pair with scripts/qa/city_acceptance_geometry.py for footprint and source comparison.
local Audit = {}

local function xyz(v: Vector3): { number }
	return { v.X, v.Y, v.Z }
end

local function meshes(model: Instance)
	local out = {}
	for _, p in model:GetDescendants() do
		local ancestor = p.Parent
		local details = p:GetAttribute("FacadeDetail") == true
		while ancestor and ancestor ~= model do
			if ancestor:GetAttribute("FacadeDetail") == true then
				details = true
				break
			end
			ancestor = ancestor.Parent
		end
		if p:IsA("MeshPart") and p.Transparency < 1 then
			table.insert(out, {
				p.Name,
				p.MeshId,
				xyz(p.Size),
				{ p.CFrame:GetComponents() },
				details,
			})
		end
	end
	return out
end

-- Aprons and footpaths intentionally have foundations below grade. Measure the
-- imported shell itself against the supporting terrain in its own horizontal frame.
local function shellBounds(
	model: Model,
	source: Model?,
	fallback: CFrame,
	size: Vector3
): (CFrame, Vector3)
	if not source then
		return fallback, size
	end
	local allow = {}
	for _, p in source:GetDescendants() do
		if p:IsA("MeshPart") then
			allow[p.Name .. "/" .. p.MeshId] = true
		end
	end
	local look = fallback.LookVector * Vector3.new(1, 0, 1)
	local pivot = CFrame.lookAt(
		fallback.Position,
		fallback.Position + (if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis)
	)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in model:GetDescendants() do
		if not p:IsA("MeshPart") or p.Transparency == 1 or not allow[p.Name .. "/" .. p.MeshId] then
			continue
		end
		local cf = pivot:ToObjectSpace(p.CFrame)
		local half = p.Size / 2
		local span = cf.XVector:Abs() * half.X
			+ cf.YVector:Abs() * half.Y
			+ cf.ZVector:Abs() * half.Z
		low = low:Min(cf.Position - span)
		high = high:Max(cf.Position + span)
	end
	if low.X == math.huge then
		return fallback, size
	end
	return pivot * CFrame.new((high + low) / 2), high - low
end

Audit.shellBounds = shellBounds

function Audit.snapshot(city: Instance, palette: Instance): any
	local sourceByName = {}
	local architecture = {}
	for _, group in { "Buildings", "Street", "Nature", "Vehicles" } do
		local folder = palette:FindFirstChild(group)
		if folder then
			for _, source in folder:GetChildren() do
				if source:IsA("Model") then
					sourceByName[source.Name] = source
					if group == "Buildings" then
						architecture[source.Name] = true
					end
				end
			end
		end
	end
	local output: any = { buildings = {}, props = {}, sources = {}, orphanParts = {} }
	local support = RaycastParams.new()
	support.FilterType = Enum.RaycastFilterType.Include
	support.FilterDescendantsInstances = {
		workspace.Terrain,
		city:FindFirstChild("Roads") :: Instance,
		city:FindFirstChild("SitePads") :: Instance,
	}
	local function row(m: Model, source: string?, building: boolean, protected: boolean)
		local cf, sz = m:GetBoundingBox()
		if building and source then
			cf, sz = shellBounds(m, sourceByName[source], cf, sz)
		end
		local h = sz / 2
		local grounds = {}
		for _, v in
			{
				Vector2.zero,
				Vector2.new(-0.8, -0.8),
				Vector2.new(0.8, -0.8),
				Vector2.new(-0.8, 0.8),
				Vector2.new(0.8, 0.8),
			}
		do
			local point = cf:PointToWorldSpace(Vector3.new(h.X * v.X, -h.Y, h.Z * v.Y))
			local hit = workspace:Raycast(point + Vector3.yAxis * 13, -Vector3.yAxis * 48, support)
			if hit then
				table.insert(grounds, { point.Y, hit.Position.Y, hit.Material.Name })
			end
		end
		local row: any = {
			path = m:GetFullName(),
			source = source,
			scale = m:GetScale(),
			cf = { cf:GetComponents() },
			size = xyz(sz),
			ground = grounds,
			protected = protected,
		}
		if building then
			row.parts = meshes(m)
			if source and not output.sources[source] and sourceByName[source] then
				local proto = sourceByName[source]
				output.sources[source] = { scale = proto:GetScale(), parts = meshes(proto) }
			end
			table.insert(output.buildings, row)
		else
			table.insert(output.props, row)
		end
	end
	local registered: { [Instance]: boolean } = {}
	for _, m in city:GetDescendants() do
		if not m:IsA("Model") then
			continue
		end
		local known = m:GetAttribute("CityBuilding") == true
		local source = m:GetAttribute("PaletteSource")
		local owner = m.Parent == city:FindFirstChild("Center")
		if not (known or owner or typeof(source) == "string" or m:GetAttribute("GardenDetail")) then
			continue
		end
		local ancestor = m.Parent
		local nested = false
		while ancestor and ancestor ~= city do
			if registered[ancestor] then
				nested = true
				break
			end
			ancestor = ancestor.Parent
		end
		if not nested or m:GetAttribute("FacadeDetail") == true and architecture[source] then
			registered[m] = true
			row(
				m,
				if typeof(source) == "string" then source else nil,
				known or owner or architecture[source] == true,
				owner
			)
		end
	end
	-- Standalone frames and suspended cables without a building/utility parent.
	for _, p in city:GetDescendants() do
		if not p:IsA("MeshPart") or p.Transparency >= 1 then
			continue
		end
		local name = p.Name:lower()
		if
			not (
				name:find("window", 1, true)
				or name:find("wire", 1, true)
				or name:find("frame", 1, true)
				or name:find("cable", 1, true)
			)
		then
			continue
		end
		local anchor: Instance? = p.Parent
		while anchor and anchor ~= city and not registered[anchor] do
			anchor = anchor.Parent
		end
		if anchor == city or not anchor then
			table.insert(
				output.orphanParts,
				{ path = p:GetFullName(), size = xyz(p.Size), cf = { p.CFrame:GetComponents() } }
			)
		end
	end
	return output
end

return Audit
