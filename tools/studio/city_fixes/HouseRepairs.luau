--!strict
-- Replacement shells come from dressed and moderation-checked city copies.
-- Keep the parcel name, its address, and the existing walk to its threshold.
local Repairs = {}

local sites = {
	{
		parcel = "In_Russian_Soviet_Panel_House_Panelka_205",
		previous = "In_Russian_Soviet_Panel_House_Panelka",
		source = "In_House_Aparment_Russia",
		ratio = 0.72,
		donor = { "Business", "In_House_Aparment_Russia_010" },
		front = Vector3.new(1.0, 0, 0.012).Unit,
		threshold = Vector3.new(1325.798, 0, 1127.455),
	},
	{
		parcel = "In_Post_Soviet_Modular_House_109",
		previous = "In_Post_Soviet_Modular_House",
		source = "In_Soviet_Block_Apartment",
		ratio = 0.795,
		donor = { "Residential", "In_Soviet_Block_Apartment_030" },
		front = Vector3.new(-0.175, 0, 0.985).Unit,
		threshold = Vector3.new(-659.104, 0, 1263.186),
	},
}

function Repairs.apply(city: Instance): { string }
	assert(not game:GetService("RunService"):IsRunning(), "Требуется Edit")
	local archives = assert(game.ServerStorage:FindFirstChild("_archive"))
	local saved = archives:FindFirstChild("AcceptanceHousing") or Instance.new("Folder", archives)
	saved.Name = "AcceptanceHousing"
	local results = {}
	for _, site in sites do
		local parcel = city.Residential.CityV3:FindFirstChild(site.parcel) :: Model
		assert(parcel and parcel:GetAttribute("CityBuilding"), site.parcel)
		if parcel:GetAttribute("ReplacementHousing") == site.source then
			continue
		end
		assert(
			parcel:GetAttribute("PaletteSource") == site.previous,
			"Участок уже изменён: " .. site.parcel
		)
		local prototype = workspace.Palette.Buildings:FindFirstChild(site.source) :: Model
		local donor = city[site.donor[1]].CityV3:FindFirstChild(site.donor[2]) :: Model
		assert(donor and donor:GetAttribute("PaletteSource") == site.source)
		local shell = donor:Clone()
		local originalScale = prototype:GetScale()
		for _, child in shell:GetChildren() do
			if not prototype:FindFirstChild(child.Name) then
				child:Destroy()
			end
		end
		shell:ScaleTo(originalScale * site.ratio)
		local oldBox, size = shell:GetBoundingBox()
		local targetCentre = site.threshold - site.front * (size.Z / 2 + 0.8)
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances =
			Enum.RaycastFilterType.Include, { workspace.Terrain }
		local hit = assert(
			workspace:Raycast(targetCentre + Vector3.yAxis * 16, -Vector3.yAxis * 40, params)
		)
		local orient = CFrame.fromMatrix(
			Vector3.new(targetCentre.X, hit.Position.Y + size.Y / 2 + 0.025, targetCentre.Z),
			Vector3.new(site.front.Z, 0, -site.front.X),
			Vector3.yAxis,
			site.front
		)
		shell:PivotTo(orient * oldBox:ToObjectSpace(shell:GetPivot()))
		shell.Name = site.parcel
		shell:SetAttribute("PaletteSource", site.source)
		shell:SetAttribute("ReplacementHousing", site.source)
		shell:SetAttribute("OriginalParcelSource", site.previous)
		local walk = assert(parcel:FindFirstChild("Подход"))
		local layer = parcel.Parent
		parcel.Parent = saved
		walk.Parent = shell
		shell.Parent = layer
		table.insert(results, site.parcel .. " → " .. site.source)
	end
	return results
end
return Repairs
