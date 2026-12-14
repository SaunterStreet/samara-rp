--!strict
-- Edit / Command Bar. Select the imported model, then open its .roblox-materials.json.
local Selection = game:GetService("Selection")
local StudioService = game:GetService("StudioService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local History = game:GetService("ChangeHistoryService")

assert(not RunService:IsRunning(), "Остановите Play")
local selection = Selection:Get()
assert(#selection == 1 and selection[1]:IsA("Model"), "Выберите одну импортированную модель")
local root = selection[1]
local file = StudioService:PromptImportFileAsync({ "json" })
if not file then
	return
end
local expected = file.Name:match("^(.*)%.roblox%-materials%.json$")
assert(expected and (root.Name == expected or root:FindFirstChild(expected)), "JSON и имя импортированной модели должны совпадать")
type Spec = { alpha: boolean?, colorMap: string?, transparency: number?, doubleSided: boolean?, color: {number}? }
local materials: { [string]: Spec } = HttpService:JSONDecode(file:GetBinaryContents())
local count = 0
History:SetWaypoint("До настройки материалов")
for _, part in root:GetDescendants() do
	if not part:IsA("MeshPart") then
		continue
	end
	local spec = materials[part.Name]
	if not spec then
		continue
	end
	part.RenderFidelity = Enum.RenderFidelity.Automatic
	if spec.color then
		part.Color = Color3.fromRGB(spec.color[1], spec.color[2], spec.color[3])
	end
	part.Transparency = spec.transparency or 0
	if spec.doubleSided ~= nil then
		part.DoubleSided = spec.doubleSided
	end
	if spec.alpha and spec.colorMap then
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		local map = part.TextureID
		if map == "" and (not surface or surface.ColorMap == "") then
			warn(part:GetFullName(), "Назначьте RGBA-текстуру", spec.colorMap)
			continue
		end
		local appearance = surface or Instance.new("SurfaceAppearance")
		if map ~= "" then
			appearance.ColorMap = map
		end
		appearance.AlphaMode = Enum.AlphaMode.Transparency
		appearance.Parent = part
		part.TextureID = ""
		count += 1
	end
end
History:SetWaypoint("Материалы модели")
print("Поверхностей с альфа-каналом", count)
