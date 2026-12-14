--!strict

script.Destroying:Once(require(script.audio.AudioController).start())
script.Destroying:Once(require(script.localization.Bootstrap).start())

-- Our own item bar replaces the Roblox hotbar (it showed English tool names on top of the HUD).
script.Destroying:Once(require(script.ui.ItemBar).start())

-- The default score list occupies the wallet/menu area and captures its clicks.
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

print("[RussianRoleplay] Client bootstrap ready")

local storage = game:GetService("ReplicatedStorage")
-- Streaming can hide Workspace.City on the first client frame. Wait for the
-- authoritative mode, or for a self-contained older preview bootstrap.
while storage:GetAttribute("HandBuiltMode") == nil and not storage:FindFirstChild("GameState") do
	task.wait()
end
local stopVisualQuality = require(script.world.VisualQuality).start()
script.Destroying:Once(stopVisualQuality)
require(script.world.ArrivalCamera).start()
script.Destroying:Once(require(script.world.ResidentNames).start())
script.Destroying:Once(require(script.game.CommunityController).start())
require(script.vehicle.VehicleController).start()
task.spawn(function()
	script.Destroying:Once(require(script.audio.VehicleAudio).start())
end)
task.spawn(function()
	script.Destroying:Once(require(script.audio.WorkAudio).start())
end)
if storage:GetAttribute("HandBuiltMode") then
	task.spawn(require(script.game.FactionClient).start)
	task.spawn(require(script.game.BusinessClient).start)
	task.spawn(require(script.game.PhotoClient).start)
	task.spawn(require(script.game.FairGames).start)
	task.spawn(require(script.game.RaceClient).start)
	script.Destroying:Once(require(script.audio.CitySoundscape).start())
	task.spawn(function()
		local stop = require(script.world.TrafficSignals).start()
		if stop then
			script.Destroying:Once(stop)
		end
	end)
	task.spawn(function()
		script.Destroying:Once(require(script.world.RoadAudio).start())
	end)
	local stopDetail = require(script.world.StreetPropLOD).start()
	script.Destroying:Once(stopDetail)
	local stopWorkshopOcclusion = require(script.world.WorkshopOcclusion).start()
	script.Destroying:Once(stopWorkshopOcclusion)
	script.Destroying:Once(require(script.world.EventBoards).start())
	script.Destroying:Once(require(script.world.WeeklyDepotBoard).start())
	local stopLights = require(script.world.StreetLights).start()
	script.Destroying:Once(stopLights)
	task.spawn(require(script.vehicle.TramControls).start)
	task.spawn(function()
		script.Destroying:Once(require(script.game.PostGiftClient).start())
	end)
end
task.spawn(require(script.game.HouseholdClient).start)
task.spawn(require(script.game.TimedRidePanel).start)
require(script.game.GameController).start()
task.spawn(function()
	require(script.game.DevPanel).start()
end)
require(script.world.InteriorTransition).start()
script.Destroying:Once(require(script.world.StairwellPlates).start())
script.Destroying:Once(require(script.world.CameraGuard).start())
script.Destroying:Once(require(script.world.QuestBeacon).start())
require(script.world.InteractionPrompt).start()
require(script.vehicle.MopedPose).start()
require(script.vehicle.CarPose).start()
