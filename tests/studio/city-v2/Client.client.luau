--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
if not RunService:IsStudio() or game.GameId ~= 0 then
	return
end
local player = Players.LocalPlayer
local config = require(ReplicatedStorage:WaitForChild("CityV2Config"))
local pg = player:WaitForChild("PlayerGui") :: PlayerGui
require(script.vehicle.VehicleController).start()
require(script.vehicle.MopedPose).start()
require(script.vehicle.CarPose).start()
local E = require(script.ui.Elements)
local Theme = require(script.ui.Theme)
local Modal = require(script.ui.Modal)
local Button = require(script.ui.Button)
local remote = ReplicatedStorage:WaitForChild("CityV2PrototypeDev") :: RemoteEvent
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "CityV2PrototypeControls", false, 80
gui.Parent = pg
local instructions = E.label(
	gui,
	(
		if config.sceneName == "CityV2Roads"
			then "Город V2 · дороги"
			else "Прототип A0 × S1"
	)
		.. " · F — сесть · WASD — ехать · E — выйти · F8 — свежий профиль",
	24,
	20,
	1000,
	36,
	18,
	Theme.Colors.Ink
)
instructions.Visible = false -- status belongs to the F8 developer dialog
local overlay: Frame? = nil
local function close()
	if overlay then
		overlay:Destroy()
		overlay = nil
	end
	pg:SetAttribute("HUDOverlay", false)
end
UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed or input.KeyCode ~= Enum.KeyCode.F8 then
		return
	end
	if overlay then
		close()
		return
	end
	pg:SetAttribute("HUDOverlay", true)
	instructions.Visible = false
	local panel, backdrop =
		Modal.create(gui, Vector2.new(660, 206 + math.ceil(#config.fixtures / 3) * 64), close)
	overlay = backdrop
	E.label(
		panel,
		"Свежий профиль прототипа",
		24,
		24,
		470,
		36,
		26,
		Theme.Colors.Ink,
		Theme.Fonts.Strong
	)
	E.label(
		panel,
		"Выбери транспорт для заезда. Временный профиль будет сброшен.\nНастоящий профиль TEST здесь не используется.",
		24,
		78,
		610,
		80,
		18
	)
	for index, item in config.fixtures do
		Button.create(
			panel,
			item.name,
			UDim2.fromOffset(24 + ((index - 1) % 3) * 212, 182 + math.floor((index - 1) / 3) * 64),
			UDim2.fromOffset(196, 52),
			function()
				remote:FireServer(HttpService:GenerateGUID(false), item.id)
				close()
			end
		)
	end
end)
remote.OnClientEvent:Connect(function(ok: boolean, message: string)
	instructions.Text = if ok
		then "Свежий профиль готов · F — сесть · WASD — ехать · E — выйти"
		else message
	instructions.Visible = not ok
	if not ok then
		task.delay(5, function()
			instructions.Visible = false
		end)
	end
end)
