--!strict
local UI = script.Parent.Parent.ui
local Button = require(UI.Button)
local PromptLayout = require(UI.PromptLayout)
local L = require(game.ReplicatedStorage.Shared.localization.Text)
local Welcome = {}
function Welcome.start(event: RemoteEvent, pg: PlayerGui)
	local player = game.Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Parent = "WelcomeRide", false, 7, pg
	require(script.Parent.WelcomeShuttleView).start(event, gui, player)
	local button = Button.create(
		gui,
		"",
		UDim2.new(1, -12, 1, -64),
		UDim2.fromOffset(184, 48),
		function()
			event:FireServer("WelcomeRide")
		end
	)
	button.AnchorPoint = Vector2.one
	button.Name, button.Visible, button.TextSize = "FreeCityRide", false, 15
	local waiting = false
	local connection = event.OnClientEvent:Connect(function(stage)
		if stage == "Waiting" or stage == "TourBoarding" or stage == "Tour" then
			waiting = true
		elseif
			stage == "Arrived"
			or stage == "TourArrived"
			or stage == "Cancelled"
			or stage == "Unavailable"
		then
			waiting = false
		end
	end)
	local function refresh()
		local stage = player:GetAttribute("WelcomeRideStage")
		local target = event:GetAttribute(if stage == 1 then "WelcomeQuay" else "WelcomeOrigin")
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		button.Visible = (stage == 0 or stage == 1)
			and not waiting
			and not pg:GetAttribute("HudMenuOpen")
			and not require(UI.ModalState).blocked(pg)
			and not pg:GetAttribute("ArrivalActive")
			and root ~= nil
			and root:IsA("BasePart")
			and typeof(target) == "Vector3"
			and (root.Position - target).Magnitude <= 14
		if button.Visible then
			PromptLayout.transit(button, gui, pg, true)
			button.Text = L.text(if stage == 1 then "PX.ReturnTour" else "PX.FreeTour")
		end
	end
	local elapsed = 0
	local heartbeat = game:GetService("RunService").Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= 0.22 then
			elapsed = 0
			refresh()
		end
	end)
	gui.Destroying:Once(function()
		connection:Disconnect()
		heartbeat:Disconnect()
	end)
end
return Welcome
