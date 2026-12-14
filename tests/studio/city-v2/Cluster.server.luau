--!strict
-- Full Stage G systems in an unpublished, MemoryAdapter-only review build.
local Run = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Server = script.Parent.Server
if not Run:IsStudio() or game.GameId ~= 0 or not require(Server.game.DevAccess).allowed(nil) then
	return
end
while not workspace:GetAttribute("CityV2TerrainRestored") do
	task.wait()
end
local Bindings = require(Server.world.CityV2Bindings)
Bindings.prepareManual()
local registry = require(RS.Shared.world.CityRegistry).active()
assert(registry, "Missing Stage G registry")
local city = Bindings.bind(registry)
workspace:SetAttribute("CityV2ClusterPreview", true)
require(Server.vehicle.VehicleService).start()
local stopNPC = require(script.Parent.ClusterPedestrians).start(registry, city.model)
require(Server.game.GameService).start(city, require(Server.data.MemoryAdapter).new())
game:BindToClose(stopNPC)
workspace:SetAttribute("VisualsReady", true)
