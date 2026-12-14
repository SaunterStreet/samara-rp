--!strict
-- Authored off-street bays only; a summon never accepts client coordinates.
local registry = require(script.Parent.CityRegistry).active()
if registry then
	return registry.PersonalParking
end
local Parking = {
	Impound = Vector3.new(-500, 1, 450),
	ImpoundSlots = {
		CFrame.new(-515, 3.3, 450),
		CFrame.new(-500, 3.3, 450),
		CFrame.new(-485, 3.3, 450),
	},
	Bays = {
		CFrame.new(145, 3.3, 75) * CFrame.Angles(0, -math.pi / 2, 0),
		CFrame.new(175, 3.3, 75) * CFrame.Angles(0, -math.pi / 2, 0),
		CFrame.new(-180, 3.3, 296),
		CFrame.new(-165, 3.3, 296),
		CFrame.new(380, 3.3, 320),
		CFrame.new(395, 3.3, 320),

		CFrame.new(-110, 3.3, 310),
	},
}
return table.freeze(Parking)
