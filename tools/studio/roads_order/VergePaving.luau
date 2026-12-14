--!strict
-- Replace each original public paving triangle on exactly the same horizontal footprint.
local Paving = {}
local V = Vector3.new
local Storage = game:GetService("ServerStorage")
local label = "SouthernVergePaving"

local function triangle(group: Instance, original: BasePart, points: any, depth: number)
	local a, b, c =
		V(table.unpack(points[1])), V(table.unpack(points[2])), V(table.unpack(points[3]))
	if (c - a).Magnitude > (b - a).Magnitude then
		b, c = c, b
	end
	if (c - b).Magnitude > (b - a).Magnitude then
		a, c = c, a
	end
	local axis = (b - a).Unit
	local middle = a + axis * (c - a):Dot(axis)
	local rise = c - middle
	if rise.Magnitude < 0.002 then
		return
	end
	for _, vertex in { a, b } do
		local leg = vertex - middle
		if leg.Magnitude < 0.002 then
			continue
		end
		local up, back = rise.Unit, -leg.Unit
		local right = up:Cross(back)
		local sky = if right.Y < 0 then -right else right
		local thickness = if sky.Y < 0.99990 then math.min(depth, 0.10) else depth
		local w = Instance.new("WedgePart")
		w.Name = original.Name
		w.CFrame = CFrame.fromMatrix(
			middle + (rise + leg) * 0.5 - sky * (thickness * 0.5),
			right,
			up,
			back
		)
		w.Size = V(thickness, rise.Magnitude, leg.Magnitude)
		w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch = true, true, true, original.CanTouch
		w.Material, w.Color, w.MaterialVariant =
			original.Material, original.Color, original.MaterialVariant
		w.CollisionGroup, w.CastShadow = original.CollisionGroup, original.CastShadow
		w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		w.Parent = group
	end
end

function Paving.install(city: Instance, data: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local walk = city.Roads.CityV3.Sidewalk
	local previous = walk:FindFirstChild(label)
	if previous then
		assert(
			previous:GetAttribute("Revision") == data.revision,
			"Сначала восстановите предыдущее мощение"
		)
		return { unchanged = true }
	end
	local archive = Storage:FindFirstChild("_archive") or Instance.new("Folder")
	archive.Name, archive.Parent = "_archive", Storage
	local layer = Instance.new("Folder")
	layer.Name = label
	local old = Instance.new("Folder")
	old.Name = "Before" .. label .. "_" .. data.revision
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Include
	overlap.FilterDescendantsInstances = { walk }
	local targets = {}
	for _, spec in data.cuts do
		local cf = CFrame.new(table.unpack(spec.cf))
		local size = V(table.unpack(spec.size))
		local matching = {}
		for _, p in workspace:GetPartBoundsInBox(cf, V(0.4, 0.4, 0.4), overlap) do
			if
				p.ClassName == spec.class
				and (p.Position - cf.Position).Magnitude < 0.009
				and (p.Size - size).Magnitude < 0.009
				and p.CFrame.RightVector:Dot(cf.RightVector) > 0.99999
				and p.CFrame.UpVector:Dot(cf.UpVector) > 0.99999
			then
				table.insert(matching, p)
			end
		end
		assert(#matching == 1, ("Изменилась плитка %.2f, %.2f"):format(cf.X, cf.Z))
		local source = matching[1]
		local d = if source:IsA("WedgePart") then source.Size.X else source.Size.Y
		table.insert(targets, source)
		for _, tri in spec.graded do
			triangle(layer, source, tri, d)
		end
	end
	old.Parent = archive
	for _, p in targets do
		local ref = Instance.new("ObjectValue")
		ref.Name = "StreetParent"
		ref.Value = p.Parent
		ref.Parent = p
		p.Parent = old
	end
	layer:SetAttribute("Revision", data.revision)
	layer:SetAttribute("Archive", old.Name)
	layer.Parent = walk
	return { originals = #targets, parts = #layer:GetChildren(), archive = old:GetFullName() }
end

function Paving.restore(city: Instance): number
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local root = city.Roads.CityV3.Sidewalk
	local layer = root:FindFirstChild(label)
	if not layer then
		return 0
	end
	local archive = Storage._archive
	local saved = assert(archive:FindFirstChild(layer:GetAttribute("Archive") :: string))
	layer.Name = "Removed" .. label .. "_" .. DateTime.now().UnixTimestampMillis
	layer.Parent = archive
	local n = 0
	for _, p in saved:GetChildren() do
		local target = p:FindFirstChild("StreetParent")
		if target and target:IsA("ObjectValue") and target.Value then
			p.Parent = target.Value
			target.Parent = saved
			n += 1
		end
	end
	return n
end
return Paving
