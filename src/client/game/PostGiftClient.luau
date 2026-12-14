--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Tags = game:GetService("CollectionService")
local Tween = game:GetService("TweenService")
local Text = require(Replicated.Shared.localization.Text)
local Catalog = require(Replicated.Shared.civic.PostGiftCatalog)
local UI = script.Parent.Parent.ui
local E, Theme, Button, Card, Sound =
	require(UI.Elements),
	require(UI.Theme),
	require(UI.Button),
	require(UI.Card),
	require(UI.SoundFeedback)
local Client = {}
function Client.start()
	local p = Players.LocalPlayer
	local pg = p:WaitForChild("PlayerGui") :: PlayerGui
	local event = Replicated:WaitForChild("PostGiftEvent") :: RemoteEvent
	local connections = {}
	local active: ScreenGui? = nil
	local function close()
		if active then
			active:Destroy()
			active = nil
		end
		pg:SetAttribute("PostGiftOverlay", false)
	end
	local function enable(prompt: Instance)
		if prompt:IsA("ProximityPrompt") and prompt.Name == "CollectDailyParcel" then
			prompt.Enabled = p:GetAttribute("PostGiftReady") == true
			prompt.ActionText = Text.text("PostGift.Open")
			prompt.ObjectText = Text.text("PostGift.Window")
		end
	end
	local function refresh()
		for _, item in Tags:GetTagged("DailyPostCounter") do
			enable(item)
		end
	end
	local off = Text.changed(refresh)
	table.insert(connections, Tags:GetInstanceAddedSignal("DailyPostCounter"):Connect(enable))
	table.insert(connections, p:GetAttributeChangedSignal("PostGiftReady"):Connect(refresh))
	refresh()
	table.insert(
		connections,
		event.OnClientEvent:Connect(function(mode, id)
			if mode ~= "Received" then
				return
			end
			local reward = nil
			for _, item in Catalog do
				if item.Id == id then
					reward = item
					break
				end
			end
			if not reward then
				return
			end
			close()
			local gui = Instance.new("ScreenGui")
			gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.ScreenInsets =
				"PostOfficeGift", false, 2110, Enum.ScreenInsets.CoreUISafeInsets
			gui.Parent = pg
			active = gui
			pg:SetAttribute("PostGiftOverlay", true)
			local shade =
				E.frame(gui, "Backdrop", UDim2.new(), UDim2.fromScale(1, 1), Theme.Colors.Scrim)
			shade.Active, shade.BackgroundTransparency = true, 0.58
			local w, h =
				math.min(480, gui.AbsoluteSize.X - 14), math.min(275, gui.AbsoluteSize.Y - 8)
			local card =
				Card.create(shade, UDim2.new(0.5, -w / 2, 0.5, -h / 2), UDim2.fromOffset(w, h))
			local function label(key, x, y, width, height, size, font)
				local line =
					E.label(card, Text.text(key), x, y, width, height, size, Theme.Colors.Ink, font)
				line.TextXAlignment = Enum.TextXAlignment.Center
				return line
			end
			label("PostGift.Received", 5, 3, w - 10, 34, 21, Theme.Fonts.Heading)
			local pic =
				E.frame(card, "PostalBox", UDim2.new(0.5, -44, 0, 40), UDim2.fromOffset(88, 63))
			local body = E.frame(
				pic,
				"Carton",
				UDim2.fromOffset(6, 26),
				UDim2.fromOffset(76, 36),
				Color3.fromHex("B68D63")
			)
			E.corner(body, 4)
			E.frame(
				body,
				"Band",
				UDim2.fromOffset(32, 0),
				UDim2.fromOffset(13, 36),
				Color3.fromHex("E7D1A2")
			)
			local lid = E.frame(
				pic,
				"Lid",
				UDim2.fromOffset(2, 17),
				UDim2.fromOffset(84, 14),
				Color3.fromHex("CAAA76")
			)
			E.corner(lid, 3)
			E.frame(
				lid,
				"Seal",
				UDim2.fromOffset(36, 0),
				UDim2.fromOffset(13, 14),
				Color3.fromHex("EFE0B4")
			)
			local name = label(reward.Key, 10, 101, w - 20, 31, 20, Theme.Fonts.Strong)
			local help = label(
				"PostGift." .. reward.Kind,
				12,
				133,
				w - 24,
				math.max(28, h - 188),
				15,
				Theme.Fonts.Body
			)
			name.Visible, help.Visible = false, false
			local okay = Button.create(
				card,
				Text.text("PostGift.Thanks"),
				UDim2.new(0.5, -78, 1, -52),
				UDim2.fromOffset(156, 48),
				close
			)
			okay.Name = "ClosePostGift"
			local function reveal()
				if active ~= gui then
					return
				end
				name.Visible, help.Visible = true, true
				Sound.play("Success")
			end
			local anim = Tween:Create(
				lid,
				TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Position = UDim2.fromOffset(-2, -3), Rotation = -15 }
			)
			anim.Completed:Once(reveal)
			anim:Play()
		end)
	)
	return function()
		for _, conn in connections do
			conn:Disconnect()
		end
		off()
		close()
	end
end
return Client
