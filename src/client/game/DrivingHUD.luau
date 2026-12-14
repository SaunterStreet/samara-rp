--!strict
local L10n = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local UI = script.Parent.Parent.ui
local E, Theme, Layout, Modal =
	require(UI.Elements), require(UI.Theme), require(UI.HUDLayout), require(UI.ModalState)
local Road = require(script.Parent.RoadInstruments)
local Zone = require(game:GetService("ReplicatedStorage").Shared.vehicle.SurfaceZone)
local HUD = {}
function HUD.create(parent: ScreenGui, player: Player): Frame
	local card =
		E.frame(parent, "Speedometer", UDim2.new(), UDim2.fromOffset(148, 46), Theme.Colors.HUD)
	card.BackgroundTransparency, card.Visible = Theme.Glass.HUD, false
	E.corner(card, 12)
	local rim = E.stroke(card, Color3.new(1, 1, 1), 1)
	rim.Transparency = 0.88
	local speed = E.label(card, "0", 4, -1, 58, 44, 30, Theme.Colors.HUDText, Theme.Fonts.Numbers)
	speed.Name, speed.TextXAlignment = "Speed", Enum.TextXAlignment.Right
	local units = E.label(card, "", 65, 0, 44, 39, 14, Theme.Colors.HUDMuted, Theme.Fonts.Strong)
	local sign = E.frame(
		card,
		"PostedLimit",
		UDim2.fromOffset(112, 8),
		UDim2.fromOffset(29, 29),
		Color3.new(1, 1, 1)
	)
	E.corner(sign, 15)
	E.stroke(sign, Color3.fromHex("D93A3A"), 3)
	local limitText =
		E.label(sign, "", 0, 0, 29, 29, 14, Color3.fromHex("111111"), Theme.Fonts.Numbers)
	limitText.TextXAlignment = Enum.TextXAlignment.Center
	local notice = E.label(card, "", 0, 0, 148, 23, 14, Theme.Colors.HUDText, Theme.Fonts.Strong)
	notice.Name, notice.Position, notice.BackgroundColor3, notice.BackgroundTransparency, notice.TextXAlignment =
		"RoadWarning",
		UDim2.fromOffset(0, -27),
		Color3.fromHex("5A1E24"),
		0.08,
		Enum.TextXAlignment.Center
	E.corner(notice, 8)
	local fuel = E.frame(
		card,
		"FuelTrack",
		UDim2.fromOffset(10, 40),
		UDim2.fromOffset(128, 3),
		Theme.Colors.Border
	)
	E.corner(fuel, 2)
	local fill =
		E.frame(fuel, "FuelFill", UDim2.new(), UDim2.fromScale(1, 1), Theme.Colors.HUDAccessory)
	local shown, elapsed = 0, 1
	local last: Model? = nil
	local connection = Run.RenderStepped:Connect(function(dt)
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local seat = h and h.SeatPart
		local car = seat and seat:FindFirstAncestorOfClass("Model")
		local panel = parent:FindFirstChild("Panel")
		card.Visible = seat ~= nil
			and seat.Name == "DriverSeat"
			and car ~= nil
			and car:GetAttribute("OwnerUserId") == player.UserId
			and not Modal.blocked(player.PlayerGui)
			and not player.PlayerGui:GetAttribute("VehicleMenuOpen")
			and not player.PlayerGui:GetAttribute("HudMenuOpen")
			and not (panel and panel:IsA("GuiObject") and panel.Visible)
		if not card.Visible or not car then
			shown, elapsed, last = 0, 1, nil
			return
		end
		local root = car:FindFirstChild("Chassis")
		if not root or not root:IsA("BasePart") then
			card.Visible = false
			return
		end
		shown += ((root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude * 1.008 - shown) * (1 - math.exp(
			-dt / 0.09
		))
		speed.Text = tostring(math.round(shown))
		elapsed += dt
		if elapsed < 0.22 and last == car then
			return
		end
		elapsed, last = 0, car
		local l = Layout.measure(parent.AbsoluteSize.X, parent.AbsoluteSize.Y, Input.TouchEnabled)
		card.Position = UDim2.fromOffset(l.speedX, l.speedY)
		units.Text = L10n.text("Text.a185f97c9aef")
		local maximum, warning = Road.read(root, car.Name:match("^Tram") ~= nil)
		-- Courtyards are residential zones; lawns and sidewalks are not for driving.
		local zone = car:GetAttribute("SurfaceZone")
		if zone == "Yard" then
			maximum, warning = Zone.YardKmh, warning or "PX.YardZone"
		elseif zone == "OffRoad" then
			maximum, warning = Zone.OffRoadKmh, "PX.OffRoad"
		end
		sign.Visible = maximum ~= nil
		limitText.Text = if maximum then tostring(maximum) else ""
		speed.TextColor3 = if maximum and shown > maximum + 1
			then Theme.Colors.Danger
			else Theme.Colors.HUDText
		local amount, tank = car:GetAttribute("FuelMilli"), car:GetAttribute("TankLitres")
		fuel.Visible = type(amount) == "number" and type(tank) == "number" and tank > 0
		local low = false
		if fuel.Visible then
			local ratio = math.clamp(amount / (1000 * tank), 0, 1)
			fill.Size = UDim2.fromScale(ratio, 1)
			fill.BackgroundColor3 = if ratio < 0.15
				then Theme.Colors.Danger
				else Theme.Colors.HUDAccessory
			low = ratio < 0.05
		end
		notice.Visible = warning ~= nil or low
		notice.Text = if warning
			then L10n.text(warning)
			elseif low then string.format(
				L10n.text("Text.970d2c7a8a39"),
				math.round(amount / 1000),
				tank
			)
			else ""
	end)
	card.Destroying:Once(function()
		connection:Disconnect()
	end)
	return card
end
return HUD
