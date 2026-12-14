--!strict
-- Rib spans measured by raycasting the four actual sheet-metal faces.
-- Door openings, panel recesses and the pitched roof break the spans.
local Collection = game:GetService("CollectionService")
local SheetMetalDetail = {}
-- x, y, z, height, step x, step z, repeats, outward x, outward z (source studs)
local spans = {
	{ 13.93, 5.46, 19.71, 10.32, 0.0, -1.08, 17, 1, 0 },
	{ 13.86, 5.46, 1.35, 10.32, 0.0, -1.08, 8, 1, 0 },
	{ 13.93, 5.46, -7.29, 10.32, 0.0, -1.08, 14, 1, 0 },
	{ -13.93, 5.46, -21.87, 10.32, 0.0, 1.08, 35, -1, 0 },
	{ -13.93, 9.18, 15.93, 2.88, 0.0, 1.08, 3, -1, 0 },
	{ -13.93, 5.46, 19.17, 10.32, 0.0, 1.08, 2, -1, 0 },
	{ -12.67, 5.58, 20.65, 10.56, 1.08, 0.0, 2, 0, 1 },
	{ -10.51, 5.7, 20.65, 10.8, 1.08, 0.0, 2, 0, 1 },
	{ -8.35, 5.82, 20.65, 11.04, 0.0, 0.0, 1, 0, 1 },
	{ -7.27, 5.94, 20.65, 11.28, 1.08, 0.0, 2, 0, 1 },
	{ 6.77, 5.94, 20.65, 11.28, 0.0, 0.0, 1, 0, 1 },
	{ 7.85, 5.82, 20.65, 11.04, 1.08, 0.0, 2, 0, 1 },
	{ 10.01, 5.7, 20.65, 10.8, 1.08, 0.0, 2, 0, 1 },
	{ 12.17, 5.58, 20.65, 10.56, 0.0, 0.0, 1, 0, 1 },
	{ 13.25, 5.46, 20.65, 10.32, 0.0, 0.0, 1, 0, 1 },
	{ 12.67, 5.58, -22.25, 10.56, -1.08, 0.0, 2, 0, -1 },
	{ 10.51, 5.7, -22.25, 10.8, -1.08, 0.0, 2, 0, -1 },
	{ 8.35, 5.82, -22.25, 11.04, 0.0, 0.0, 1, 0, -1 },
	{ 7.27, 5.94, -22.25, 11.28, -1.08, 0.0, 2, 0, -1 },
	{ 5.11, 6.06, -22.25, 11.52, 0.0, 0.0, 1, 0, -1 },
	{ 4.03, 6.18, -22.25, 11.76, -1.08, 0.0, 8, 0, -1 },
	{ -4.61, 6.06, -22.25, 11.52, -1.08, 0.0, 2, 0, -1 },
	{ -6.77, 5.94, -22.25, 11.28, 0.0, 0.0, 1, 0, -1 },
	{ -7.85, 5.82, -22.25, 11.04, -1.08, 0.0, 2, 0, -1 },
	{ -10.01, 5.7, -22.25, 10.8, -1.08, 0.0, 2, 0, -1 },
	{ -12.17, 5.58, -22.25, 10.56, 0.0, 0.0, 1, 0, -1 },
	{ -13.25, 5.46, -22.25, 10.32, 0.0, 0.0, 1, 0, -1 },
}
local function make(mesh: MeshPart): Folder
	local folder = Instance.new("Folder")
	folder.Name = "LocalSheetMetal"
	local relative = mesh:GetAttribute("SheetRoot")
	local ratio = mesh:GetAttribute("SheetScale")
	if typeof(relative) ~= "CFrame" or typeof(ratio) ~= "number" then
		return folder
	end
	local origin = mesh.CFrame * relative
	for _, r in spans do
		for i = 0, r[7] - 1 do
			local part = Instance.new("Part")
			part.Name = "Fold"
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow =
				true, false, false, false, false
			part.Color = mesh.Color:Lerp(Color3.fromRGB(70, 79, 80), 0.26)
			part.Material = Enum.Material.Metal
			part.Size = Vector3.new(0.105, r[4], 0.105) * ratio
			part.CFrame = origin
				* CFrame.new(
					Vector3.new(
						r[1] + r[5] * i + r[8] * 0.036,
						r[2],
						r[3] + r[6] * i + r[9] * 0.036
					) * ratio
				)
			part.Parent = folder
		end
	end
	folder.Parent = mesh
	return folder
end
function SheetMetalDetail.new()
	local active: { [MeshPart]: Folder } = {}
	local function clear()
		for p, group in active do
			group:Destroy()
			active[p] = nil
		end
	end
	local function update(at: Vector3)
		local ranked = {}
		for _, p in Collection:GetTagged("SamaraSheetMetal") do
			if p:IsA("MeshPart") and p:IsDescendantOf(workspace) then
				local d = (at - p.Position).Magnitude
				if d < (if active[p] then 100 else 90) then
					table.insert(ranked, { p = p, d = d })
				end
			end
		end
		table.sort(ranked, function(a, b)
			return a.d < b.d
		end)
		local selected: { [MeshPart]: boolean } = {}
		for i = 1, math.min(#ranked, 3) do
			selected[ranked[i].p] = true
		end
		for p, group in active do
			if not selected[p] then
				group:Destroy()
				active[p] = nil
			end
		end
		for p in selected do
			if not active[p] then
				active[p] = make(p)
			end
		end
	end
	return { update = update, clear = clear }
end
return table.freeze(SheetMetalDetail)
