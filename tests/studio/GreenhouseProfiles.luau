--!strict
-- In local Edit or a throwaway Play server, pass the GardenDetails authoring module.
return function(city: Instance, details: any): any
	assert(game:GetService("RunService"):IsStudio(), "Local Studio only")
	local plots = (city:FindFirstChild("EnvironmentFixes") :: Instance):FindFirstChild(
		"Дачное хозяйство"
	) :: Instance
	local original, untouched = {}, {}
	for _, plot in plots:GetChildren() do
		for _, item in plot:GetChildren() do
			if
				plot:GetAttribute("GardenDetail") == "Парник"
				and item:IsA("MeshPart")
				and item.MeshId == "rbxassetid://74350576252157"
			then
				local half = item.CFrame.RightVector * item.Size.X / 2
				table.insert(
					original,
					{ part = item, plot = plot, a = item.Position - half, b = item.Position + half }
				)
			else
				table.insert(untouched, { item, plot })
			end
		end
	end
	assert(#original == 52, "Run this before the four authored greenhouse frames are migrated")
	local result = details.upgradeFrameProfiles(city)
	local repeated = details.upgradeFrameProfiles(city)
	assert(
		result.replaced == #original and repeated.replaced == 0,
		"Repeated installation changed the frames"
	)
	local archive = (
			game:GetService("ServerStorage"):FindFirstChild("_archive") :: Instance
		):FindFirstChild(result.archive) :: Instance
	local maximum, used = 0, {}
	for _, row in original do
		local old = row.part
		local closest, errorSize: number = nil, math.huge
		for _, new in row.plot:GetChildren() do
			if
				new:IsA("Part")
				and new.Shape == Enum.PartType.Cylinder
				and new.Name == old.Name
				and not used[new]
			then
				local half = new.CFrame.RightVector * new.Size.X / 2
				local difference = math.max(
					(new.Position - half - row.a).Magnitude,
					(new.Position + half - row.b).Magnitude,
					(new.Size - old.Size).Magnitude
				)
				if difference < errorSize then
					closest, errorSize = new, difference
				end
			end
		end
		assert(
			closest and errorSize <= 0.0005,
			"The new cylinder no longer meets the old endpoints"
		)
		local skin = old:FindFirstChildOfClass("SurfaceAppearance")
		assert(
			skin and skin.Color == Color3.new(1, 1, 1) and old.Color:ToHex() == "a3a2a5",
			"The reference pipe tint changed"
		)
		assert(
			closest.Color:ToHex() == "7b9c8c"
				and closest.Material == old.Material
				and closest.CastShadow == old.CastShadow,
			"Albedo or finish changed"
		)
		assert(
			closest.CanQuery == old.CanQuery
				and closest.CanTouch == old.CanTouch
				and closest.CanCollide == old.CanCollide,
			"Interaction changed"
		)
		assert(old:IsDescendantOf(archive), "The complete old pipe was not archived")
		used[closest] = true
		maximum = math.max(maximum, errorSize)
	end
	for _, row in untouched do
		assert(row[1].Parent == row[2], "A neighbouring garden detail changed")
	end
	return {
		matched = #original,
		unchanged = #untouched,
		maxEndpointOrWidthError = maximum,
		archived = result.archive,
	}
end
