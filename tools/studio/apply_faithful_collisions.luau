--!strict
-- Apply one Studio-local .collision.json to a selected, correctly scaled FBX.
local selection = game:GetService("Selection"):Get()
local studio = game:GetService("StudioService")
local history = game:GetService("ChangeHistoryService")
assert(not game:GetService("RunService"):IsRunning(), "Остановите Play")
assert(#selection == 1 and selection[1]:IsA("Model"), "Выберите одну модель")
local model = selection[1] :: Model
local file = studio:PromptImportFileAsync({ "json" })
if not file then
	return
end
local data = game:GetService("HttpService"):JSONDecode(file:GetBinaryContents())
assert(data.asset == model.Name and data.units == "stud", "Проверьте модель, JSON и единицы")
local old = model:FindFirstChild("FaithfulCollisions")
assert(not old or old:GetAttribute("FaithfulGenerated") == true, "Имя папки занято")
-- Measure the visual parts in model axes, excluding previously generated Parts.
local basis = model:GetPivot()
local lo = Vector3.new(math.huge, math.huge, math.huge)
local hi = -lo
local meshes: { MeshPart } = {}
for _, item in model:GetDescendants() do
	if item:IsA("MeshPart") then
		table.insert(meshes, item)
		local frame = basis:ToObjectSpace(item.CFrame)
		for _, x in { -0.5, 0.5 } do
			for _, y in { -0.5, 0.5 } do
				for _, z in { -0.5, 0.5 } do
					local p = frame * (item.Size * Vector3.new(x, y, z))
					lo, hi = lo:Min(p), hi:Max(p)
				end
			end
		end
	end
end
assert(#meshes > 0, "Нет MeshPart")
local pivot = model:FindFirstChild("SourcePivot", true)
local center = (lo + hi) * 0.5
local origin = if pivot and pivot:IsA("Attachment") then pivot.WorldCFrame
	elseif pivot and pivot:IsA("BasePart") then pivot.CFrame
	else basis * CFrame.new(center.X, lo.Y, center.Z)
local group = Instance.new("Folder")
group.Name = "FaithfulCollisions"
group:SetAttribute("FaithfulGenerated", true)
for name, box in data.boxes do
	local p = Instance.new("Part")
	local r = box.rotation
	p.Name = name
	p.Size = Vector3.new(box.size[1], box.size[2], box.size[3])
	p.CFrame = origin * CFrame.new(box.center[1], box.center[2], box.center[3],
		r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
	p.Anchored, p.Transparency, p.CanTouch = true, 1, false
	p.CanCollide, p.CanQuery = box.canCollide ~= false, box.canQuery ~= false
	p.Parent = group
end
history:SetWaypoint("До коллизии")
for _, mesh in meshes do
	mesh.CanCollide, mesh.CanTouch = false, false
end
if old then
	old:Destroy()
end
group.Parent = model
history:SetWaypoint("Коллизия модели")
