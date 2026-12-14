--!strict
local Players = game:GetService("Players")
local Collection = game:GetService("CollectionService")
local Text = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local Names = {}
function Names.start(): () -> ()
	local entries: { [Player]: any } = {}
	local localPlayer = Players.LocalPlayer
	local cityLabels: { [BillboardGui]: number } = {}
	local seated = false
	local function setSeated(value: boolean)
		if value == seated then
			return
		end
		seated = value
		for widget, limit in cityLabels do
			widget.MaxDistance = if seated then math.min(limit, 20) else limit
		end
	end
	local function register(item: Instance)
		if not item:IsA("BillboardGui") then
			return
		end
		local city = workspace:FindFirstChild("City")
		if not (city and item:IsDescendantOf(city)) then
			return
		end
		local maximum = if item.MaxDistance > 0 then math.min(45, item.MaxDistance) else 45
		cityLabels[item] = maximum
		item.AlwaysOnTop, item.MaxDistance =
			false, if seated then math.min(20, maximum) else maximum
	end
	local added = Collection:GetInstanceAddedSignal("SamaraCityBillboard"):Connect(register)
	local removed = Collection:GetInstanceRemovedSignal("SamaraCityBillboard")
		:Connect(function(item)
			if item:IsA("BillboardGui") then
				cityLabels[item] = nil
			end
		end)
	local alive = true
	for _, item in Collection:GetTagged("SamaraCityBillboard") do
		register(item)
	end
	local seatConnection: RBXScriptConnection? = nil
	local function watchSeat(character: Model)
		if seatConnection then
			seatConnection:Disconnect()
			seatConnection = nil
		end
		setSeated(false)
		local human = character:WaitForChild("Humanoid", 10)
		if
			not alive
			or character ~= localPlayer.Character
			or not human
			or not human:IsA("Humanoid")
		then
			return
		end
		setSeated(human.SeatPart ~= nil)
		seatConnection = human.Seated:Connect(setSeated)
	end
	local respawn = localPlayer.CharacterAdded:Connect(watchSeat)
	if localPlayer.Character then
		task.spawn(watchSeat, localPlayer.Character)
	end
	local distance = localPlayer:GetAttributeChangedSignal("NameDistance"):Connect(function()
		for player, entry in entries do
			if entry.Gui then
				entry.Gui.MaxDistance = localPlayer:GetAttribute("NameDistance") or 45
				entry.Gui.Enabled = player ~= localPlayer and entry.Gui.MaxDistance > 0
			end
		end
	end)
	local function remove(player: Player)
		local entry = entries[player]
		if not entry then
			return
		end
		for _, c in entry.Connections do
			c:Disconnect()
		end
		for _, c in entry.Rig do
			c:Disconnect()
		end
		if entry.Gui then
			entry.Gui:Destroy()
		end
		entries[player] = nil
	end
	local function add(player: Player)
		if entries[player] then
			return
		end
		local entry = { Connections = {}, Rig = {}, Gui = nil }
		entries[player] = entry
		local function render()
			if entry.Gui then
				entry.Gui:Destroy()
				entry.Gui = nil
			end
			local char = player.Character
			local head = char and char:FindFirstChild("Head")
			local human = char and char:FindFirstChildOfClass("Humanoid")
			if not head or not head:IsA("BasePart") or not human then
				return
			end
			human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			local gui = Instance.new("BillboardGui")
			gui.Name, gui.Adornee, gui.Size = "ResidentName", head, UDim2.fromOffset(210, 74)
			gui.StudsOffsetWorldSpace, gui.MaxDistance, gui.AlwaysOnTop =
				Vector3.new(0, 3.2, 0), localPlayer:GetAttribute("NameDistance") or 45, false
			gui.Enabled = player ~= localPlayer and gui.MaxDistance > 0
			gui:SetAttribute("LocalizationVerbatim", true)
			gui.Parent = head
			entry.Gui = gui
			local role = player:GetAttribute("ShiftRole")
			local rank = player:GetAttribute("WorkRankKey")
			local lines = { player:GetAttribute("RPName") or player.DisplayName }
			if player:GetAttribute("FamilyName") then
				table.insert(lines, player:GetAttribute("FamilyName"))
			end
			if role then
				table.insert(
					lines,
					Text.display(role) .. (if rank then " · " .. Text.text(rank) else "")
				)
			end
			local badge = player:GetAttribute("ResidentBadge")
			if badge then
				local name = if badge == "Calendar"
					then Text.format(
						"Today.Edition",
						{ n = player:GetAttribute("CalendarEdition") or 1 }
					)
					else Text.text("Badge." .. badge)
				table.insert(lines, "✦ " .. name)
			end
			if player:GetAttribute("NewResident") then
				table.insert(lines, Text.text("PX.New"))
			end
			if player:GetAttribute("SevenVisits") then
				lines[1] = "✦ " .. lines[1]
			end
			if localPlayer:GetAttribute("ShowRobloxNick") then
				table.insert(lines, "@" .. player.Name)
			end
			gui.Size = UDim2.fromOffset(224, 18 * #lines)
			for i, value in lines do
				local label = Instance.new("TextLabel")
				label.Size, label.Position =
					UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, (i - 1) * 18)
				label.BackgroundTransparency, label.Text, label.TextSize =
					1, value, if i == 1 then 16 else 14
				label.FontFace =
					Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Medium)
				label.TextColor3 = if value == player:GetAttribute("FamilyName")
					then player:GetAttribute("FamilyColor") or Color3.new(1, 1, 1)
					else Color3.fromHex("FFFCF3")
				label.TextStrokeColor3, label.TextStrokeTransparency = Color3.fromHex("172B57"), 0.2
				label.Parent = gui
			end
		end
		entry.Render = render
		for _, attr in
			{
				"RPName",
				"ShiftRole",
				"WorkRankKey",
				"FamilyName",
				"FamilyColor",
				"NewResident",
				"SevenVisits",
				"ResidentBadge",
				"CalendarEdition",
			}
		do
			table.insert(entry.Connections, player:GetAttributeChangedSignal(attr):Connect(render))
		end
		local function character(char: Model)
			for _, connection in entry.Rig do
				connection:Disconnect()
			end
			table.clear(entry.Rig)
			local function changed(child: Instance)
				if child.Name == "Head" or child:IsA("Humanoid") then
					render()
				end
			end
			table.insert(entry.Rig, char.ChildAdded:Connect(changed))
			table.insert(entry.Rig, char.ChildRemoved:Connect(changed))
			render()
		end
		table.insert(entry.Connections, player.CharacterAdded:Connect(character))
		if player.Character then
			character(player.Character)
		end
	end
	for _, player in Players:GetPlayers() do
		add(player)
	end
	local function refresh()
		for _, entry in entries do
			entry.Render()
		end
	end
	local stopLocale = Text.changed(refresh)
	local nick = localPlayer:GetAttributeChangedSignal("ShowRobloxNick"):Connect(refresh)
	local joined = Players.PlayerAdded:Connect(add)
	local left = Players.PlayerRemoving:Connect(remove)
	return function()
		alive = false
		stopLocale()
		nick:Disconnect()
		added:Disconnect()
		removed:Disconnect()
		distance:Disconnect()
		respawn:Disconnect()
		if seatConnection then
			seatConnection:Disconnect()
		end
		joined:Disconnect()
		left:Disconnect()
		for player in entries do
			remove(player)
		end
	end
end
return Names
