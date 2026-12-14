--!strict
-- Edit-only final preparation of the canonical, already curated Round 2 templates.
-- Import/selection provenance: docs/ASSET_SOURCES.md. Geometry is source-controlled
-- in assets/creator-store/templates.rbxmx; do not rerun the legacy Round 1 importer
-- over it. This pass is safe to repeat and does not rescale fitted bodies again.
assert(not game:GetService("RunService"):IsRunning(), "Stop Play before preparing art")
local root = game.ServerStorage:WaitForChild("CreatorStoreTemplates")
for _, name in
	{
		"YantarHatchBody",
		"VolnaClassicBody",
		"ParkedBusBody",
		"CitizenAvatars",
		"CityStalinka",
		"CityMerchant",
		"CityKhrushchevka",
		"CityPanelBlock",
		"CityBuildingB",
		"CityBuildingC",
		"CityBuildingE",
		"CityCornerShop",
		"SamaraStationGranite",
	}
do
	assert(root:FindFirstChild(name), "Sync the canonical Round 2 template: " .. name)
end
for _, instance in root:GetDescendants() do
	assert(not instance:IsA("LuaSourceContainer"), "Imported code: " .. instance:GetFullName())
	assert(
		not instance:IsA("Tool") and not instance:IsA("PackageLink"),
		"Unsafe imported container"
	)
	if instance:IsA("BasePart") then
		instance.Anchored, instance.Massless = true, true
		instance.CanCollide, instance.CanTouch, instance.CanQuery = false, false, false
		if instance:IsA("MeshPart") then
			instance.CollisionFidelity = Enum.CollisionFidelity.Box
		end
	end
end
local avatars = root:WaitForChild("CitizenAvatars")
assert(#avatars:GetChildren() == 9, "Exactly nine bounded atmospheric residents")
for index = 1, 9 do
	local citizen = avatars:FindFirstChild(string.format("Citizen%02d", index))
	assert(citizen and citizen:FindFirstChildOfClass("Humanoid"), "Missing baked R15")
end
