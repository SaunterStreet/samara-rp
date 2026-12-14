--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Text = require(Replicated.Shared.localization.Text)
local Play = require(Replicated.Shared.world.FairPlay)
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local C, F = Theme.Colors, Theme.Fonts
local colors = {
	Color3.fromRGB(216, 119, 99),
	Color3.fromRGB(78, 166, 147),
	Color3.fromRGB(232, 177, 74),
	Color3.fromRGB(93, 160, 201),
	Color3.fromRGB(170, 123, 176),
}
local function label(id: string, args: any?): string
	return if args then Text.format("Fair." .. id, args) else Text.text("Fair." .. id)
end
local Client = {}
function Client.start()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local remote: RemoteEvent? = nil
	local event: RBXScriptConnection? = nil
	local anim: RBXScriptConnection? = nil
	local resize: RBXScriptConnection? = nil
	local gui: ScreenGui? = nil
	local packet: any = nil
	local version = 0
	local waiting = false
	local launchAt = 0
	local fromX = 0.5
	local function stopAnim()
		if anim then
			anim:Disconnect()
			anim = nil
		end
	end
	local function close(send: boolean)
		if send and remote and packet then
			remote:FireServer("Close", packet.Token)
		end
		version += 1
		packet, waiting, launchAt = nil, false, 0
		stopAnim()
		if resize then
			resize:Disconnect()
			resize = nil
		end
		if gui then
			gui:Destroy()
			gui = nil
		end
		pg:SetAttribute("FairGamesOpen", false)
	end
	local function attempt(choice: number?)
		if
			not remote
			or not packet
			or waiting
			or packet.Finished
			or workspace:GetServerTimeNow() < packet.Start
		then
			return
		end
		waiting = true
		launchAt = os.clock()
		fromX = Play.aim(workspace:GetServerTimeNow() - packet.Start)
		remote:FireServer(
			if packet.Claim then "Claim" else "Throw",
			packet.Token,
			packet.Turn,
			choice
		)
		local stamp = version
		task.delay(2, function()
			if version == stamp and packet and not packet.Finished then
				waiting = false
				launchAt = 0
			end
		end)
	end
	local render: () -> ()
	render = function()
		local r = packet
		if not r or not gui then
			return
		end
		stopAnim()
		gui:ClearAllChildren()
		local w = math.max(180, math.min(550, gui.AbsoluteSize.X - 12))
		local h = math.max(180, math.min(350, gui.AbsoluteSize.Y - 8))
		local shade = E.frame(gui, "Backdrop", UDim2.new(), UDim2.fromScale(1, 1), C.Ink)
		shade.Active, shade.BackgroundTransparency = true, 0.5
		local card = E.frame(
			shade,
			"Booth",
			UDim2.new(0.5, -w / 2, 0.5, -h / 2),
			UDim2.fromOffset(w, h),
			C.Surface
		)
		E.corner(card, 13)
		E.label(card, label(r.Kind), 14, 3, w - 119, 45, 21, C.Ink, F.Heading)
		local leave = Button.create(
			card,
			label("Close"),
			UDim2.fromOffset(w - 99, 2),
			UDim2.fromOffset(91, 48),
			function()
				close(true)
			end,
			true
		)
		leave.Name, leave.TextSize = "LeaveFairGame", 15
		local counter = label(
			"Score",
			{ hits = r.Hits, goal = Play.needed, turn = r.Turn, total = Play.attempts }
		)
		if r.Message == "Hit" or r.Message == "Miss" then
			counter = label(r.Message) .. " · " .. counter
		end
		local score = E.label(card, counter, 14, 52, w - 28, 23, 15, C.Ink, F.Strong)
		score.Name = "Score"
		if r.Finished or r.Claim then
			local caption = if r.Message == "Won"
				then label("Won", { money = Text.money(r.Reward) })
				else label(r.Message)
			E.label(card, caption, 14, 78, w - 28, math.max(54, h - 140), 19, C.Ink, F.Heading)
			if r.Claim and not r.Finished then
				local take = Button.create(
					card,
					label("Claim"),
					UDim2.new(0, 12, 1, -55),
					UDim2.new(1, -24, 0, 48),
					function()
						attempt(nil)
					end
				)
				take.Name = "ClaimFairPrize"
			end
			return
		end
		local ring = r.Kind == "Rings"
		local hint = label(if ring then "RingHelp" else "BalloonHelp")
		E.label(card, hint, 14, 75, w - 28, 26, 15, C.Muted, F.Body)
		local bottom = if ring then 56 else 5
		local boardH = math.max(65, h - 124 - bottom)
		local board = E.frame(
			card,
			"Playfield",
			UDim2.fromOffset(10, 104),
			UDim2.fromOffset(w - 20, boardH),
			Color3.fromRGB(45, 85, 80)
		)
		E.corner(board, 9)
		local foot = if r.Practice
			then label("PracticeHint")
			else label("Prize", { goal = Play.needed, money = Text.money(r.Reward) })
		E.label(card, foot, 12, 105 + boardH, w - 24, 21, 14, C.Muted, F.Body)
		if ring then
			local rail = E.frame(
				board,
				"AimRail",
				UDim2.fromScale(0.04, 0.25),
				UDim2.fromScale(0.92, 0.035),
				Color3.fromRGB(119, 158, 141)
			)
			E.corner(rail, 2)
			for i = 1, 3 do
				local post = E.frame(
					board,
					"Peg" .. i,
					UDim2.fromScale(Play.peg(i), 0.48),
					UDim2.fromScale(0.028, 0.39),
					if i == r.Target then C.Sun else colors[1]
				)
				post.AnchorPoint = Vector2.new(0.5, 0)
				E.corner(post, 4)
				if i == r.Target then
					E.stroke(post, Color3.new(1, 1, 1), 2)
				end
			end
			local band =
				E.frame(board, "Ring", UDim2.fromScale(0.07, 0.25), UDim2.fromOffset(34, 14))
			band.AnchorPoint = Vector2.new(0.5, 0.5)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(1, 0)
			round.Parent = band
			E.stroke(band, Color3.fromRGB(255, 224, 135), 3)
			local throw = Button.create(
				card,
				label("Throw"),
				UDim2.new(0, 10, 1, -52),
				UDim2.new(1, -20, 0, 48),
				function()
					attempt(nil)
				end
			)
			throw.Name = "TossRing"
			anim = Run.RenderStepped:Connect(function()
				local t = workspace:GetServerTimeNow() - r.Start
				local x, y = Play.aim(t), 0.25
				if waiting and launchAt > 0 then
					local progress = math.clamp((os.clock() - launchAt) / 0.32, 0, 1)
					x = fromX
					y = 0.25 + 0.48 * progress - 0.19 * math.sin(math.pi * progress)
				end
				band.Position = UDim2.fromScale(x, y)
			end)
		else
			local width = (w - 20) / 5
			for i = 1, 5 do
				local dx = width * (i - 0.5)
				local cy = boardH * (if i % 2 == 0 then 0.6 else 0.42)
				cy = math.clamp(cy, 25, math.max(25, boardH - 25))
				local rope = E.frame(
					board,
					"String",
					UDim2.fromOffset(dx, cy + 8),
					UDim2.fromOffset(1, math.max(8, boardH - cy - 10)),
					Color3.fromRGB(189, 196, 161)
				)
				rope.AnchorPoint = Vector2.new(0.5, 0)
				local b = Instance.new("TextButton")
				b.Name = "Balloon" .. i
				b.Size = UDim2.fromOffset(
					math.max(48, math.min(62, width - 4)),
					math.min(66, boardH - 3)
				)
				b.AnchorPoint = Vector2.new(0.5, 0.5)
				b.Position = UDim2.fromOffset(dx, cy)
				b.Text, b.TextSize, b.FontFace, b.TextColor3 =
					if i == r.Target then "◎" else "", 24, F.Strong, C.Ink
				b.BackgroundColor3, b.BorderSizePixel, b.Parent = colors[i], 0, board
				local curve = Instance.new("UICorner")
				curve.CornerRadius = UDim.new(1, 0)
				curve.Parent = b
				if i == r.Target then
					E.stroke(b, Color3.new(1, 1, 1), 3)
				end
				b.Activated:Connect(function()
					if not waiting and workspace:GetServerTimeNow() >= r.Start then
						attempt(i)
						b.Visible = false
					end
				end)
			end
		end
	end
	local function accept(nextPacket: any)
		if
			type(nextPacket) ~= "table"
			or (
				not nextPacket.Opened
				and (not gui or not packet or packet.Token ~= nextPacket.Token)
			)
		then
			return
		end
		if not gui then
			gui = Instance.new("ScreenGui")
			local screen = gui :: ScreenGui
			screen.Name, screen.DisplayOrder, screen.ResetOnSpawn, screen.ScreenInsets =
				"FairGames", 2121, false, Enum.ScreenInsets.CoreUISafeInsets
			screen:SetAttribute("LocalizationVerbatim", true)
			screen.Parent = pg
			pg:SetAttribute("FairGamesOpen", true)
			resize = screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(render)
		end
		version += 1
		local stamp = version
		local delay = if waiting and launchAt > 0
			then math.max(0, 0.32 - (os.clock() - launchAt))
			else 0
		local function draw()
			if stamp ~= version or not gui then
				return
			end
			packet, waiting, launchAt = nextPacket, false, 0
			render()
		end
		if delay > 0 then
			task.delay(delay, draw)
		else
			draw()
		end
	end
	local function bind(object: Instance)
		if object.Name ~= "FairGamesCommand" or not object:IsA("RemoteEvent") then
			return
		end
		if event then
			event:Disconnect()
		end
		remote = object
		event = object.OnClientEvent:Connect(accept)
	end
	local added = Replicated.ChildAdded:Connect(bind)
	local existing = Replicated:FindFirstChild("FairGamesCommand")
	if existing then
		bind(existing)
	end
	local off = Text.changed(function()
		if gui then
			render()
		end
	end)
	return function()
		close(false)
		added:Disconnect()
		if event then
			event:Disconnect()
		end
		off()
	end
end
return Client
