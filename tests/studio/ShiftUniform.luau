--!strict
-- Clone an R15 model so fitting the work clothing never changes the connected player.
return function(appearance: any, art: any, avatar: Model): number
	local saved = avatar.Archivable
	avatar.Archivable = true
	local copy = avatar:Clone()
	avatar.Archivable = saved
	local dummy = { Character = copy, SetAttribute = function() end }
	local look = {
		Top = "Sweater",
		Bottom = "Joggers",
		Shoes = "Original",
		Head = "Original",
		Accessory = "Original",
	}
	art.dress(copy, look, true)
	local outfit = assert(copy:FindFirstChild("CityOutfit"), "Personal clothing missing")
	appearance.update(dummy, { taxiShift = true }, nil)
	local uniform = assert(copy:FindFirstChild("ShiftUniform"), "Taxi uniform missing")
	assert(uniform:GetAttribute("ShiftKind") == "Taxi", "Wrong uniform")
	assert(
		uniform:IsA("Model") and uniform.ModelStreamingMode == Enum.ModelStreamingMode.Atomic,
		"Partial uniforms can stream separately"
	)
	assert(uniform:FindFirstChild("Handle") ~= nil, "Work cap missing")
	for _, name in { "VestLeft", "VestRight", "VestBack" } do
		local panel = uniform:FindFirstChild(name)
		assert(
			panel
				and panel:IsA("BasePart")
				and panel.Massless
				and not panel.CanCollide
				and not panel.CanTouch
				and not panel.CanQuery,
			"Unsafe uniform panel"
		)
		local weld = panel:FindFirstChildOfClass("WeldConstraint")
		assert(
			weld and weld.Part0 == copy:FindFirstChild("UpperTorso") and weld.Part1 == panel,
			"Detached vest"
		)
	end
	appearance.update(dummy, {}, nil)
	assert(
		not copy:FindFirstChild("ShiftUniform") and copy:FindFirstChild("CityOutfit") == outfit,
		"Ending work must remove only the work clothes"
	)
	local torso = assert(copy:FindFirstChild("UpperTorso"), "R15 torso missing from fixture")
	torso.Parent = nil
	appearance.update(dummy, { taxiShift = true }, nil)
	local delayed =
		assert(copy:FindFirstChild("ShiftUniform"), "Early head must receive the work cap")
	assert(
		delayed:FindFirstChild("Handle") and not delayed:FindFirstChild("VestBack"),
		"Vest appeared before the torso"
	)
	torso.Parent = copy
	task.wait()
	assert(delayed:FindFirstChild("VestBack"), "Late torso missed its work uniform")
	appearance.update(dummy, {}, nil)
	assert(
		not copy:FindFirstChild("ShiftUniform") and copy:FindFirstChild("CityOutfit") == outfit,
		"Late appearance corrupted personal clothing"
	)
	copy:Destroy()
	return 3
end
