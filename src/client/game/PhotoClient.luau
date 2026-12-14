--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Tags = game:GetService("CollectionService")
local Text = require(Replicated.Shared.localization.Text)
local Camera = require(script.Parent.PhotoCamera)
local Preview = require(script.Parent.PhotoPreview)
local Spots = require(Replicated.Shared.world.PostcardCatalog)
local Theme = require(script.Parent.Parent.ui.Theme)
local E = require(script.Parent.Parent.ui.Elements)
local Client = {}
local player = Players.LocalPlayer
local gui: ScreenGui?
local controller: any
local core: { [Enum.CoreGuiType]: boolean } = {}
local starter = game:GetService("StarterGui")
local held: { [Instance]: boolean } = {}
local desk: RemoteFunction?
local generation = 0
local initialized = false
local working = false
local style = Theme.Colors
local function tr(key: string): string
	return Text.text("Photo." .. key)
end
local function call(action: string, ...: any): (boolean, any)
	local remote = desk
	if not remote then
		return false, "Unavailable"
	end
	local ok, accepted, answer = pcall(remote.InvokeServer, remote, action, ...)
	if not ok then
		return false, "Unavailable"
	end
	return accepted, answer
end
local function button(
	parent: Instance,
	name: string,
	caption: string,
	x: number,
	y: number,
	w: number,
	callback: () -> (),
	primary: boolean?
): TextButton
	local b = Instance.new("TextButton")
	b.Name, b.Text, b.Position, b.Size =
		name, caption, UDim2.fromOffset(x, y), UDim2.fromOffset(w, 48)
	b.BackgroundColor3 = if primary then style.AccentEdge else style.HUD
	b.TextColor3, b.BorderSizePixel, b.FontFace, b.TextSize =
		style.HUDText, 0, Theme.Fonts.Strong, 15
	b.AutoButtonColor = true
	b.Parent = parent
	E.corner(b, 8)
	b.Activated:Connect(callback)
	return b
end
function Client.close()
	generation += 1
	working = false
	if controller then
		controller.close()
		controller = nil
	end
	if gui then
		gui:Destroy()
		gui = nil
	end
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if pg then
		pg:SetAttribute("PhotoOverlay", false)
	end
	for screen, value in held do
		if screen.Parent and screen:IsA("ScreenGui") then
			screen.Enabled = value
		end
	end
	table.clear(held)
	for which, was in core do
		pcall(starter.SetCoreGuiEnabled, starter, which, was)
	end
	table.clear(core)
end
local function surface(name: string): (ScreenGui, Frame, number, number)
	Client.close()
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local g = Instance.new("ScreenGui")
	g.Name, g.DisplayOrder, g.ResetOnSpawn, g.ScreenInsets, g.ZIndexBehavior =
		name, 2900, false, Enum.ScreenInsets.CoreUISafeInsets, Enum.ZIndexBehavior.Sibling
	g.Parent = pg
	gui = g
	local c = E.frame(g, "Viewfinder", UDim2.new(), UDim2.fromScale(1, 1))
	c.Active = true
	for _, name2 in
		{ "SamaraHUD", "InteractionPrompt", "Community", "CivicUI", "TouchGui", "DevPanel" }
	do
		local screen = pg:FindFirstChild(name2)
		if screen and screen:IsA("ScreenGui") and screen.Enabled then
			held[screen] = true
			screen.Enabled = false
		end
	end
	for _, which in
		{
			Enum.CoreGuiType.Health,
			Enum.CoreGuiType.Chat,
			Enum.CoreGuiType.PlayerList,
			Enum.CoreGuiType.EmotesMenu,
		}
	do
		local ok, was = pcall(starter.GetCoreGuiEnabled, starter, which)
		if ok and was and pcall(starter.SetCoreGuiEnabled, starter, which, false) then
			core[which] = was
		end
	end
	pg:SetAttribute("PhotoOverlay", true)
	return g, c, math.floor(g.AbsoluteSize.X), math.floor(g.AbsoluteSize.Y)
