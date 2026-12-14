--!strict
-- Independent Studio gallery: city scenery, no GameService/ProfileStore/remotes.
if not game:GetService("RunService"):IsStudio() then
	return
end
local server = game.ServerScriptService:WaitForChild("Server")
local physics = game:GetService("PhysicsService")
for _, name in { "RPVehicle", "RPCharacter" } do
	if not physics:IsCollisionGroupRegistered(name) then
		physics:RegisterCollisionGroup(name)
	end
end
require(server.world.CityFactory).create(workspace)
local catalog = require(server.game.VehicleCatalog)
local definition = catalog.get("volna")
if definition then
	local car = require(server.vehicle.VehicleFactory).create(
		workspace,
		CFrame.new(175, 2.7, 75) * CFrame.Angles(0, math.rad(-90), 0),
		nil,
		definition
	)
	car.model.Name = "UIV2ParkedPreviewCar"
	for _, object in car.model:GetDescendants() do
		if object:IsA("BasePart") then
			object.Anchored = true
		end
	end
end
workspace:SetAttribute("UIV2SceneReady", true)
