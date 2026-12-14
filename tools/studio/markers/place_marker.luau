local TYPE = "Desk" -- Первая строка: Spawn, Desk, Station, Address, Parking, Waypoint, Stop, PedestrianZone, MapLabel, Streetlight.
local ATTRIBUTES = { Id = "Depot", Label = "Курьерская служба" } -- Пример для Desk. Для Stop: Route="Tram", Order=1, Label="Вокзал".
local Studio = game:GetService("RunService")
assert(not Studio:IsRunning(), "Остановите Play")
local city = assert(workspace:FindFirstChild("City"), "Создайте Workspace.City")
local schema = require(game.ReplicatedStorage.Shared.world.MarkerSchema)
local fields = assert(schema.Types[TYPE], "Неизвестная папка маркеров")
for _, field in fields do
	assert(
		ATTRIBUTES[field] ~= nil,
		"Укажите атрибут "
			.. field
			.. " в первой группе настроек"
	)
end
local change = game:GetService("ChangeHistoryService")
local record = change:TryBeginRecording("PlaceCityMarker")
local function folder(parent, name)
	local result = parent:FindFirstChild(name)
	if not result then
		result = Instance.new("Folder")
		result.Name, result.Parent = name, parent
	end
	return result
end
local selected = game:GetService("Selection"):Get()[1]
local camera = workspace.CurrentCamera
local cf = camera.CFrame * CFrame.new(0, 0, -10)
if selected and (selected:IsA("Model") or selected:IsA("BasePart")) then
	local frame, size
	if selected:IsA("Model") then
		frame, size = selected:GetBoundingBox()
	else
		frame, size = selected.CFrame, selected.Size
	end
	local p = frame:PointToWorldSpace(Vector3.new(0, -size.Y / 2 + 0.5, size.Z / 2 + 3))
	cf = CFrame.lookAt(p, p + frame.ZVector)
end
local part = Instance.new("Part")
part.Name = TYPE
	.. "_"
	.. tostring(ATTRIBUTES.Id or ATTRIBUTES.Route or "City")
	.. tostring(ATTRIBUTES.Order or "")
part.Size = if TYPE == "PedestrianZone" then Vector3.new(12, 1, 12) else Vector3.one
part.Anchored, part.Transparency, part.CanCollide, part.CanQuery, part.CanTouch =
	true, 1, false, false, false
part.CFrame = cf
for name, value in ATTRIBUTES do
	part:SetAttribute(name, value)
end
part.Parent = folder(folder(city, "Markers"), TYPE)
game:GetService("Selection"):Set({ part })
if record then
	change:FinishRecording(record, Enum.FinishRecordingOperation.Commit)
end
print("Поставлен " .. part:GetFullName())
