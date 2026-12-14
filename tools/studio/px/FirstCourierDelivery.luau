--!strict
-- Run the returned function once in Edit. Re-running updates this marker in place.
return function()
	assert(not game:GetService("RunService"):IsRunning(), "Run in Edit")
	local city = workspace.City
	local door = city.Doors:FindFirstChild("TODO_Workshop_Entrance")
	assert(door and door:IsA("BasePart"), "Missing authored workshop doorway")
	local addresses = city.Markers.Address
	local function floorAt(distance: number): RaycastResult
		local center = door.Position + door.CFrame.LookVector * distance
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { city.Roads }
		params.RespectCanCollide = true
		local hit = workspace:Raycast(center + Vector3.yAxis * 12, -Vector3.yAxis * 24, params)
		assert(hit, "Expected pavement in front of the workshop")
		return hit
	end
	local walk, road = floorAt(2.6), floorAt(10)
	assert(
		walk.Instance.Name == "Sidewalk" and road.Instance.Name == "Asphalt",
		"Check workshop access"
	)
	local name = "Delivery_IntroWorkshop"
	local old = addresses:FindFirstChild(name)
	assert(
		not old or (old:IsA("Part") and old:GetAttribute("Id") == "IntroWorkshop"),
		"Marker name in use"
	)
	local marker: Part = if old then old :: Part else Instance.new("Part")
	marker.Name, marker.Size = name, Vector3.new(1, 1, 1)
	marker.Anchored, marker.CanCollide, marker.CanQuery, marker.CanTouch = true, false, false, false
	marker.Transparency = 1
	marker.CFrame = CFrame.new(walk.Position + Vector3.yAxis * 1.05) * door.CFrame.Rotation
	marker:SetAttribute("Job", "DepotIntro")
	marker:SetAttribute("Id", "IntroWorkshop")
	marker:SetAttribute("Label", door:GetAttribute("Label"))
	marker:SetAttribute("ParkingPosition", road.Position)
	marker.Parent = addresses
	return marker:GetFullName()
end
