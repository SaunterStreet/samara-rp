--!strict
-- Existing gameplay screens and input rules; only the stand's arrival card is local.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
if not Run:IsStudio() or game.GameId ~= 0 then
	return
end
while workspace:GetAttribute("CityV2ClusterPreview") ~= true do
	task.wait()
end
local client = script.Parent:WaitForChild("Client")
require(client.world.VisualQuality).start()
require(script.Parent:WaitForChild("ClusterLighting")).start()
require(client.world.ResidentNames).start()
require(client.vehicle.VehicleController).start()
require(client.vehicle.MopedPose).start()
require(client.vehicle.CarPose).start()
require(client.world.InteriorTransition).start()
require(client.world.InteractionPrompt).start()
task.spawn(function()
	require(client.game.DevPanel).start()
end)
require(client.game.GameController).start()
local pg = Players.LocalPlayer:WaitForChild("PlayerGui")
local gui = Instance.new("ScreenGui")
gui.Name, gui.DisplayOrder, gui.ResetOnSpawn, gui.Parent = "ClusterArrival", 100, false, pg
local Modal = require(client.ui.Modal)
local Button = require(client.ui.Button)
local E = require(client.ui.Elements)
local overlay: Frame? = nil
local function close()
	if overlay then
		overlay:Destroy()
		overlay = nil
	end
	pg:SetAttribute("ArrivalActive", false)
end
local events = RS:WaitForChild("GameState") :: RemoteEvent
local actions = RS:WaitForChild("GameAction") :: RemoteEvent
events.OnClientEvent:Connect(function(snapshot: any)
	local active = snapshot.CivicFlow and snapshot.CivicFlow.ArrivalActive
	if not active then
		close()
		return
	end
	if overlay then
		return
	end
	pg:SetAttribute("ArrivalActive", true)
	local function begin()
		actions:FireServer("CivicFinishArrival")
		close()
	end
	local panel, backdrop = Modal.create(gui, Vector2.new(500, 260), begin)
	overlay = backdrop
	E.label(panel, "Самара RP", 28, 26, 440, 46, 32, nil, nil)
	E.label(
		panel,
		"Вокзал, паспорт и первые дела\nДобро пожаловать в Самару!",
		28,
		86,
		440,
		76,
		22
	)
	Button.create(
		panel,
		"Начать прогулку",
		UDim2.fromOffset(28, 184),
		UDim2.fromOffset(444, 52),
		begin
	)
end)
actions:FireServer("Ready")
