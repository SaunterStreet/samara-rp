--!strict
-- Client Command Bar in a stationary, private Studio Play after the normal measurement.
-- Compare source meshes against the actual local proxies picked by StreetPropLOD.
local Run = game:GetService("RunService")
local Analysis = game:GetService("SceneAnalysisService")
local Stats = game:GetService("Stats")
local Http = game:GetService("HttpService")
assert(Run:IsStudio() and Run:IsClient() and game.GameId == 0, "Local Studio Play client required")
local camera = assert(workspace.CurrentCamera, "The local viewport has no camera")
local origin = camera.CFrame
local detail = assert(workspace:FindFirstChild("StreetDetailLocal"), "StreetPropLOD is not running")
local city = assert(workspace:FindFirstChild("City"))
local compared = {
	Night_bench_park = true,
	modular_chainlink_fence = true,
	metal_tool_chest = true,
	street_lamp_01 = true,
	shrub_02 = true,
}
local sources: { [string]: { Model } } = {}
for _, obj in city:GetDescendants() do
	if obj:IsA("Model") and compared[obj:GetAttribute("PaletteSource")] then
		sources[obj.Name] = sources[obj.Name] or {}
		table.insert(sources[obj.Name], obj)
	end
end
local function assertCamera()
	local now = camera.CFrame
	assert(
		(now.Position - origin.Position).Magnitude < 0.02
			and origin.LookVector:Dot(now.LookVector) > 0.99999,
		"Camera moved; repeat this stationary test"
	)
end
local function medians()
	local opaque, terrain, total = {}, {}, {}
	for i = 1, 9 do
		Run.RenderStepped:Wait()
		assertCamera()
		local passes = Analysis:GetTriangleCompositionAsync().Children
		local count, land = 0, 0
		for _, row in passes do
			if row.Name == "Opaque" then
				count = row.Sizes.Triangles
			end
			if row.Name == "Terrain" then
				land = row.Sizes.Triangles
			end
		end
		if i > 2 then
			table.insert(opaque, count)
			table.insert(terrain, land)
			table.insert(total, Stats.SceneTriangleCount)
		end
	end
	table.sort(opaque)
	table.sort(terrain)
	table.sort(total)
	return { opaque = opaque[4], terrain = terrain[4], total = total[4] }
end
local groups: { [string]: any } = {}
for _, proxy in detail:GetChildren() do
	local choices = sources[proxy.Name]
	if not choices or #choices ~= 1 then
		continue
	end
	local model = choices[1]
	local originals = {}
	for _, p in model:GetDescendants() do
		if p:IsA("MeshPart") and p.Transparency < 1 and p.LocalTransparencyModifier == 1 then
			table.insert(originals, p)
		end
	end
	if #originals == 0 then
		continue
	end
	local k = model:GetAttribute("PaletteSource")
	groups[k] = groups[k] or {}
	table.insert(groups[k], { originals = originals, proxy = proxy })
end
local output = {}
for k, rows in groups do
	local saved: { [BasePart]: number } = {}
	local function change(p: BasePart, value: number)
		saved[p] = p.LocalTransparencyModifier
		p.LocalTransparencyModifier = value
	end
	local before = medians()
	local ok, high = pcall(function()
		for _, r in rows do
			assert(r.proxy.Parent == detail, "Proxy streamed out")
			for _, p in r.originals do
				assert(
					p:IsDescendantOf(city) and p.LocalTransparencyModifier == 1,
					"Source changed during measurement"
				)
				change(p, 0)
			end
			for _, p in r.proxy:GetChildren() do
				if p:IsA("BasePart") then
					change(p, 1)
				end
			end
		end
		return medians()
	end)
	for p, previous in saved do
		if p.Parent then
			p.LocalTransparencyModifier = previous
		end
	end
	if not ok then
		error(high)
	end
	local after = medians()
	table.insert(
		output,
		{ kind = k, streamedGroups = #rows, before = before, full = high, after = after }
	)
end
return Http:JSONEncode(output)
