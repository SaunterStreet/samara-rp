--!strict
-- Run on the observing client near the owner's parked vehicle after the owner changes cosmetics.
local p = game.Players.LocalPlayer
local vehicles = assert(workspace:FindFirstChild("Vehicles"), "No live vehicle folder")
local sightings = {}
for _, m in vehicles:GetChildren() do
	if m:GetAttribute("VehicleKind") ~= "Personal" or m:GetAttribute("OwnerUserId") == p.UserId then
		continue
	end
	local root = m:FindFirstChild("Chassis")
	local front = root and root:FindFirstChild("FrontRegistration")
	local rear = root and root:FindFirstChild("RearRegistration")
	if front and rear then
		local a = front:FindFirstChildWhichIsA("TextLabel", true)
		local b = rear:FindFirstChildWhichIsA("TextLabel", true)
		assert(
			a and b and a.Text == b.Text and a.Text == m:GetAttribute("Registration"),
			"Front and rear registrations disagree"
		)
		local rims, tinted, metallic, designs = 0, 0, 0, 0
		for _, v in m:GetDescendants() do
			if
				v:IsA("BasePart")
				and v:GetAttribute("EnamelReflectance") ~= nil
				and v.Material == Enum.Material.Metal
			then
				metallic += 1
			elseif
				v.Name == "SelectedRimDesign"
				and v:IsA("Folder")
				and v:FindFirstChild("CenterCap")
			then
				designs += 1
			end
			if v:IsA("BasePart") and v:GetAttribute("FactoryFinishColor") then
				if v:GetAttribute("VehicleWheelArt") then
					rims += 1
				else
					tinted += 1
				end
			end
		end
		table.insert(sightings, {
			owner = m:GetAttribute("OwnerUserId"),
			car = m:GetAttribute("CatalogId"),
			plate = a.Text,
			rim = m:GetAttribute("RimOption"),
			tint = m:GetAttribute("TintOption"),
			rimParts = rims,
			coat = m:GetAttribute("CoatOption"),
			metallicPanels = metallic,
			customWheels = designs,
			glassParts = tinted,
		})
	end
end
return game.HttpService:JSONEncode(sightings)
