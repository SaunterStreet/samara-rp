--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Visible narrow entries preserve a walking street with moped service access.
-- No invisible wall, client permission or economic/delivery rule is changed.
local Typography = require(script.Parent.CommercialIdentity)
local Street = {}
function Street.create(parent: Model)
	local model = Instance.new("Model")
	model.Name, model.Parent = "LeningradServiceEntries", parent
	for _, z in { -309, -55, -15, 247 } do
		for _, x in { -90, -84, -78, -72 } do
			local p = Instance.new("Part")
			p.Name, p.Shape, p.Anchored, p.CanTouch =
				"VisibleAccessBollard", Enum.PartType.Cylinder, true, false
			p.Size = Vector3.new(3.3, 0.6, 0.6)
			p.CFrame = CFrame.new(x, 1.65, z) * CFrame.Angles(0, 0, math.pi / 2)
			p.Color, p.Material, p.Parent = Color3.fromRGB(65, 76, 77), Enum.Material.Metal, model
			local stripe = p:Clone()
			stripe.Name, stripe.Size = "ReflectiveBand", Vector3.new(0.24, 0.64, 0.64)
			stripe.CFrame = CFrame.new(x, 2.65, z) * CFrame.Angles(0, 0, math.pi / 2)
			stripe.Color, stripe.CanCollide, stripe.CanQuery =
				Color3.fromRGB(225, 224, 201), false, false
			stripe.Parent = model
		end
	end
	for _, entry in { { -12, 0 }, { -58, 180 } } do
		local frame = CFrame.new(-88, 5.1, entry[1]) * CFrame.Angles(0, math.rad(entry[2]), 0)
		local sign = Instance.new("Part")
		sign.Name, sign.Anchored, sign.CanCollide, sign.CanQuery, sign.CanTouch =
			"ServiceAccessNotice", true, false, false, false
		sign.Size, sign.CFrame = Vector3.new(5, 2.8, 0.12), frame
		sign.Color, sign.Parent = Color3.fromRGB(45, 66, 73), model
		Typography.text(sign, L10n.source("Text.bfdd541c3046"), Color3.fromRGB(239, 231, 206))
		local pole = Instance.new("Part")
		pole.Name, pole.Anchored, pole.CanTouch = "NoticePole", true, false
		pole.Size, pole.CFrame = Vector3.new(0.16, 3.7, 0.16), frame * CFrame.new(0, -3.2, 0)
		pole.Color, pole.Material, pole.Parent =
			Color3.fromRGB(95, 106, 105), Enum.Material.Metal, model
	end
	model:SetAttribute("EntryClearGapStuds", 5.4)
end
return Street
