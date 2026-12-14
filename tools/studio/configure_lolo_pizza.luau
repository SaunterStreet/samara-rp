--!strict
-- Legacy filename retained; current shared COL setup follows.
-- Edit Command Bar: select imported building Models, or a Folder containing them.
-- COL_* meshes are already single convex boxes; CollisionFidelity is read-only
-- in this workflow and is deliberately never assigned.
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")
local History = game:GetService("ChangeHistoryService")
if RunService:IsRunning() then
	warn("Colliders: останови Play; скрипт работает только в Edit")
	return
end

local function hasCollider(root: Instance): boolean
	for _, item in root:GetDescendants() do
		if item:IsA("BasePart") and string.sub(item.Name, 1, 4) == "COL_" then
			return true
		end
	end
	return false
end

local targets: { [BasePart]: boolean } = {}
local skipped = 0
local function collect(root: Instance)
	if root:IsA("Model") then
		if hasCollider(root) then
			for _, item in root:GetDescendants() do
				if item:IsA("BasePart") then
					targets[item] = true
				end
			end
		else
			skipped += 1
			warn(`Colliders: {root:GetFullName()} без COL_*; пропущено`)
		end
	elseif root:IsA("Folder") then
		for _, child in root:GetChildren() do
			collect(child)
		end
	end
end

for _, root in Selection:Get() do
	collect(root)
end
if next(targets) == nil then
	warn(
		"Colliders: выдели импортированные модели зданий или папку с ними"
	)
	return
end
local recording =
	History:TryBeginRecording("ConfigureBuildingColliders", "Настроить COL_* зданий")
if not recording then
	warn("Colliders: запись Undo недоступна; изменений нет")
	return
end
local colliders = 0
local visuals = 0
for part in targets do
	part.Anchored = true
	part.CanTouch = false
	if string.sub(part.Name, 1, 4) == "COL_" then
		part.Transparency = 1
		part.CanCollide = true
		part.CanQuery = true
		part.CastShadow = false
		colliders += 1
	else
		part.CanCollide = false
		part.CanQuery = false
		visuals += 1
	end
end
History:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
print(
	`Colliders: {colliders} COL_*, {visuals} визуальных частей; пропущено {skipped} моделей. Проверь входы ходьбой в Play.`
)
