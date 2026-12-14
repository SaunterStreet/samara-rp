--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Tween = game:GetService("TweenService")
local Audio = require(script.Parent.Parent.audio.AudioController)
local UI = script.Parent.Parent.ui
local E = require(UI.Elements)
local Button = require(UI.Button)
local Theme = require(UI.Theme)
local Arrival = {}
local function faceStation(player: Player, camera: Camera)
	if not Replicated:GetAttribute("HandBuiltMode") then
		return
	end
	local entrances = Replicated:FindFirstChild("InteriorEntrances")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not entrances or not root or not root:IsA("BasePart") then
		return
	end
	local nearest: Vector3? = nil
	local distance = 140
	for _, marker in entrances:GetChildren() do
		if marker:IsA("Vector3Value") and marker.Name == "Station" then
			local d = (marker.Value - root.Position).Magnitude
			if d < distance then
				nearest, distance = marker.Value, d
			end
		end
	end
	if not nearest then
		return
	end
	local direction = (nearest - root.Position) * Vector3.new(1, 0, 1)
	if direction.Magnitude < 0.1 then
		return
	end
	-- The first goal (passport) is inside the station: face it, with the camera behind
	-- the avatar, so the door is the first thing a new player sees.
	root.CFrame = CFrame.lookAt(root.Position, root.Position + direction.Unit)
	local focus = root.Position + Vector3.yAxis * 1.6
	local eye = focus - direction.Unit * 10 + Vector3.yAxis * 3
	camera.Focus = CFrame.new(focus)
	camera.CFrame = CFrame.lookAt(eye, focus + direction.Unit * 18)
