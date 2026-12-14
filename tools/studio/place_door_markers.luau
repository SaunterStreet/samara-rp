--!strict
-- Edit / Command Bar. The part's LookVector is the exterior return direction.
local Selection = game:GetService("Selection")
assert(not game:GetService("RunService"):IsRunning(), "Остановите Play")
local chosen = Selection:Get()
assert(
	#chosen == 1 and chosen[1]:IsA("Model"),
	"Выделите одну модель здания"
)
local model = chosen[1] :: Model
local presets = {
	{ "vokzal", "Station", "Вокзал" },
	{ "railway_station", "Station", "Вокзал" },
	{ "bank", "Bank", "Банк Сбор" },
	{ "merchant_brick", "PhoneShop", "Связист" },
	{ "phone", "PhoneShop", "Связист" },
	{ "dudo", "Pizzeria", "Дудо Пицца" },
	{ "pizza", "Pizzeria", "Дудо Пицца" },
	{ "dorm", "Dormitory", "Общежитие" },
	{ "workshop", "Workshop", "Учебный цех" },
	{ "factory", "Workshop", "Учебный цех" },
}
local id, label = model:GetAttribute("InteriorId"), model:GetAttribute("Label")
if typeof(id) ~= "string" then
	for _, p in presets do
		if string.find(model.Name:lower(), p[1], 1, true) then
			id, label = p[2], p[3]
			break
		end
	end
end
id = if typeof(id) == "string" then id else ""
label = if typeof(label) == "string" then label else model.Name
local city = workspace:FindFirstChild("City")
if not city then
	city = Instance.new("Folder")
	city.Name = "City"
	city.Parent = workspace
end
-- Link a marker outside the mesh hierarchy so it cannot alter future model bounds.
for _, v in city:GetDescendants() do
	if v:IsA("ObjectValue") and v.Name == "ExteriorBuilding" and v.Value == model and v.Parent then
		Selection:Set({ v.Parent })
		return
	end
end
local box = model:GetPivot()
local low = Vector3.new(math.huge, math.huge, math.huge)
local high = -low
for _, part in model:GetDescendants() do
	if part:IsA("BasePart") and not part.Name:match("^COL_") then
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					local corner = box:PointToObjectSpace(
						part.CFrame:PointToWorldSpace(part.Size * Vector3.new(x, y, z) * 0.5)
					)
					low = low:Min(corner)
					high = high:Max(corner)
				end
			end
		end
	end
end
assert(low.X < math.huge, "В модели нет деталей")
local center =
	box:PointToWorldSpace(Vector3.new((low.X + high.X) * 0.5, low.Y + 2.45, high.Z + 0.75))
local front = box:VectorToWorldSpace(Vector3.zAxis) * Vector3.new(1, 0, 1)
assert(front.Magnitude > 0.01, "Проверьте ориентацию модели")
local marker = Instance.new("Part")
marker.Name = "TODO_" .. (if id == "" then model.Name else id) .. "_Entrance"
marker.Size = Vector3.new(2.4, 4.5, 0.25)
marker.Anchored = true
marker.CanCollide, marker.CanTouch, marker.CanQuery = false, false, false
marker.Transparency = 1
marker.CFrame = CFrame.lookAt(center, center + front.Unit)
marker:SetAttribute("InteriorId", id)
marker:SetAttribute("Label", label)
local ref = Instance.new("ObjectValue")
ref.Name = "ExteriorBuilding"
ref.Value = model
ref.Parent = marker
marker.Parent = city
Selection:Set({ marker })
print(
	"Маркер выделен. Поставьте его у двери, проверьте InteriorId и Label."
)
