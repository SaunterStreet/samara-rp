--!strict
-- Creates unparented room models. No test player, lighting or part is added to Workspace.
return function(presentation: any?): any
	local world = presentation or require(game.ServerScriptService.Server.game.HouseholdWorld)
	local contents = require(game.ServerScriptService.Server.game.HouseholdRules).Contents
	local cases = 0
	for kind, definition in contents do
		for turn = 0, 3 do
			local room =
				{ model = Instance.new("Model"), base = CFrame.new(1270, -250, 879), items = {} }
			world.drawItem(room, { Id = 1, Kind = kind, X = -1, Z = 3, R = turn }, turn == 0)
			local item = room.items[1].model
			local cf, size = item:GetBoundingBox()
			local w = if turn % 2 == 0 then definition.W else definition.D
			local d = if turn % 2 == 0 then definition.D else definition.W
			local centre = room.base * Vector3.new((-1 + w / 2) * 2, 0, (3 + d / 2) * 2)
			assert(
				math.abs(cf.X - centre.X) + size.X / 2 <= w + 0.002
					and math.abs(cf.Z - centre.Z) + size.Z / 2 <= d + 0.002,
				kind .. " exceeds a purchased cell"
			)
			assert(
				not item:FindFirstChildWhichIsA("Light", true) or (kind == "Lamp" and turn == 0),
				"Unlit furniture emitted a light"
			)
			room.model:Destroy()
			cases += 1
		end
	end
	return cases
end