end
local function line(p: Instance, s: string, x: number, y: number, w: number, h: number): TextLabel
	local label = E.label(p, s, x, y, w, h, 15, style.HUDText, Theme.Fonts.Strong)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.BackgroundColor3, label.BackgroundTransparency = style.HUD, 0.11
	E.corner(label, 7)
	return label
end
local function playPose(index: number)
	local c = player.Character
	local animate = c and c:FindFirstChild("Animate")
	local handler = animate and animate:FindFirstChild("PlayEmote")
	if index > 1 and handler and handler:IsA("BindableFunction") then
		task.spawn(function()
			handler:Invoke(({ "", "wave", "point", "cheer" })[index])
		end)
	elseif index == 1 and c then
		local human = c:FindFirstChildOfClass("Humanoid")
		local animator = human and human:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				if table.find({ "wave", "point", "cheer" }, string.lower(track.Name)) then
					track:Stop(0.15)
				end
			end
		end
	end
end
function Client.open()
	local g, canvas, w, h = surface("CityPhotoCamera")
	controller = Camera.open(canvas, Client.close)
	if not controller then
		Client.close()
		return
	end
	local token = generation
	local filter, pose = 1, 1
	local visible = false
	local close = button(canvas, "Close", tr("Close"), 6, 4, 82, Client.close)
	local album = button(canvas, "Album", tr("Album"), w - 125, 4, 119, function()
		Client.album()
	end)
	local help = line(
		canvas,
		tr("Help"),
		math.floor((w - math.min(190, w - 226)) / 2),
		9,
		math.min(190, w - 226),
		34
	)
	local function message(key)
		if g.Parent then
			help.Text = tr(key)
		end
	end
	local panelWidth = math.min(340, w - 12)
	local panel = E.frame(
		canvas,
		"Controls",
		UDim2.fromOffset(math.floor((w - panelWidth) / 2), h - 161),
		UDim2.fromOffset(panelWidth, 103),
		style.HUD
	)
	E.corner(panel, 9)
	panel.BackgroundTransparency = 0.13
	panel.Visible = false
	local col = (panelWidth - 12) / 4
	local filterB: TextButton
	filterB = button(panel, "Filter", tr("Filter1"), 3, 2, col, function()
		filter = filter % 4 + 1
		controller.filter(filter)
		filterB.Text = tr("Filter" .. filter)
	end)
	local poseB: TextButton
	poseB = button(panel, "Pose", tr("Pose1"), col + 5, 2, col, function()
		local nextPose = pose % 4 + 1
		local ok, why = call("Pose", nextPose)
		if token ~= generation then
			return
		end
		if ok then
			pose = nextPose
			playPose(pose)
			poseB.Text = tr("Pose" .. pose)
		else
			message(why)
		end
	end)
	local zoom: TextButton
	zoom = button(panel, "Zoom", tr("Zoom"), 2 * col + 7, 2, col, function()
		zoom.Text = tr("Zoom") .. " " .. controller.zoom() .. "°"
	end)
	button(panel, "Up", "↑", 3 * col + 9, 2, col, function()
		controller.move(Vector3.yAxis)
	end)
	for i, cfg in
		{
			{ "Left", "←", -Vector3.xAxis },
			{ "Forward", "▲", -Vector3.zAxis },
			{ "Back", "▼", Vector3.zAxis },
			{ "Right", "→", Vector3.xAxis },
		}
	do
		button(panel, cfg[1], cfg[2], 3 + (i - 1) * (col + 2), 53, col, function()
			controller.move(cfg[3])
		end)
	end
	local bottom =
		E.frame(canvas, "ShutterBar", UDim2.fromOffset(0, h - 54), UDim2.fromOffset(w, 50))
	local bw = math.min(132, math.floor((w - 16) / 3))
	local groupX = math.floor((w - 3 * bw - 8) / 2)
	button(bottom, "Settings", tr("Tools"), groupX, 0, bw, function()
		visible = not visible
		panel.Visible = visible
	end)
	button(bottom, "Shutter", tr("Shoot"), groupX + bw + 4, 0, bw, function()
		if working then
			return
		end
		working = true
		if pose > 1 then
			local accepted = call("Pose", pose)
			if token ~= generation then
				return
			end
			if accepted then
				playPose(pose)
				task.wait(0.32)
			end
			if token ~= generation then
				return
			end
		end
		local intent = game:GetService("HttpService"):GenerateGUID(false)
		local ok, why = call("Capture", intent, controller.frame(), filter)
		if token ~= generation then
			return
		end
		working = false
		message(if ok then "Saved" else why)
	end, true)
	local minimal: TextButton
	minimal = button(bottom, "Hide", "◉", groupX + 2 * bw + 8, 0, bw, function()
		close.Visible = not close.Visible
		album.Visible, help.Visible, panel.Visible =
			close.Visible, close.Visible, close.Visible and visible
		bottom.Settings.Visible = close.Visible
		minimal.Text = if close.Visible then "◉" else "☰"
	end)
	button(panel, "Down", "↓", 3 * col + 9, -50, col, function()
		controller.move(-Vector3.yAxis)
	end)
