--!strict
-- Tag individual renderers: a streamed model can gain and lose children independently.
local Collection = game:GetService("CollectionService")
local detail = {
	street_lamp_01 = true,
	shrub_02 = true,
	metal_tool_chest = true,
	Night_bench_park = true,
	modular_chainlink_fence = true,
}
-- These small, stationary renderers can remain streamed long after the player
-- has left a district. Never classify a vehicle, tree canopy or traffic sign.
local smallProps = {
	Flowerbed_Game = true,
	Bush_Spreading = true,
	Bush_Round = true,
	Night_bench_park = true,
	Night_soviet_bin = true,
	In_Wheeled_Bin_02 = true,
	Night_postbox_russian = true,
}
local smallFittings = {
	DoorHandle = true,
	CanopySupports = true,
	PorchLightGlass = true,
	DoorFrame = true,
	Stoop = true,
}
local Tags = {}
function Tags.start(city: Instance)
	local function tag(item: Instance)
		if item:IsA("BillboardGui") then
			Collection:AddTag(item, "SamaraCityBillboard")
		elseif item:IsA("MeshPart") then
			local model = item:FindFirstAncestorOfClass("Model")
			while model and model ~= city do
				if detail[model:GetAttribute("PaletteSource")] then
					Collection:AddTag(item, "SamaraStreetDetail")
					break
				end
				local source = model:GetAttribute("PaletteSource")
				local baseName = string.gsub(model.Name, "_%d+$", "")
				if
					smallProps[source]
					or smallProps[baseName]
					or (model:GetAttribute("CityBuilding") == true and smallFittings[item.Name])
				then
					Collection:AddTag(item, "SamaraSmallStreetProp")
					break
				end
				model = model:FindFirstAncestorOfClass("Model")
			end
		end
	end
	city.DescendantAdded:Connect(tag)
	city.DescendantRemoving:Connect(function(item)
		if Collection:HasTag(item, "SamaraStreetDetail") then
			Collection:RemoveTag(item, "SamaraStreetDetail")
		end
		if Collection:HasTag(item, "SamaraSmallStreetProp") then
			Collection:RemoveTag(item, "SamaraSmallStreetProp")
		end
		if Collection:HasTag(item, "SamaraCityBillboard") then
			Collection:RemoveTag(item, "SamaraCityBillboard")
		end
	end)
	for _, item in city:GetDescendants() do
		tag(item)
	end
end
return Tags
