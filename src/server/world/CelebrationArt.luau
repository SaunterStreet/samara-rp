--!strict
local Colors = {
	Housewarming = { Color3.fromRGB(211, 126, 79), Color3.fromRGB(232, 197, 126) },
	Wedding = { Color3.fromRGB(229, 216, 184), Color3.fromRGB(142, 181, 147) },
	FamilyDay = { Color3.fromRGB(139, 172, 196), Color3.fromRGB(227, 174, 98) },
	Courtyard = { Color3.fromRGB(95, 163, 154), Color3.fromRGB(232, 158, 104) },
}
local Art = {}
function Art.place(parent: Instance, at: CFrame, kind: string): Model
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = "CelebrationDecor", Enum.ModelStreamingMode.Atomic
	local palette = (Colors :: any)[kind]
	local function piece(
		name: string,
		cf: CFrame,
		size: Vector3,
		color: Color3,
		ball: boolean?
	): Part
		local part = Instance.new("Part")
		part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow =
			name, true, false, false, false, false
		part.CFrame, part.Size, part.Color = at * cf, size, color
		part.Material = Enum.Material.SmoothPlastic
		if ball then
			part.Shape = Enum.PartType.Ball
		end
		part.Parent = model
		return part
	end
	local inside = kind == "Housewarming"
	local half, height = if inside then 3.3 else 5.2, if inside then 6.9 else 8.2
	for _, side in { -1, 1 } do
		piece(
			"Stand",
			CFrame.new(half * side, height / 2, 0),
			Vector3.new(0.17, height, 0.17),
			Color3.fromRGB(125, 98, 70)
		)
		for i = 1, 3 do
			local p = piece(
				"Balloon",
				CFrame.new(half * side + (i - 2) * 0.42, height - 0.38 + math.sin(i) * 0.46, 0),
				Vector3.new(0.83, 1.03, 0.81),
				palette[1 + i % 2],
				true
			)
			p.Material = Enum.Material.SmoothPlastic
		end
	end
	local last = Vector3.new(-half, height, 0)
	for i = 1, 12 do
		local x = i / 12
		local v = Vector3.new((2 * x - 1) * half, height - math.sin(x * math.pi) * 0.75, 0)
		piece(
			"Cord",
			CFrame.lookAt((last + v) / 2, v),
			Vector3.new(0.055, 0.055, (v - last).Magnitude),
			Color3.fromRGB(108, 94, 75)
		)
		local light = piece(
			"Lantern",
			CFrame.new(v - Vector3.yAxis * 0.18),
			Vector3.new(0.28, 0.33, 0.28),
			palette[1 + i % 2],
			true
		)
		light.Material = Enum.Material.Neon
		last = v
	end
	local music = piece("EventMusic", CFrame.new(0, 1, 0), Vector3.one * 0.15, palette[1])
	music.Transparency = 1
	music:SetAttribute("CelebrationKind", kind)
	music:AddTag("SamaraCelebrationMusic")
	model.Parent = parent
	return model
end
return table.freeze(Art)
