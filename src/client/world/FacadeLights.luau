--!strict
-- The installer sampled actual glass triangles. Each compact record is the
-- pane centre and its full width/height vectors, relative to the source mesh.
local Collection = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local FacadeLights = {}
local palette = {
	Color3.fromRGB(242, 202, 142),
	Color3.fromRGB(209, 178, 139),
	Color3.fromRGB(226, 195, 163),
	Color3.fromRGB(176, 190, 190),
}
local function panes(mesh: MeshPart): Folder
	local folder = Instance.new("Folder")
	folder.Name = "LocalEveningWindows"
	local pattern = mesh:GetAttribute("EveningPanes")
	if typeof(pattern) ~= "string" then
		return folder
	end
	local ok, values = pcall(function()
		return HttpService:JSONDecode(pattern)
	end)
	if not ok or typeof(values) ~= "table" then
		return folder
	end
	for _, cell in values do
		local size = mesh.Size
		local center = Vector3.new(cell[1], cell[2], cell[3]) * size
		local right = Vector3.new(cell[4], cell[5], cell[6]) * size
		local up = Vector3.new(cell[7], cell[8], cell[9]) * size
		local normal = right:Cross(up).Unit
		-- Some FBX glass is opaque and carries inward-facing triangles. Use the
		-- glass mesh centre; a building pivot can include a freestanding sign.
		if normal:Dot(center) < 0 then
			normal, right = -normal, -right
		end
		local part = Instance.new("Part")
		part.Name = "Window"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow =
			true, false, false, false, false
		part.Material, part.Color, part.Transparency = Enum.Material.Neon, palette[cell[10]], 0.17
		part.Size = Vector3.new(right.Magnitude * 0.86, up.Magnitude * 0.85, 0.025)
		part.CFrame = mesh.CFrame * CFrame.fromMatrix(center + normal * 0.12, right.Unit, up.Unit)
		part.Parent = folder
	end
	folder.Parent = mesh
	return folder
end
function FacadeLights.new()
	local windows: { [MeshPart]: Folder } = {}
	local signs: { [Instance]: () -> () } = {}
	local function clear()
		for p, folder in windows do
			folder:Destroy()
			windows[p] = nil
		end
		for p, restore in signs do
			restore()
			signs[p] = nil
		end
	end
	local function refresh(at: Vector3)
		local nearby = {}
		for _, p in Collection:GetTagged("SamaraHomeGlazing") do
			if p:IsA("MeshPart") and p:IsDescendantOf(workspace) then
				local distance = (p.Position - at).Magnitude
				if distance < 270 then
					table.insert(nearby, { mesh = p, distance = distance })
				end
			end
		end
		table.sort(nearby, function(a, b)
			return a.distance < b.distance
		end)
		local keep: { [MeshPart]: boolean } = {}
		for i = 1, math.min(14, #nearby) do
			local p = nearby[i].mesh
			keep[p] = true
			if not windows[p] then
				windows[p] = panes(p)
			end
		end
		for p, folder in windows do
			if not keep[p] then
				folder:Destroy()
				windows[p] = nil
			end
		end
		local active: { [Instance]: boolean } = {}
		for _, p in Collection:GetTagged("SamaraEveningSign") do
			local mount = if p:IsA("SurfaceGui") then (p.Adornee or p.Parent) else p
			if
				not mount
				or not mount:IsA("BasePart")
				or not mount:IsDescendantOf(workspace)
				or (mount.Position - at).Magnitude > 250
			then
				continue
			end
			active[p] = true
			if signs[p] then
				continue
			end
			if p:IsA("SurfaceGui") then
				local influence, brightness = p.LightInfluence, p.Brightness
				p.LightInfluence, p.Brightness =
					math.min(0.15, influence), math.max(1.25, brightness)
				signs[p] = function()
					p.LightInfluence, p.Brightness = influence, brightness
				end
			elseif p:IsA("MeshPart") then
				local material = p.Material
				p.Material = Enum.Material.Neon
				signs[p] = function()
					p.Material = material
				end
			end
		end
		for p, restore in signs do
			if not active[p] then
				restore()
				signs[p] = nil
			end
		end
	end
	return { refresh = refresh, clear = clear }
end
return table.freeze(FacadeLights)