end
local function stamp(card: any): string
	return Text.format("Photo.Stamp", {
		place = if card.Zone == 1
				and card.Spot
				and Spots[card.Spot]
			then Text.text("Postcard." .. Spots[card.Spot].Id)
			else tr("Zone" .. card.Zone),
		clock = string.format("%02d:%02d", math.floor(card.Light / 60), card.Light % 60),
		count = card.People,
	})
end
local function gallery(board: boolean)
	local _, canvas, w, h = surface(if board then "CityPhotoBoard" else "CityPhotoAlbum")
	local token = generation
	canvas.BackgroundColor3, canvas.BackgroundTransparency = style.Canvas, 0
	local header =
		line(canvas, tr(if board then "Board" else "Album"), 6, 5, math.max(100, w - 103), 44)
	button(canvas, "Close", tr("Close"), w - 89, 3, 83, Client.close)
	local scene = E.frame(
		canvas,
		"Scene",
		UDim2.fromOffset(6, 55),
		UDim2.fromOffset(w - 12, math.max(54, h - 166)),
		style.HUD
	)
	local info = line(canvas, "", 6, h - 106, w - 12, 44)
	local actions = E.frame(canvas, "Actions", UDim2.fromOffset(0, h - 54), UDim2.fromOffset(w, 50))
	local cards: { any } = {}
	local index = 1
	local confirming = false
	local function choose(i)
		if #cards == 0 then
			return
		end
		index = (i - 1) % #cards + 1
		local card = cards[index]
		for _, child in scene:GetChildren() do
			child:Destroy()
		end
		for _, child in actions:GetChildren() do
			child:Destroy()
		end
		local sequence = card.Id
		header.Text = Text.format(
			"Photo.Page",
			{ title = tr(if board then "Board" else "Album"), index = index, count = #cards }
		)
		info.Text = Text.format("Photo.Votes", { caption = stamp(card), count = card.Likes })
		local sx = if board then 3 else 4
		local bw = math.floor((w - (sx + 1) * 4) / sx)
		local function add(n, name, s, cb, accent)
			return button(actions, name, s, 4 + (n - 1) * (bw + 4), 0, bw, cb, accent)
		end
		add(1, "Previous", "‹", function()
			confirming = false
			choose(index - 1)
		end)
		local label = if board
			then (if card.Liked then "✓ ♥" else tr("Like"))
			else (if card.Posted then tr("Posted") else tr("Post"))
		add(2, if board then "Like" else "Post", label, function()
			if working then
				return
			end
			working = true
			local success, msg = call(if board then "Like" else "Post", sequence)
			if token ~= generation then
				return
			end
			working = false
			if success then
				if board and not card.Liked then
					card.Likes += 1
					card.Liked = true
				end
				card.Posted = true
				local b = actions:FindFirstChild(if board then "Like" else "Post") :: TextButton?
				if b then
					b.Text = if board then "✓ ♥" else tr("Posted")
				end
			end
			info.Text = Text.format("Photo.Votes", { caption = tr(msg), count = card.Likes })
		end, true)
		if not board then
			local b: TextButton
			b = add(3, "Remove", tr("Remove"), function()
				if not confirming then
					confirming = true
					b.Text = tr("Confirm")
					return
				end
				if working then
					return
				end
				working = true
				local success, msg = call("Remove", sequence)
				if token ~= generation then
					return
				end
				working = false
				if success then
					gallery(false)
				else
					info.Text = tr(msg)
				end
			end)
		end
		add(sx, "Next", "›", function()
			confirming = false
			choose(index + 1)
		end)
		local ok, frame = call("Detail", sequence)
		if token ~= generation or cards[index].Id ~= sequence then
			return
		end
		if ok then
			Preview.create(scene, frame)
		else
			info.Text = tr(frame)
		end
	end
	local ok, result = call(if board then "Board" else "Album")
	if token ~= generation then
		return
	end
	if not ok then
		info.Text = tr(result)
		return
	end
	cards = result
	if #cards == 0 then
		info.Text = tr(if board then "EmptyBoard" else "Empty")
		if not board then
			button(
				actions,
				"Camera",
				tr("Camera"),
				math.floor((w - 150) / 2),
				0,
				150,
				Client.open,
				true
			)
		end
	else
		choose(1)
	end
end
function Client.album()
	gallery(false)
end
function Client.start()
	if initialized then
		return
	end
	initialized = true
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	desk = Replicated:WaitForChild("CityPhotos") :: RemoteFunction
	local event = Replicated:WaitForChild("CityPhotoBoardEvent") :: RemoteEvent
	event.OnClientEvent:Connect(function()
		gallery(true)
	end)
	player.CharacterRemoving:Connect(Client.close)
	-- Only the nearby board viewer requests the leading frame. Streaming removes its local screen.
	local active: BasePart? = nil
	local screen: SurfaceGui? = nil
	local revision: number? = nil
	local day = -1
	local function detach()
		if screen then
			screen:Destroy()
		end
		screen, active, revision = nil, nil, nil
	end
	task.spawn(function()
		while pg.Parent do
			task.wait(2)
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			local nearest: BasePart? = nil
			if root and root:IsA("BasePart") and not player:GetAttribute("InteriorId") then
				for _, v in Tags:GetTagged("SamaraPhotoBoard") do
					if v:IsA("BasePart") and (v.Position - root.Position).Magnitude < 82 then
						nearest = v
						break
					end
				end
			end
			local newDay = math.floor(workspace:GetServerTimeNow() / 86400)
			if nearest ~= active then
				detach()
			end
			if not nearest then
				continue
			end
			local rev = nearest:GetAttribute("PhotoRevision") or 0
			if screen and rev == revision and day == newDay then
				continue
			end
			local success, frame = call("Featured")
			if not success or not nearest.Parent then
				continue
			end
			detach()
			active, revision, day = nearest, rev, newDay
			local face = Instance.new("SurfaceGui")
			face.Name, face.Adornee, face.Face, face.CanvasSize, face.LightInfluence, face.MaxDistance =
				"PublicPhotoDisplay", nearest, Enum.NormalId.Front, Vector2.new(608, 343), 0.25, 85
			face.Parent = pg
			screen = face
			local h1 = line(face, tr("Board"), 0, 0, 608, 47)
			h1.TextSize = 30
			if frame then
				local area =
					E.frame(face, "Featured", UDim2.fromOffset(3, 49), UDim2.fromOffset(602, 290))
				Preview.create(area, frame)
			else
				local hint = line(face, tr("EmptyBoard"), 18, 94, 572, 120)
				hint.TextWrapped, hint.TextSize = true, 22
			end
			local prompt = nearest:FindFirstChildOfClass("ProximityPrompt")
			if prompt then
				prompt.ActionText, prompt.ObjectText = tr("Browse"), tr("Board")
			end
		end
		detach()
	end)
	Text.changed(function()
		revision = nil
	end)
end
return Client
