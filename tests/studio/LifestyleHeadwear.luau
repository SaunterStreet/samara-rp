--!strict
-- Uses a copy of the actual R15 character. Removing a hat must respect existing hair opacity.
return function(art: any, avatar: Model): number
	local archivable = avatar.Archivable
	avatar.Archivable = true
	local copy = avatar:Clone()
	avatar.Archivable = archivable
	local hair = copy:FindFirstChildWhichIsA("Accessory")
	if not hair or hair.AccessoryType ~= Enum.AccessoryType.Hair then
		hair = Instance.new("Accessory")
		local handle = Instance.new("Part")
		handle.Name, handle.Parent = "Handle", hair
		local attach = Instance.new("Attachment")
		attach.Name, attach.Parent = "HairAttachment", handle
		hair.Parent = copy
	end
	local handle = (hair :: Accessory):FindFirstChild("Handle") :: BasePart
	art.dress(copy, nil)
	handle.Transparency = 0.35
	local initial = handle.Transparency
	local look = {
		Top = "Original",
		Bottom = "Original",
		Head = "Beanie",
		Shoes = "Original",
		Accessory = "Original",
	}
	local found = 0
	for _, style in { "Beanie", "Cap", "Beret" } do
		look.Head = style
		art.dress(copy, look)
		assert(
			handle.Transparency == 1 and copy:FindFirstChild("Hat", true),
			"Headwear hidden by R15 hair"
		)
		found += 1
	end
	look.Head = "Original"
	art.dress(copy, look)
	assert(
		handle.Transparency == initial and handle:GetAttribute("CityHairTransparency") == nil,
		"Hat removal lost original hair opacity"
	)
	art.dress(copy, nil)
	assert(
		handle.Transparency == initial and handle.Parent ~= nil,
		"Original hairstyle not restored"
	)
	art.dress(copy, nil, true)
	assert(handle.Transparency == 1, "A work cap also covers hair with no saved outfit")
	art.dress(copy, nil, false)
	assert(handle.Transparency == initial, "Ending work must restore original hair")
	look.Head = "Cap"
	art.dress(copy, look, false)
	assert(
		handle.Transparency == 1 and copy:FindFirstChild("Peak", true),
		"Personal cap must return after work"
	)
	copy:Destroy()
	return found
end
