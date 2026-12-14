--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Text = require(Replicated.Shared.localization.Text)
local E = require(script.Parent.Parent.ui.Elements)
local B = require(script.Parent.Parent.ui.Button)
local Theme = require(script.Parent.Parent.ui.Theme)
local C = Theme.Colors
local Client = {}
local remote: RemoteEvent
local refresh: any
local started = false
function Client.open(page: string)
	if not remote then
		return
	end
	remote:FireServer("View", { Page = page })
end
function Client.inviteHome(id: number)
	if remote then
		remote:FireServer("InviteHome", { Id = id })
	end
end
function Client.inviteFamily(id: number)
	if remote then
		remote:FireServer("InviteFamily", { Id = id })
	end
end
function Client.start()
	if started then
		return
	end
	started = true
	remote = Replicated:WaitForChild("HouseholdRemote") :: RemoteEvent
	local player = Players.LocalPlayer
	-- The authoritative destination arrives with the transition. Streaming can reveal the
	-- model before the replicated character pose, and the default camera runs each render frame.
	local viewToken = 0
	local function faceRoom(view: any)
		viewToken += 1
		local token = viewToken
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local human = char and char:FindFirstChildOfClass("Humanoid")
		local cam = workspace.CurrentCamera
		if not char or not root or not root:IsA("BasePart") or not human or not cam then
			return
		end
		local run = game:GetService("RunService")
		local deadline = os.clock() + 4
		while (root.Position - view.arrival.Position).Magnitude > 5 do
			if os.clock() > deadline or player.Character ~= char or viewToken ~= token then
				return
			end
			run.Heartbeat:Wait()
		end
		if player.Character ~= char or viewToken ~= token then
			return
		end
		local aim = view.focus
		local eye = view.arrival:PointToWorldSpace(Vector3.new(2.3, 2.65, 5.7))
		local framed = CFrame.lookAt(eye, aim)
		cam.CameraType = Enum.CameraType.Scriptable
		cam.Focus = CFrame.new(aim)
		cam.CFrame = framed
		run.RenderStepped:Wait()
		run.RenderStepped:Wait()
		if workspace.CurrentCamera ~= cam or viewToken ~= token then
			return
		end
		cam.CameraSubject = human
		cam.CameraType = Enum.CameraType.Custom
		cam.Focus = CFrame.new(root.Position + Vector3.yAxis * 1.5)
		cam.CFrame = framed
	end
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	require(Replicated.Shared.civic.PhoneActions).connect(pg, function(page)
		if page == "Family" or page == "Home" then
			Client.open(page)
		end
	end)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Household"
	gui.DisplayOrder = 2102
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui:SetAttribute("LocalizationVerbatim", true)
	gui.Parent = pg
	local shade = E.frame(gui, "Backdrop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.Ink)
	shade.BackgroundTransparency = 0.42
	shade.Active = true
	shade.Visible = false
	local card =
		E.frame(shade, "Window", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.95, 0.94), C.Surface)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	E.corner(card, 14)
	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(650, 690)
	constraint.Parent = card
	local title = E.label(card, "", 16, 5, 100, 48, 22, C.Ink, Theme.Fonts.Heading)
	title.Size = UDim2.new(1, -80, 0, 48)
	local body = Instance.new("ScrollingFrame")
	body.Name = "Content"
	body.Position = UDim2.fromOffset(12, 58)
	body.Size = UDim2.new(1, -24, 1, -66)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 5
	body.Parent = card
	local flow = Instance.new("UIListLayout")
	flow.SortOrder = Enum.SortOrder.LayoutOrder
	flow.Padding = UDim.new(0, 7)
	flow.Parent = body
	flow:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		body.CanvasSize = UDim2.fromOffset(0, flow.AbsoluteContentSize.Y + 12)
	end)
	local current: any = nil
	local page = "Home"
	local gardenSlot, gardenKind, gardenRot = 1, "Flowers", 0
	local confirm: any = nil
	local incoming: any = nil
	local message = ""
	local familyName, preset, colour = "", "Volga", 1
	local planner = {
		kind = "Chair",
		id = nil,
		x = 0,
		z = 0,
		r = 0,
		tab = "Browse",
		scroll = 0,
		suggest = true,
	}
	local toastGeneration = 0
	local function close()
		shade.Visible = false
		for _, child in body:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		pg:SetAttribute("HouseholdOverlay", false)
		confirm = nil
	end
	local dismiss =
		B.create(card, "×", UDim2.new(1, -55, 0, 5), UDim2.fromOffset(48, 48), close, true)
	dismiss.Name = "CloseHome"
	local banner = B.create(gui, "", UDim2.new(0.5, 0, 0, 9), UDim2.new(0.9, 0, 0, 56), function()
		if incoming then
			Client.open(if incoming.Kind == "InviteFamily" then "Family" else "Home")
		end
	end, true)
	banner.Name = "HouseholdNotification"
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Visible = false
	local bannerCap = Instance.new("UISizeConstraint")
	bannerCap.MaxSize = Vector2.new(490, 75)
	bannerCap.Parent = banner
	local function notice(s: string, persist: boolean?)
		toastGeneration += 1
		local gen = toastGeneration
		banner.Text = s
		banner.Visible = not shade.Visible
		task.delay(if persist then 10 else 3, function()
			if toastGeneration == gen then
				banner.Visible = false
			end
		end)
	end
	local function request(action: string, args: any?)
		local a = args or {}
		a.RequestId = game:GetService("HttpService"):GenerateGUID(false)
		if current and a.Revision == nil then
			a.Revision = current.Home.Revision
		end
		remote:FireServer(action, a)
	end
	local function go(to: string)
		page = to
		confirm = nil
		message = ""
		body.CanvasPosition = Vector2.zero
		refresh()
	end
	local function row(obj: GuiObject, order: number, height: number)
		obj.LayoutOrder = order
		obj.Size = UDim2.new(1, -7, 0, height)
	end
	local seq = 0
	local function label(s: string, h: number?)
		seq += 1
		local v = E.label(body, s, 0, 0, 100, h or 45, 17, C.Ink, Theme.Fonts.Body)
		v.TextWrapped = true
		row(v, seq, h or 45)
		return v
	end
	local function button(id: string, s: string, click: () -> (), accent: boolean?)
		seq += 1
		local v = B.create(body, s, UDim2.new(), UDim2.new(1, -7, 0, 48), click, not accent)
		v.Name = id
		row(v, seq, 48)
		return v
	end
	local function check(id: string, s: string, action: string, args: any)
		button(id, s, function()
			confirm = { title = s, action = action, args = args, revision = current.Home.Revision }
			body.CanvasPosition = Vector2.zero
			refresh()
		end)
	end
	local function inviteText(t: any): string
		return Text.format("PX.Family." .. t.Kind .. "Notice", { person = t.From })
	end
	local function pending()
		for _, t in current.Invites do
			label(inviteText(t), 52)
			button("AcceptInvite", Text.text("PX.Family.Accept"), function()
				incoming = nil
				request("Accept", { Token = t.Token })
			end, true)
			button("DeclineInvite", Text.text("PX.Family.Decline"), function()
				incoming = nil
				request("Decline", { Token = t.Token })
				task.delay(0.22, function()
					Client.open(page)
				end)
			end)
		end
	end
	local function names(s: string): string
		return Text.text("PX.Home." .. s)
	end
	local function item(k: string): string
		return Text.text("PX.Home.Item." .. k)
	end
	local function familyPage()
		pending()
		local f = current.Family
		if f then
			label(f.Name .. " · " .. Text.format("PX.Family.Members", { count = #f.Members }))
			for _, m in f.Members do
				label(
					m.Name
						.. " · "
						.. Text.text(if m.Online then "PX.Family.Online" else "PX.Family.Offline"),
					36
				)
				if m.Id ~= player.UserId then
					button(
						"FamilyVisit" .. m.Id,
						Text.format("PX.Home.Visit", { person = m.Name }),
						function()
							request("Enter", { Id = m.Id })
						end
					)
				end
			end
			for _, p in current.People do
				if p.Id ~= player.UserId and not p.Family then
					button(
						"FamilyInvite" .. p.Id,
						Text.format("PX.Family.InviteFamily", { person = p.Name }),
						function()
							Client.inviteFamily(p.Id)
						end
					)
				end
			end
			check("LeaveFamily", Text.text("PX.Family.Leave"), "Leave", {})
		else
			label(Text.text("PX.Family.NameHint"))
			seq += 1
			local input = Instance.new("TextBox")
			input.Name = "FamilyName"
			input.ClearTextOnFocus = false
			input.PlaceholderText = Text.text("PX.Family.Name")
			input.Text = familyName
			input.TextSize = 18
			input.FontFace = Theme.Fonts.Body
			input.TextColor3 = C.Ink
			input.BackgroundColor3 = C.Canvas
			input.Parent = body
			row(input, seq, 48)
			E.corner(input, 8)
			input:GetPropertyChangedSignal("Text"):Connect(function()
				familyName = input.Text
			end)
			for _, v in { "Volga", "Orbit", "Sunrise" } do
				button(
					"Preset" .. v,
					(if v == preset and familyName == "" then "✓ " else "")
						.. Text.text("PX.Family." .. v),
					function()
						familyName = ""
						preset = v
						refresh()
					end
				)
			end
			button(
				"FamilyColour",
				Text.text("PX.Family.Colour") .. " · " .. colour .. "/" .. #current.Colours,
				function()
					colour = colour % #current.Colours + 1
					refresh()
				end
			).BackgroundColor3 =
				Color3.fromHex(current.Colours[colour])
			button("FamilyCreate", Text.text("PX.Family.Create"), function()
				request("Create", {
					Name = familyName,
					Preset = if familyName == "" then preset else nil,
					Colour = colour,
				})
			end, true)
		end
	end
	local function offers()
		for _, tier in { "Dorm", "Panel", "Modern", "House" } do
			local prices = current.Prices[tier]
			label(
				Text.text("PX.Home.Tier." .. tier) .. " · " .. Text.text("Estate.Desc." .. tier),
				54
			)
			for _, act in { "Rent", "Buy" } do
				check(
					act .. tier,
					Text.format("PX.Home." .. act, { price = Text.money(prices[act]) }),
					act,
					{ Tier = tier }
				)
			end
		end
	end
	local function gardenPage()
		if not current.AtGarden then
			label(Text.text("PX.Household.AtGarden"))
			return
		end
		local h = current.Home
		label(Text.text("Estate.GardenHelp"), 50)
		for i = 1, 6 do
			local planted = h.Garden and h.Garden[tostring(i)]
			local desc = if planted
				then Text.text("Estate.Item." .. planted.Kind)
				else Text.text("Estate.Empty")
			button(
				"GardenSlot" .. i,
				(if gardenSlot == i then "✓ " else "")
					.. Text.format("Estate.Slot", { slot = i, item = desc }),
				function()
					gardenSlot = i
					gardenRot = if planted then planted.R else 0
					refresh()
				end
			)
		end
		local old = h.Garden and h.Garden[tostring(gardenSlot)]
		if old then
			button("GardenRotate", Text.text("Estate.Rotate"), function()
				request("GardenPlace", { Kind = old.Kind, Slot = gardenSlot, R = (old.R + 1) % 4 })
			end)
			check("GardenClear", Text.text("Estate.Clear"), "GardenRemove", { Slot = gardenSlot })
		else
			for _, kind in
				{ "Flowers", "VegetableBed", "OrchardTree", "GardenBench", "PicnicTable" }
			do
				button(
					"GardenChoose" .. kind,
					(if gardenKind == kind then "✓ " else "")
						.. Text.text("Estate.Item." .. kind)
						.. " · "
						.. Text.money(current.GardenPrices[kind]),
					function()
						gardenKind = kind
						refresh()
					end
				)
			end
			button(
				"GardenTurn",
				Text.text("Estate.Rotate") .. " · " .. tostring(gardenRot * 90) .. "°",
				function()
					gardenRot = (gardenRot + 1) % 4
					refresh()
				end
			)
			check(
				"GardenPlace",
				Text.text("Estate.Place") .. " · " .. Text.text("Estate.Item." .. gardenKind),
				"GardenPlace",
				{ Slot = gardenSlot, Kind = gardenKind, R = gardenRot }
			)
		end
	end
	local function neighbours()
		local found = false
		if not current.Building then
			label(names("LobbyHint"), 66)
		end
		for _, p in current.People do
			if p.Neighbour and p.Id ~= player.UserId then
				found = true
				button(
					"Visit" .. p.Id,
					Text.format("PX.Home.Visit", { person = p.Name }),
					function()
						request("Enter", { Id = p.Id })
					end
				)
				button("Ring" .. p.Id, Text.format("PX.Home.Ring", { person = p.Name }), function()
					request("Ring", { Id = p.Id })
				end)
			end
		end
		if not found then
			label(names("NobodyHere"), 58)
		end
	end
	local function plan()
		local ww = math.max(190, body.AbsoluteSize.X - 8)
		local hh = math.max(202, body.AbsoluteSize.Y - 3)
		seq += 1
		local layout = E.frame(body, "Planner", UDim2.new(), UDim2.fromOffset(ww, hh))
		row(layout, seq, hh)
		require(script.Parent.HomePlanner).show(
			layout,
			ww,
			hh,
			current,
			planner,
			refresh,
			request,
			close,
			function(id)
				confirm = {
					title = names("Remove") .. " · " .. item(planner.kind),
					action = "Remove",
					args = { Id = id },
					revision = current.Home.Revision,
				}
				body.CanvasPosition = Vector2.zero
				refresh()
			end
		)
	end

	refresh = function()
		if not current or not shade.Visible then
			return
		end
		local scroll = body.CanvasPosition
		for _, v in body:GetChildren() do
			if v:IsA("GuiObject") then
				v:Destroy()
			end
		end
		seq = 0
		title.Text = if page == "Garden"
			then Text.text("Estate.Garden")
			else names(({
				Home = "Title",
				Family = "Family",
				Build = "Build",
				Neighbours = "Neighbours",
				Offers = "Offers",
			})[page] or "Title")
		if message ~= "" and page ~= "Build" then
			label(message, 48)
		end
		if confirm then
			label(confirm.title, 52)
			button("ConfirmHousehold", names("Confirm"), function()
				local v = confirm
				confirm = nil
				v.args.Revision = v.revision
				request(v.action, v.args)
			end, true)
			button("CancelHousehold", names("Cancel"), function()
				confirm = nil
				refresh()
			end)
		elseif page == "Family" then
			familyPage()
		elseif page == "Offers" then
			offers()
		elseif page == "Garden" then
			gardenPage()
		elseif page == "Build" and current.Radius and current.Here == player.UserId then
			plan()
		else
			pending()
			if page == "Neighbours" then
				neighbours()
			end
			local h = current.Home
			if h.Tier ~= "" then
				if h.PlotId then
					label(
						Text.format("Estate.Address", {
							number = tonumber((current.CurrentPlot or h.PlotId):match("%d+")) or 0,
						}),
						42
					)
				end
				if typeof(pg:GetAttribute("OwnedHomePosition")) == "Vector3" then
					button("ShowOwnedHome", Text.text("Estate.ShowMap"), function()
						close()
						pg:SetAttribute("ShowOwnedHome", os.clock())
					end)
				end
				if current.AtGarden then
					button("OpenGarden", Text.text("Estate.Garden"), function()
						go("Garden")
					end, true)
				end
				label(Text.text("PX.Home.Tier." .. h.Tier) .. " · " .. names(h.Tenure))
				if h.Tenure == "Rented" then
					label(Text.format("PX.Home.Expires", {
						date = Text.localDate(h.Expires),
					}))
				end
				if current.Here then
					if current.Here == player.UserId then
						button("BuildHome", names("Build"), function()
							go("Build")
						end, true)
					end
					button("ExitHome", names("Exit"), function()
						request("Exit")
					end)
				else
					button("EnterMyHome", names("Enter"), function()
						request("Enter")
					end, true)
				end
				for _, access in { "Friends", "All", "Nobody" } do
					button(
						"Access" .. access,
						(if h.Access == access then "✓ " else "")
							.. names("Lock")
							.. " · "
							.. names(access),
						function()
							request("Access", { Access = access })
						end
					)
				end
				for _, p in current.People do
					if p.Id ~= player.UserId then
						button(
							"HomeInvite" .. p.Id,
							Text.format("PX.Family.InviteHome", { person = p.Name }),
							function()
								Client.inviteHome(p.Id)
							end
						)
					end
				end
			else
				label(names("LobbyHint"), 70)
			end
			if current.Here and h.Tier == "" then
				button("ExitGuest", names("Exit"), function()
					request("Exit")
				end)
			end
			button("BrowseHomes", names("ChooseRoom"), function()
				go("Offers")
			end)
			if page ~= "Neighbours" then
				button("SeeNeighbours", names("Directory"), function()
					go("Neighbours")
				end)
			end
			button("OpenFamily", names("Family"), function()
				go("Family")
			end)
		end
		task.defer(function()
			if body.Parent then
				body.CanvasPosition = scroll
			end
		end)
	end
	remote.OnClientEvent:Connect(function(type_, v)
		if type_ == "EnteredRoom" then
			task.spawn(faceRoom, v)
		elseif type_ == "View" then
			local changed = not shade.Visible or page ~= v.Page
			current = v
			page = v.Page
			shade.Visible = true
			banner.Visible = false
			pg:SetAttribute("HouseholdOverlay", true)
			if changed then
				body.CanvasPosition = Vector2.zero
				confirm = nil
			end
			if page == "Build" then
				if planner.id then
					local exists = false
					for _, it in current.Home.Items do
						if it.Id == planner.id then
							exists = true
							break
						end
					end
					if not exists then
						planner.id = nil
					end
				end
				if not planner.id then
					planner.suggest = true
				end
			end
			refresh()
		elseif type_ == "Housewarming" then
			notice(Text.format("Estate.FriendMoved", { person = v.From }), true)
		elseif type_ == "Invitation" then
			incoming = v
			notice(inviteText(v), true)
			if shade.Visible then
				Client.open(page)
			end
		elseif type_ == "Result" then
			local key = "PX.Household." .. v
			local ok, translated = pcall(Text.text, key)
			message = if ok then translated else Text.text("PX.Household.Retry")
			notice(message)
			if shade.Visible then
				refresh()
			end
		elseif type_ == "Close" then
			close()
		elseif type_ == "Refresh" and shade.Visible then
			task.delay(0.22, function()
				if shade.Visible then
					Client.open(page)
				end
			end)
		end
	end)
	Text.changed(function()
		if shade.Visible then
			refresh()
		end
	end)
end
return Client