end
local activeCleanup: (() -> ())? = nil
local generation = 0
function Arrival.start()
	if activeCleanup then
		activeCleanup()
	end
	generation += 1
	local mine = generation
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "Arrival", 100, false
	gui.IgnoreGuiInset = true
	gui.Parent = player:WaitForChild("PlayerGui")
	player.PlayerGui:SetAttribute("ArrivalActive", true)
	local backdrop =
		E.frame(gui, "Loading", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), Theme.Colors.Canvas)
	local logo = E.label(
		backdrop,
		L10n.text("Text.6fd3669cb7af"),
		0,
		0,
		500,
		80,
		48,
		Theme.Colors.Accent,
		Theme.Fonts.Heading
	)
	logo.AnchorPoint, logo.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.35)
	logo.TextXAlignment = Enum.TextXAlignment.Center
	local line = E.label(
		backdrop,
		L10n.text("Text.72aa363dc24d"),
		0,
		0,
		600,
		50,
		20,
		Theme.Colors.Ink,
		Theme.Fonts.Strong
	)
	line.AnchorPoint, line.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.55)
	line.TextXAlignment = Enum.TextXAlignment.Center
	local panel = E.frame(
		gui,
		"StoryCard",
		UDim2.new(0.5, -290, 1, -134),
		UDim2.fromOffset(580, 116),
		Theme.Colors.Surface
	)
	E.corner(panel, 24)
	E.stroke(panel, Theme.Colors.Border, 2)
	panel.Visible = false
	local story = E.label(panel, "", 24, 8, 532, 98, 26, Theme.Colors.Ink, Theme.Fonts.Heading)
	story.TextXAlignment = Enum.TextXAlignment.Center
	local skipRequested, finishing, done = false, false, false
	local advance = false
	local lastAdvance = -math.huge
	local savedClock = game.Lighting.ClockTime
	local hiddenNames: { [Instance]: any } = {}
	local function hideNames()
		for _, resident in Players:GetPlayers() do
			if resident.Character then
				for _, item in resident.Character:GetDescendants() do
					if item:IsA("BillboardGui") then
						if hiddenNames[item] == nil then
							hiddenNames[item] = item.Enabled
						end
						item.Enabled = false
					elseif item:IsA("Humanoid") then
						if hiddenNames[item] == nil then
							hiddenNames[item] = item.DisplayDistanceType
						end
						item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
					end
				end
			end
		end
	end
	local demoCar: Model? = nil
	local demoMoped: Model? = nil
	local action: RemoteEvent? = nil
	local snapshot: any = nil
	local camera = workspace.CurrentCamera
	local controls: any = nil
	task.spawn(function()
		local module = player.PlayerScripts:WaitForChild("PlayerModule", 20)
		if module and module:IsA("ModuleScript") and not done then
			local ok, value = pcall(function()
				return require(module):GetControls()
			end)
			if ok and not done then
				controls = value
				controls:Disable()
			end
		end
	end)
	local touchGui: ScreenGui? = nil
	local touchWasEnabled = true
	local function hideTouch(child: Instance)
		if child.Name == "TouchGui" and child:IsA("ScreenGui") then
			touchGui, touchWasEnabled = child, child.Enabled
			child.Enabled = false
		end
	end
	for _, child in player.PlayerGui:GetChildren() do
		hideTouch(child)
	end
	local touchAdded = player.PlayerGui.ChildAdded:Connect(hideTouch)
	local activeTweens: { Tween } = {}
	local train: Model? = nil
	local connection: RBXScriptConnection? = nil
	local function layout()
		local size = gui.AbsoluteSize
		panel.Size = UDim2.fromOffset(math.min(580, size.X - 32), if size.Y < 450 then 96 else 116)
		panel.Position = UDim2.new(0.5, -panel.Size.X.Offset / 2, 1, -panel.Size.Y.Offset - 16)
		story.Size = UDim2.new(1, -182, 1, -16)
		story.Position = UDim2.fromOffset(16, 8)
		story.TextSize = if size.Y < 450 then 23 else 28
		logo.Size = UDim2.fromOffset(math.min(500, size.X - 32), 80)
		line.Size = UDim2.fromOffset(math.min(600, size.X - 32), 65)
	end
	local resized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
	local function cleanup()
		if done then
			return
		end
		done = true
		activeCleanup = nil
		for _, t in activeTweens do
			t:Cancel()
		end
		if train then
			Audio.stop(train)
			train:Destroy()
		end
		if demoMoped then
			demoMoped:Destroy()
		end
		if demoCar then
			demoCar:Destroy()
		end
		game.Lighting.ClockTime = savedClock
		for item, value in hiddenNames do
			if item.Parent then
				if item:IsA("BillboardGui") then
					item.Enabled = value
				elseif item:IsA("Humanoid") then
					item.DisplayDistanceType = value
				end
			end
		end
		table.clear(hiddenNames)
		if connection then
			connection:Disconnect()
		end
		resized:Disconnect()
		touchAdded:Disconnect()
		if controls then
			controls:Enable()
		end
		if touchGui and touchGui.Parent then
			touchGui.Enabled = touchWasEnabled
		end
		local function handBack(faceSquare: boolean)
			local current = workspace.CurrentCamera
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if
				generation ~= mine
				or not current
				or not humanoid
				or humanoid.SeatPart
				or player:GetAttribute("InteriorId")
			then
				return
			end
			if
				not faceSquare
				and current.CameraType == Enum.CameraType.Custom
				and current.CameraSubject == humanoid
			then
				return
			end
			if faceSquare then
				faceStation(player, current)
			end
			current.CameraSubject = humanoid
			current.CameraType = Enum.CameraType.Custom
		end
		handBack(true)
		-- The avatar and the active camera may both be replaced when a fresh profile respawns.
		-- Let the current humanoid resume control on the first rendered frames.
		task.defer(function()
			for _ = 1, 3 do
				game:GetService("RunService").RenderStepped:Wait()
				handBack(false)
			end
		end)
		player.PlayerGui:SetAttribute("ArrivalActive", false)
		gui:Destroy()
	end
	activeCleanup = cleanup
	gui.Destroying:Once(cleanup)
	local function finish()
		skipRequested = true
		if finishing or done or not action or not snapshot or not snapshot.CivicFlow then
			return
		end
		finishing = true
		for _, t in activeTweens do
			t:Cancel()
		end
		backdrop.Visible = true
		panel.Visible = false
		line.Text = L10n.text("Text.deb1b5e7e8ba")
		action:FireServer("CivicFinishArrival")
	end
	local skip = Button.create(
		gui,
		L10n.text("Text.35716d53aa28"),
		UDim2.new(1, -200, 0, 72),
		UDim2.fromOffset(168, 48),
		finish,
		true
	)
	skip.Name, skip.ZIndex = "SkipArrival", 15
	local nextCard = Button.create(
		panel,
		L10n.text("Text.ea58bb0bc6d4"),
		UDim2.new(1, -154, 1, -58),
		UDim2.fromOffset(140, 48),
		function()
			if os.clock() - lastAdvance >= 0.2 then
				lastAdvance = os.clock()
				advance = true
			end
		end,
		true
	)
	nextCard.Name = "NextArrival"
	story.Size = UDim2.new(1, -182, 1, -16)
	local function safePath(from: Vector3, to: Vector3): (Vector3, Vector3)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local excluded: { Instance } = {}
		for _, instance in { player.Character, train, demoCar } do
			if instance then
				table.insert(excluded, instance)
			end
		end
		params.FilterDescendantsInstances = excluded
		local overlap = OverlapParams.new()
		overlap.FilterType, overlap.FilterDescendantsInstances =
			Enum.RaycastFilterType.Exclude, excluded
		overlap.RespectCanCollide = true
		local directions = {
			Vector3.xAxis,
			-Vector3.xAxis,
			Vector3.yAxis,
			-Vector3.yAxis,
			Vector3.zAxis,
			-Vector3.zAxis,
		}
		for _ = 1, 20 do
			local clear = true
			if
				(to - from).Magnitude > 0.01 and workspace:Spherecast(from, 4, to - from, params)
			then
				clear = false
			end
			for step = 0, 8 do
				local point = from:Lerp(to, step / 8)
				if
					#workspace:GetPartBoundsInBox(CFrame.new(point), Vector3.new(8, 8, 8), overlap)
					> 0
				then
					clear = false
				end
				for _, direction in directions do
					if workspace:Raycast(point, direction * 4, params) then
						clear = false
						break
					end
				end
			end
			if clear then
				return from, to
			end
			from += Vector3.new(0, 16, 0)
			to += Vector3.new(0, 16, 0)
		end
		-- A high, stationary fallback cannot tunnel between unchecked endpoints.
		return from, from
	end
	local function cut(from: Vector3, to: Vector3, look: Vector3, duration: number): boolean
		if skipRequested or done or not camera then
			return false
		end
		hideNames()
		camera.CameraType = Enum.CameraType.Scriptable
		advance = false
		nextCard.Active = true
		nextCard.Text = L10n.text("Text.ea58bb0bc6d4")
		from, to = safePath(from, to)
		camera.CFrame = CFrame.lookAt(from, look)
		local tween = Tween:Create(
			camera,
			TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = CFrame.lookAt(to, look) }
		)
		table.insert(activeTweens, tween)
		tween:Play()
		local deadline = os.clock() + duration
		while not advance and os.clock() < deadline and not skipRequested and not done do
			task.wait()
		end
		tween:Cancel()
		return not skipRequested and not done
	end
	task.spawn(function()
		action = Replicated:WaitForChild("GameAction", 120) :: RemoteEvent?
		local state = Replicated:WaitForChild("GameState", 120) :: RemoteEvent?
		if not action or not state then
			line.Text = L10n.text("Text.161d289f494e")
			return
		end
		connection = state.OnClientEvent:Connect(function(value)
			snapshot = require(
				game:GetService("ReplicatedStorage").Shared.localization.SnapshotText
			).read(value)
			if value.CivicFlow and value.CivicFlow.ArrivalSeen then
				cleanup()
			elseif not value.Ready then
				line.Text = snapshot.Notice or L10n.text("Text.49fe2280d829")
			end
		end)
		while not done and not (snapshot and snapshot.CivicFlow) do
			action:FireServer("Ready")
			task.wait(1.5)
		end
		if done then
			return
		end
		if skipRequested then
			finish()
			return
		end
		local platform = snapshot.CivicFlow.Platform
		if Replicated:GetAttribute("HandBuiltMode") then
			if typeof(platform) == "Vector3" then
				backdrop.Visible, panel.Visible = false, true
				story.Text = L10n.text("PX.ArrivalFlight")
				local entrance = snapshot.CivicFlow.PassportEntry
				local away = if typeof(entrance) == "Vector3"
					then (platform - entrance) * Vector3.new(1, 0, 1)
					else Vector3.xAxis
				if away.Magnitude < 1 then
					away = Vector3.xAxis
				end
				away = away.Unit
				local lateral = Vector3.new(away.Z, 0, -away.X)
				cut(
					platform + away * 195 + lateral * 95 + Vector3.yAxis * 120,
					platform + away * 65 + lateral * 24 + Vector3.yAxis * 42,
					platform + Vector3.yAxis * 6,
					3.2
				)
				cut(
					platform + away * 65 + lateral * 24 + Vector3.yAxis * 42,
					platform + away * 11 + Vector3.yAxis * 9,
					platform + Vector3.yAxis * 2,
					1.45
				)
			end
			finish()
			return
		end
		backdrop.Visible = false
		panel.Visible = true
		story.Text = L10n.text("Text.a3b742b05856")
		local art = Replicated:WaitForChild("ArtVisuals", 30)
		local trainTemplate = art and art:FindFirstChild("ArrivalTrain")
		if not trainTemplate or not trainTemplate:IsA("Model") then
			line.Text = L10n.text("Text.9284641b63b1")
			return
		end
		train = trainTemplate:Clone()
		train.Name, train.Parent = "LocalArrivalTrain", workspace
		train.WorldPivot = CFrame.identity
		train:PivotTo(CFrame.new(-132, 1, 570))
		local motion = Instance.new("CFrameValue")
		motion.Value = CFrame.new(-132, 1, 570)
		motion.Parent = train
		local nextTrainAudio = 0
		local moved = motion.Changed:Connect(function(cf)
			if train and train.Parent then
				train:PivotTo(cf)
				-- The first camera cut and the saved audio settings can arrive after the train.
				local now = os.clock()
				if now >= nextTrainAudio then
					nextTrainAudio = now + 0.2
					Audio.loop(train, "TrainDistant", train, 0.85, 1)
				end
			end
		end)
		local travel = Tween:Create(
			motion,
			TweenInfo.new(5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Value = CFrame.new(-132, 1, 478) }
		)
		table.insert(activeTweens, travel)
		travel:Play()
		if
			not cut(
				Vector3.new(-104, 10, 478),
				Vector3.new(-109, 8, 468),
				Vector3.new(-132, 6, 496),
				5
			)
		then
			moved:Disconnect()
			return
		end
		moved:Disconnect()
		Audio.stop(train)
		story.Text = L10n.text("Text.32ad5f9ffc6c")
		local displays = workspace:FindFirstChild("SamaraDistrict")
		local room = displays and displays:FindFirstChild("DealerShowroom")
		local cars = room and room:FindFirstChild("Displays")
		local source = cars and cars:FindFirstChild("volna")
		if source and source:IsA("Model") then
			demoCar = source:Clone()
			demoCar.Name = "ArrivalDemoCar"
			demoCar:PivotTo(CFrame.new(30, 2, 250))
			demoCar.Parent = workspace
			for _, v in demoCar:GetDescendants() do
				if v:IsA("BasePart") then
					v.CanCollide = false
					v.CanQuery = false
				end
			end
			local headlight = Instance.new("Part")
			headlight.Name, headlight.Size, headlight.Transparency =
				"CinematicHeadlight", Vector3.one * 0.2, 1
			headlight.Anchored, headlight.CanCollide, headlight.CanQuery = true, false, false
			headlight.CFrame = demoCar:GetPivot() * CFrame.new(0, 2, -5)
			headlight.Parent = demoCar
			local lamp = Instance.new("SpotLight")
			lamp.Face = Enum.NormalId.Front
			lamp.Range = 60
			lamp.Brightness = 4
			lamp.Parent = headlight
			game.Lighting.ClockTime = 20
			local motion2 = Instance.new("CFrameValue")
			motion2.Value = demoCar:GetPivot()
			motion2.Parent = demoCar
			motion2.Changed:Connect(function(cf)
				if demoCar and demoCar.Parent then
					demoCar:PivotTo(cf)
				end
			end)
			local t = Tween:Create(motion2, TweenInfo.new(3.5), { Value = CFrame.new(30, 2, 220) })
			table.insert(activeTweens, t)
			t:Play()
		end
		if
			not cut(
				Vector3.new(10, 14, 210),
				Vector3.new(12, 12, 205),
				Vector3.new(30, 3, 230),
				3.5
			)
		then
			return
		end
		game.Lighting.ClockTime = savedClock
		story.Text = L10n.text("Text.1c936a4369a5")
		local mopedSource = Replicated:FindFirstChild("CinematicMoped")
		if mopedSource and mopedSource:IsA("Model") then
			demoMoped = mopedSource:Clone()
			demoMoped.Parent = workspace
			for _, p in demoMoped:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
					p.CanCollide = false
					p.CanQuery = false
				end
			end
			for _, row in
				{
					{ "Jacket", Vector3.new(1.6, 1.6, 0.8), Vector3.new(0, 2.1, 0) },
					{ "Head", Vector3.new(1.1, 1.2, 1), Vector3.new(0, 3.5, 0) },
					{ "Helmet", Vector3.new(1.2, 0.55, 1.1), Vector3.new(0, 4, 0) },
					{ "LeftLeg", Vector3.new(0.55, 0.6, 1.6), Vector3.new(-0.7, 1.1, -0.4) },
					{ "RightLeg", Vector3.new(0.55, 0.6, 1.6), Vector3.new(0.7, 1.1, -0.4) },
					{ "LeftArm", Vector3.new(0.45, 0.45, 1.4), Vector3.new(-0.8, 2.3, -0.8) },
					{ "RightArm", Vector3.new(0.45, 0.45, 1.4), Vector3.new(0.8, 2.3, -0.8) },
				}
			do
				local p = Instance.new("Part")
				p.Name, p.Size, p.CFrame = row[1], row[2], CFrame.new(row[3])
				p.Color = if row[1] == "Head"
					then Color3.fromRGB(235, 195, 157)
					else Theme.Colors.Accent
				p.Anchored, p.CanCollide, p.CanQuery = true, false, false
				p.Parent = demoMoped
			end
			local value = Instance.new("CFrameValue")
			value.Value = CFrame.new(-445, 2, 320)
			value.Parent = demoMoped
			value.Changed:Connect(function(cf)
				if demoMoped then
					demoMoped:PivotTo(cf)
				end
			end)
			demoMoped:PivotTo(value.Value)
			local ride =
				Tween:Create(value, TweenInfo.new(3.5), { Value = CFrame.new(-445, 2, 300) })
			table.insert(activeTweens, ride)
			ride:Play()
		end
		if
			not cut(
				Vector3.new(-458, 12, 292),
				Vector3.new(-455, 10, 290),
				Vector3.new(-445, 3, 305),
				3.5
			)
		then
			return
		end
		story.Text = L10n.text("Text.b0e283dbdcb2")
		if
			not cut(
				Vector3.new(-32, 10, 332),
				Vector3.new(-30, 8, 335),
				Vector3.new(-18, 3, 348),
				3
			)
		then
			return
		end
		story.Text = L10n.text("Text.bba15e468ae7")
		if
			not cut(Vector3.new(400, 14, 80), Vector3.new(405, 14, 85), Vector3.new(403, 3, 119), 2)
		then
			return
		end
		story.Text = L10n.text("Text.e50588621570")
		if
			not cut(
				platform + Vector3.new(-22, 12, -20),
				platform + Vector3.new(-10, 8, -12),
				platform + Vector3.new(0, 3, 0),
				2.5
			)
		then
			return
		end
		finish()
	end)
end
return Arrival
