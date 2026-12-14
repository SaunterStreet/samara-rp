--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local CatalogPanel = {}
function CatalogPanel.render(
	parent: Frame,
	panel: string?,
	state: any,
	request: any,
	button: any
): boolean
	if panel ~= "Catalog" then
		return false
	end
	local list = Instance.new("ScrollingFrame")
	list.Name, list.BackgroundTransparency, list.BorderSizePixel = "VehicleCatalog", 1, 0
	list.Size, list.Position = UDim2.new(1, -36, 1, -70), UDim2.fromOffset(18, 60)
	list.ScrollBarThickness, list.CanvasSize = 5, UDim2.fromOffset(0, #(state.Catalog or {}) * 68)
	list.Parent = parent
	for i, row in state.Catalog or {} do
		button(
			list,
			"Car_" .. row.Id,
			row.Name
				.. " • "
				.. (if row.RewardOnly then L10n.text("Text.7703321ebe05") else L10n.money(row.Price))
				.. "\n"
				.. row.Class
				.. (if row.Owned then L10n.text("Text.28069b582649") else ""),
			UDim2.new(1, -10, 0, 60),
			UDim2.fromOffset(0, (i - 1) * 68),
			function()
				request(if row.RewardOnly then "SpawnPersonal" else "InspectCar", row.Id)
			end,
			true
		)
	end
	return true
end
return CatalogPanel
