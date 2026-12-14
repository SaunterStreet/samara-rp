--!strict
-- Run the returned function in Edit after syncing Server/Shared. No previous place content is moved.
return function()
	assert(not game:GetService("RunService"):IsRunning(), "Use Edit")
	local city = workspace:FindFirstChild("City")
	assert(city, "Missing City")
	local world = require(game.ServerScriptService.Server.world.RetailWorld)
	local area = city:FindFirstChild("Historic") or city
	local pos = Vector3.new(432.81232, 100, -313.8272)
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Include
	q.FilterDescendantsInstances = { workspace.Terrain }
	local ground = workspace:Raycast(pos, Vector3.new(0, -220, 0), q)
	assert(ground, "Missing soil")
	local facing = Vector3.new(0.11982, 0, 0.9928)
	local groundPos = ground.Position
	local model = world.boutique(area, CFrame.lookAt(groundPos, groundPos - facing))
	if not model:FindFirstChild("Footway") then
		-- Finish each strip at the existing curved pavement edge. Its upper end meets the pavement.
		local folder = Instance.new("Folder")
		folder.Name = "Footway"
		local roads = RaycastParams.new()
		roads.FilterDescendantsInstances = { city:FindFirstChild("Roads") }
		roads.FilterType = Enum.RaycastFilterType.Include
		local cf = model:GetPivot()
		for i = 0, 7 do
			local x = -3.16 + i * 0.62
			local start = cf:PointToWorldSpace(Vector3.new(x, 0.44, 11))
			local ending: Vector3? = nil
			for n = 12, 46, 0.1 do
				local at = cf:PointToWorldSpace(Vector3.new(x, 10, n))
				local r = workspace:Raycast(at, -Vector3.yAxis * 16, roads)
				if r and r.Instance.Name == "Sidewalk" then
					ending = r.Position
					break
				end
			end
			assert(ending, "Atelier walkway requires its street pavement")
			local delta = ending - start
			local up = delta.Unit:Cross(cf.RightVector).Unit
			local p = Instance.new("Part")
			p.Name = "Paver"
			p.Anchored, p.Size, p.Material, p.Color =
				true,
				Vector3.new(0.62, 0.34, delta.Magnitude),
				Enum.Material.Concrete,
				Color3.fromRGB(184, 170, 151)
			p.CFrame =
				CFrame.fromMatrix((start + ending) / 2 - up * 0.17, cf.RightVector, up, delta.Unit)
			p.Parent = folder
		end
		folder.Parent = model
	end
	local markers = city:FindFirstChild("Markers")
	local labels = markers and markers:FindFirstChild("MapLabel")
	if labels and not labels:FindFirstChild("MapLabel_Clothing") then
		local point = Instance.new("Part")
		point.Name, point.Anchored, point.Transparency = "MapLabel_Clothing", true, 1
		point.Size = Vector3.one
		point.CanCollide, point.CanQuery, point.CanTouch = false, false, false
		point.CFrame = model:GetPivot() * CFrame.new(-1, 3, 12.2)
		point:SetAttribute("Id", "Clothing")
		point:SetAttribute(
			"Label",
			require(game.ReplicatedStorage.Shared.localization.Text).source("PX.Store.Clothes")
		)
		point.Parent = labels
	end
	world.kiosks(city)
	local rooms = game.ServerStorage:WaitForChild("Interiors")
	for _, room in rooms:GetChildren() do
		if room:IsA("Model") then
			world.room(room)
		end
	end
	return model:GetFullName()
end
