--!strict
local Collection = game:GetService("CollectionService")
local Replicated = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Calendar = require(Replicated.Shared.world.WeekendCalendar)
local News = require(script.Parent.Parent.game.CityNews)
local Text = require(Replicated.Shared.localization.Text)
local UI = script.Parent.Parent.ui
local E, Theme = require(UI.Elements), require(UI.Theme)
local Boards = {}
function Boards.start(): () -> ()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local labels: { [BasePart]: { TextLabel } } = {}
	local cached = ""
	local function show(p: Instance)
		if not p:IsA("BasePart") or labels[p] then
			return
		end
		local faces = {}
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Name, gui.Face, gui.Adornee, gui.CanvasSize, gui.LightInfluence, gui.Parent =
				"EventsSchedule", face, p, Vector2.new(640, 270), 0, pg
			local base = E.frame(gui, "Board", UDim2.new(), UDim2.fromScale(1, 1), Theme.Colors.HUD)
			local label =
				E.label(base, cached, 18, 6, 604, 258, 24, Theme.Colors.HUDText, Theme.Fonts.Strong)
			table.insert(faces, label)
		end
		labels[p] = faces
	end
	local function hide(p: Instance)
		for _, l in labels[p :: BasePart] or {} do
			local gui = l:FindFirstAncestorOfClass("SurfaceGui")
			if gui then
				gui:Destroy()
			end
		end
		labels[p :: BasePart] = nil
	end
	local toastGui = Instance.new("ScreenGui")
	toastGui.Name, toastGui.DisplayOrder, toastGui.ResetOnSpawn, toastGui.Parent =
		"EventsNotices", 102, false, pg
	local alive = true
	local announced = ""
	local playWindow: Frame? = nil
	local function closeGame()
		if playWindow then
			playWindow:Destroy()
			playWindow = nil
		end
		pg:SetAttribute("FairBasketOpen", false)
	end
	local remoteLink: RBXScriptConnection? = nil
	local function listen(remote: Instance)
		if remote.Name ~= "FairBasket" or not remote:IsA("RemoteEvent") then
			return
		end
		if remoteLink then
			remoteLink:Disconnect()
		end
		remoteLink = remote.OnClientEvent:Connect(function(token, index)
			closeGame()
			local viewport = toastGui.AbsoluteSize
			local width = math.min(360, viewport.X - 16)
			local card, overlay =
				require(UI.Modal).create(toastGui, Vector2.new(width, 178), closeGame)
			playWindow = overlay
			pg:SetAttribute("FairBasketOpen", true)
			E.label(
				card,
				Text.format("PX.CountProduce", { count = index }),
				14,
				4,
				width - 88,
				81,
				17,
				Theme.Colors.Ink,
				Theme.Fonts.Strong
			)
			local cell = math.floor((width - 34) / 4)
			for n = 2, 5 do
				local option = require(UI.Button).create(
					card,
					tostring(n),
					UDim2.fromOffset(12 + (n - 2) * (cell + 3), 98),
					UDim2.fromOffset(cell, 58),
					function()
						closeGame()
						remote:FireServer(token, n)
					end,
					true
				)
				option.Name = "BasketCount" .. n
			end
		end)
	end
	local basket = Replicated:FindFirstChild("FairBasket")
	if basket then
		listen(basket)
	end
	local newRemote = Replicated.ChildAdded:Connect(listen)
	local function draw()
		local now = Calendar.now()
		local event, phase = Calendar.state(now)
		local title = Text.text("PX." .. event.id)
		local t = Text.localDate(event.start, true)
		cached = Text.text("PX.Events")
			.. "\n"
			.. t
			.. " · "
			.. title
			.. "\n"
			.. Text.text("PX." .. event.id .. "Help")
		if phase == "Soon" or phase == "Active" then
			local k = if phase == "Soon" then "PX.EventSoon" else "PX.EventNow"
			local notice = Text.format(
				k,
				{ event = title, minutes = math.max(1, math.ceil((event.start - now) / 60)) }
			)
			cached = notice .. "\n" .. t .. "\n" .. Text.text("PX." .. event.id .. "Help")
			if phase == "Soon" and announced ~= tostring(event.start) then
				announced = tostring(event.start)
				require(UI.Toast).create(toastGui, notice, 8)
			end
		end
		local edition = News.current()
		if edition then
			cached = News.details(edition) .. "\n\n" .. cached
		end
		for _, group in labels do
			for _, l in group do
				l.Text = cached
			end
		end
	end
	draw()
	for _, p in Collection:GetTagged("SamaraEventBoard") do
		show(p)
	end
	local add = Collection:GetInstanceAddedSignal("SamaraEventBoard"):Connect(show)
	local remove = Collection:GetInstanceRemovedSignal("SamaraEventBoard"):Connect(hide)
	local locale = Text.changed(draw)
	task.spawn(function()
		while alive do
			task.wait(5)
			if alive then
				draw()
			end
		end
	end)
	return function()
		alive = false
		newRemote:Disconnect()
		if remoteLink then
			remoteLink:Disconnect()
		end
		closeGame()
		locale()
		add:Disconnect()
		remove:Disconnect()
		for p in labels do
			hide(p)
		end
		toastGui:Destroy()
	end
end
return Boards
