--!strict
-- Authored showroom parcel; bounded free test circuit and nearest fuel bay.
local registry = require(game:GetService("ReplicatedStorage").Shared.world.CityRegistry).active()
if registry then
	local config = table.clone(registry.Dealer)
	config.TestSeconds = 120
	return table.freeze(config)
end
return table.freeze({
	Return = CFrame.new(195, 4, 104),
	ShowroomMin = Vector2.new(150, 112),
	ShowroomMax = Vector2.new(240, 190),
	TestMin = Vector2.new(64, 98),
	TestMax = Vector2.new(144, 194),
	TestSpawn = CFrame.new(74, 3.3, 113) * CFrame.Angles(0, math.pi, 0),
	TestSeconds = 120,
	Circuit = {
		Vector3.new(85, 3.3, 176),
		Vector3.new(124, 3.3, 176),
		Vector3.new(124, 3.3, 120),
		Vector3.new(85, 3.3, 120),
	},
	FuelPump = Vector3.new(270, 1, 111),
	FuelBay = CFrame.new(258, 3.3, 110),
	FuelApproach = { Vector3.new(256.5, 3.3, 75), Vector3.new(258, 3.3, 110) },
})
