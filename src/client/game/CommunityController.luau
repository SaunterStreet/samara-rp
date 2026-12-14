--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Chat = game:GetService("TextChatService")
local Input = game:GetService("UserInputService")
local Text = require(Replicated.Shared.localization.Text)
local Calendar = require(Replicated.Shared.world.WeekendCalendar)
local Pages = require(Replicated.Shared.civic.PhoneActions)
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local Modal, Icon = require(UI.Modal), require(UI.IllustratedIcon)
local supported = {
	Friends = true,
	Messages = true,
	Help = true,
	NameSettings = true,
	Emotes = true,
	Events = true,
	Celebrations = true,
}
local Community = {}
function Community.start(): () -> ()
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.ScreenInsets =
		"Community", false, 110, Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = pg
	local current: string? = nil
	local overlay: Frame? = nil
	local chatName: string? = nil
	local chosen: Player? = nil
	local received: { [string]: { string } } = {}
	local refresh: (() -> ())?
	local parties
	local function close()
		gui:SetAttribute("PartyReading", false)
		current, chosen, chatName, refresh = nil, nil, nil, nil
		if overlay then
			overlay:Destroy()
			overlay = nil
		end
		pg:SetAttribute("CommunityOverlay", false)
	end
	local function draw()
		local page = current
		if not page then
			return
		end
		if overlay then
			overlay:Destroy()
		end
		if page == "Emotes" then
			overlay = require(script.Parent.EmoteWheel).render(gui, close)
			pg:SetAttribute("CommunityOverlay", true)
			return
		end
		local size = gui.AbsoluteSize
		local w, h = math.min(530, size.X - 16), math.min(490, size.Y - 16)
		if w < 140 or h < 110 then
			return
		end
		local card, back = Modal.create(gui, Vector2.new(w, h), close)
		overlay = back
		pg:SetAttribute("CommunityOverlay", true)
		E.label(
			card,
			Text.text("PX." .. page),
			16,
			8,
			w - 90,
			50,
			22,
			Theme.Colors.Ink,
			Theme.Fonts.Heading
		)
		local scroll = Instance.new("ScrollingFrame")
		scroll.Name, scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness =
			"Content", 1, 0, 4
		scroll.Position, scroll.Size = UDim2.fromOffset(12, 68), UDim2.fromOffset(w - 24, h - 78)
		scroll.CanvasSize, scroll.AutomaticCanvasSize, scroll.ScrollingDirection, scroll.Parent =
			UDim2.new(), Enum.AutomaticSize.Y, Enum.ScrollingDirection.Y, card
		local list = Instance.new("UIListLayout")
		list.SortOrder, list.Padding, list.Parent =
			Enum.SortOrder.LayoutOrder, UDim.new(0, 6), scroll
		local sequence = 0
		local function add(row: GuiObject)
			sequence += 1
			row.LayoutOrder = sequence
		end
		local function button(id: string, key: string, cb: () -> ())
			local b = Button.create(
				scroll,
				Text.text(key),
				UDim2.new(),
				UDim2.new(1, -6, 0, 48),
				cb,
				true
			)
			b.Name, b.TextSize = id, 16
			add(b)
			return b
		end
		local function label(value: string)
			local l = E.label(scroll, value, 0, 0, w - 34, 22, 16)
			l.Size, l.AutomaticSize = UDim2.new(1, -8, 0, 24), Enum.AutomaticSize.Y
			add(l)
			return l
		end
		if page == "Help" then
			for i, icon in { "Map", "Passport", "Bank", "Courier", "Home", "Player" } do
				local item = E.frame(
					scroll,
					"HelpCard" .. i,
					UDim2.new(),
					UDim2.new(1, -6, 0, 94),
					Theme.Colors.AccentSoft
				)
				item.AutomaticSize = Enum.AutomaticSize.Y
				E.corner(item, 8)
				Icon.create(item, icon, 8, 9, 42)
				E.label(
					item,
					Text.text("PX.Help" .. i),
					60,
					4,
					w - 116,
					34,
					17,
					Theme.Colors.Ink,
					Theme.Fonts.Strong
				)
				local body =
					E.label(item, Text.text("PX.Help" .. i .. "Text"), 60, 39, w - 116, 42, 15)
				body.AutomaticSize = Enum.AutomaticSize.Y
				add(item)
			end
		elseif page == "NameSettings" then
			button(
				"Nickname",
				if player:GetAttribute("ShowRobloxNick") then "PX.HideNick" else "PX.ShowNick",
				function()
					player:SetAttribute("ShowRobloxNick", not player:GetAttribute("ShowRobloxNick"))
					draw()
				end
			)
			for _, range in { 0, 25, 45, 75 } do
				local b = button("Range" .. range, "PX.NameSettings", function()
					player:SetAttribute("NameDistance", range)
					draw()
				end)
				b.Text = (
					if (player:GetAttribute("NameDistance") or 45) == range then "✓  " else ""
				) .. Text.format("PX.NameRange", { value = math.round(range * 0.28) })
			end
		elseif page == "Celebrations" then
			parties.draw(label, button)
		elseif page == "Events" then
			if Replicated:GetAttribute("HandBuiltMode") then
				button("Celebrations", "PX.Celebrations", function()
					Pages.open(pg, "Celebrations")
				end)
			end
			local now = Calendar.now()
			local nextEvent, phase = Calendar.state(now)
			if phase ~= "Later" then
				label(Text.format(if phase == "Soon" then "PX.EventSoon" else "PX.EventNow", {
					event = Text.text("PX." .. nextEvent.id),
					minutes = math.max(1, math.ceil((nextEvent.start - now) / 60)),
				}))
			end
			if phase == "Active" and (player:GetAttribute("WeekendSteps") or 0) < 3 then
				button("EventDirections", "PX.EventDirections", function()
					pg:SetAttribute("WeekendDirections", nextEvent.start)
					close()
				end)
			end
			label(Text.text("PX.Schedule"))
			for _, event in Calendar.upcoming(now) do
				local localTime = Text.localDate(event.start, true)
				label(localTime .. "  ·  " .. Text.text("PX." .. event.id))
				label(Text.text("PX." .. event.id .. "Help"))
			end
		elseif chosen and chatName and page == "Messages" then
			local folder = Chat:FindFirstChild("TextChannels")
			local channel = folder and folder:FindFirstChild(chatName)
			label("@" .. chosen.Name)
			local history = label(table.concat(received[chatName] or {}, "\n"))
			refresh = function()
				if history.Parent and chatName then
					history.Text = table.concat(received[chatName] or {}, "\n")
				end
			end
			local draft = Instance.new("TextBox")
			draft.Name, draft.Size, draft.FontFace, draft.TextSize =
				"Message", UDim2.new(1, -6, 0, 56), Theme.Fonts.Body, 16
			draft.Text, draft.ClearTextOnFocus, draft.PlaceholderText, draft.TextWrapped =
				"", false, Text.text("PX.Draft"), true
			draft.Parent = scroll
			add(draft)
			button("Send", "PX.SendChat", function()
				local body = draft.Text
				if body == "" or not channel or not channel:IsA("TextChannel") then
					return
				end
				draft.Text = ""
				local ok, result = pcall(function()
					return channel:SendAsync(body)
				end)
				if not ok or not result or result.Status ~= Enum.TextChatMessageStatus.Success then
					label(Text.text("PX.ChatOff"))
				end
			end)
		else
			if page == "Friends" then
				for _, row in { { "Family", "PX.Family" }, { "Home", "PX.Housing" } } do
					button(row[1], row[2], function()
						close()
						Pages.open(pg, row[1])
					end)
				end
			end
			label(Text.text("PX.PlayersHere"))
			local peers = Players:GetPlayers()
			table.sort(peers, function(a, b)
				return a.Name:lower() < b.Name:lower()
			end)
			if #peers == 1 then
				label(Text.text("PX.Alone"))
			end
			for _, peer in peers do
				if peer == player then
					continue
				end
				label((peer:GetAttribute("RPName") or peer.DisplayName) .. "  ·  @" .. peer.Name)
				if page == "Friends" then
					button("Invite_" .. peer.UserId, "PX.Invite", function()
						local remote = Replicated:FindFirstChild("HouseholdRemote")
						if remote and remote:IsA("RemoteEvent") then
							require(script.Parent.HouseholdClient).inviteHome(peer.UserId)
						end
					end)
					button("Taxi_" .. peer.UserId, "PX.TaxiFriend", function()
						close()
						Replicated.GameAction:FireServer("TaxiFriend", tostring(peer.UserId))
					end)
				end
				button("Whisper_" .. peer.UserId, "PX.Whisper", function()
					local endpoint = Replicated:FindFirstChild("RequestDirectChannel")
					local ok, name = pcall(function()
						return (endpoint :: RemoteFunction):InvokeServer(peer.UserId)
					end)
					if current ~= page or not scroll.Parent then
						return
					end
					local folder = Chat:FindFirstChild("TextChannels")
					if
						ok
						and typeof(name) == "string"
						and folder
						and folder:WaitForChild(name, 4)
					then
						current, chosen, chatName = "Messages", peer, name
						draw()
					else
						label(Text.text("PX.ChatOff"))
					end
				end)
			end
		end
	end
	parties = require(script.Parent.CelebrationClient).new(gui, function()
		if current == "Celebrations" then
			draw()
		end
	end)
	local pages = Pages.connect(pg, function(page)
		close()
		if supported[page] then
			current = page
			if page == "Celebrations" then
				parties.open()
			end
			draw()
		end
	end)
	local input = Input.InputBegan:Connect(function(key, processed)
		if processed or Input:GetFocusedTextBox() then
			return
		end
		if
			key.KeyCode == Enum.KeyCode.G
			and (current == "Emotes" or not require(UI.ModalState).blocked(pg))
		then
			if current == "Emotes" then
				close()
			else
				Pages.open(pg, "Emotes")
			end
		elseif key.KeyCode == Enum.KeyCode.Escape and current then
			close()
		end
	end)
	local function peersChanged(peer: Player)
		if peer == chosen and not peer.Parent then
			chosen, chatName = nil, nil
		end
		if current == "Friends" or current == "Messages" then
			task.defer(draw)
		end
	end
	local join = Players.PlayerAdded:Connect(peersChanged)
	local leave = Players.PlayerRemoving:Connect(function(peer)
		if peer == chosen then
			chosen, chatName = nil, nil
		end
		task.defer(peersChanged, peer)
	end)
	local messages = Chat.MessageReceived:Connect(function(message)
		local channel = message.TextChannel
		if
			not channel
			or not channel.Name:match("^SamaraDM_")
			or not message.TextSource
			or message.Status ~= Enum.TextChatMessageStatus.Success
		then
			return
		end
		local from = Players:GetPlayerByUserId(message.TextSource.UserId)
		if not from then
			return
		end
		local buffer = received[channel.Name] or {}
		if #buffer >= 15 then
			table.remove(buffer, 1)
		end
		table.insert(buffer, from.DisplayName .. " · " .. message.Text)
		received[channel.Name] = buffer
		if chatName == channel.Name and refresh then
			refresh()
		end
	end)
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	local locale = Text.changed(draw)
	return function()
		close()
		parties.destroy()
		pages:Disconnect()
		input:Disconnect()
		messages:Disconnect()
		resize:Disconnect()
		join:Disconnect()
		leave:Disconnect()
		locale()
		gui:Destroy()
	end
end
return Community
