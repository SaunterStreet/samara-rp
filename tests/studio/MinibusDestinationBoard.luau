--!strict
-- Run with the current factory in a Studio server. Only the private WorldModel
-- participates in these geometry queries, and its clone never enters Workspace.
return function(factory: any, inspectLabels: (Model) -> any)
	local private = Instance.new("ViewportFrame")
	private.Name, private.Parent = "PrivateDestinationBoardTest", game:GetService("ServerStorage")
	local world = Instance.new("WorldModel")
	world.Parent = private
	local fleet: any
	local ok, result = xpcall(function()
		local reason
		fleet, reason =
			factory.create(world, CFrame.new(0, 4, 0), "Minibus", { TransitLineId = "Minibus2" })
		assert(fleet, reason)
		local car = fleet.car
		local model = car.model
		model:SetAttribute("TransitLineId", "Minibus2")
		local labels = inspectLabels(model)
		local shell, board = model.KurganVanBody, model.DestinationBoard
		local params = RaycastParams.new()
		params.FilterType, params.FilterDescendantsInstances =
			Enum.RaycastFilterType.Include, { shell }
		for _, part in shell:GetChildren() do
			if part:IsA("BasePart") then
				part.CanQuery = true
			end
		end
		game:GetService("RunService").Heartbeat:Wait()
		game:GetService("RunService").Heartbeat:Wait()
		local center = car.chassis.CFrame:PointToObjectSpace(board.Position)
		local bottom = center.Y - board.Size.Y / 2
		local roof = world:Raycast(board.Position + 5 * Vector3.yAxis, -14 * Vector3.yAxis, params)
		assert(roof, "Private WorldModel has no visible roof")
		local contact = car.chassis.CFrame:PointToObjectSpace(roof.Position).Y
		assert(
			math.abs(bottom - contact) < 0.12,
			"The sign is suspended above or buried in the roof"
		)
		local sightlines = 0
		for _, approach in { { 0, 10 }, { -4, 10 }, { 4, 10 }, { -4, 20 }, { 4, 20 }, { 0, 35 } } do
			local eye = car.chassis.CFrame:PointToWorldSpace(
				Vector3.new(approach[1], 2.45, center.Z - approach[2])
			)
			for _, uv in { { 0.38, 0 }, { -0.13, 0.25 }, { -0.13, -0.25 } } do
				local target = board.CFrame:PointToWorldSpace(
					Vector3.new(board.Size.X * uv[1], board.Size.Y * uv[2], -0.09)
				)
				assert(
					not world:Raycast(eye, target - eye, params),
					"The van obscures its route number or terminus"
				)
				sightlines += 1
			end
		end
		return { roof = contact, signBottom = bottom, sightlines = sightlines, labels = labels }
	end, debug.traceback)
	if fleet then
		fleet.destroy(true)
	end
	private:Destroy()
	assert(ok, tostring(result))
	return result
end
