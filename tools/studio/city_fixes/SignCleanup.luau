--!strict
-- Generated districts only. The owner's Center and palette are outside these layers.
local Cleanup = {}

local labelledParts: { [string]: { [string]: boolean } } = {
	Factory_Workshop = { F_07_00 = true },
	Center_Merchant_Brick = { F_08_00 = true, F_09_00 = true },
	Center_Merchant_Corner = { F_10_00 = true },
	Center_Stalinka_Corner = { F_09_00 = true },
	Center_Stalinka_Avenue = { F_10_00 = true, F_11_00 = true },
	Center_Cafe = { F_10_00 = true },
	Center_Cafe_Terrace = { F_10_00 = true },
	Center_Mall = { F_09_00 = true },
	Center_Hospital = { F_09_00 = true, F_10_00 = true },
	Center_Police = { F_10_00 = true },
	Center_Market = { F_10_00 = true },
}

function Cleanup.archive(): Folder
	local storage = game:GetService("ServerStorage")
	local root = storage:FindFirstChild("_archive") or Instance.new("Folder")
	root.Name, root.Parent = "_archive", storage
	local folder = root:FindFirstChild("CityFacadeAcceptance") or Instance.new("Folder")
	folder.Name, folder.Parent = "CityFacadeAcceptance", root
	return folder :: Folder
end

function Cleanup.put(item: Instance, archive: Instance)
	item:SetAttribute("PreviousParent", (item.Parent :: Instance):GetFullName())
	item.Parent = archive
end

function Cleanup.unwanted(model: Model, mesh: MeshPart): boolean
	local source = model:GetAttribute("PaletteSource")
	if source == "khrushchevka-small" then
		return mesh.Name:match("^PolishSign_") ~= nil
			or mesh.TextureID:match("%d+") == "122790915320906"
	end
	local known = labelledParts[source]
	-- The owner's correct civic fascia was remade on an existing school/store sign mesh.
	return (known and known[mesh.Name] == true and not mesh:FindFirstChild("CivicFascia")) or false
end

function Cleanup.apply(city: Instance): any
	assert(
		not game:GetService("RunService"):IsRunning() and city == workspace.City,
		"Требуется Workspace.City в Edit"
	)
	local archive = Cleanup.archive()
	local report = { buildings = 0, removed = 0, dormitory = 0, workshop = 0 }
	for _, zone in city:GetChildren() do
		local layer = zone.Name ~= "Center" and zone:FindFirstChild("CityV3")
		if not layer then
			continue
		end
		for _, item in layer:GetChildren() do
			if not item:IsA("Model") or not item:GetAttribute("CityBuilding") then
				continue
			end
			local modified = false
			if
				item:GetAttribute("PaletteSource") == "Center_Market"
				and not item:FindFirstChild("F_09_00", true)
			then
				for _, old in archive:GetChildren() do
					if
						old.Name == "F_09_00"
						and old:GetAttribute("PreviousParent") == item:GetFullName()
					then
						old.Parent = item
						break
					end
				end
			end
			for _, mesh in item:GetDescendants() do
				if
					mesh:IsA("MeshPart")
					and not mesh:GetAttribute("FacadeDetail")
					and Cleanup.unwanted(item, mesh)
				then
					Cleanup.put(mesh, archive)
					report.removed += 1
					modified = true
				end
			end
			if modified then
				report.buildings += 1
				if item:GetAttribute("PaletteSource") == "khrushchevka-small" then
					report.dormitory += 1
				end
				if item:GetAttribute("PaletteSource") == "Factory_Workshop" then
					report.workshop += 1
				end
			end
		end
	end
	return report
end

return Cleanup
