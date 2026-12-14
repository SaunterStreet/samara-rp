--!strict

local authored = workspace:FindFirstChild("City")
game:GetService("ReplicatedStorage"):SetAttribute("HandBuiltMode", authored ~= nil)
require(script.localization.Bootstrap).start()

print("[RussianRoleplay] Server bootstrap ready")

local city
if authored then
	city = require(script.world.HandBuiltCity).create(authored)
	require(script.world.TrafficLightService).start(authored)
	local palette = workspace:FindFirstChild("Palette")
	if palette and authored:GetAttribute("CityBuildV3") == true then
		-- Keep the owner's Edit palette available to server-side furniture and
		-- vehicle assembly without streaming a second skyline across the Volga.
		local library = Instance.new("Folder")
		library.Name = "CityAuthoringLibrary"
		library.Parent = game:GetService("ServerStorage")
		palette.Parent = library
		city.palette = palette
	end
	require(script.vehicle.VehicleService).start()
	if require(script.world.CityActivityConfig).BackgroundPedestrians then
		city.startPedestrians()
	end
else
	require(script.vehicle.VehicleService).start()
	city = require(script.world.CityFactory).create(workspace)
end
local gameService = require(script.game.GameService)
gameService.start(city)
require(script.game.WeeklyRanksEndpoint).start(gameService.weeklyView)
if authored then
	require(script.world.WeeklyDepotBoard).place(authored)
end

require(script.world.InteractionCopy).start()
