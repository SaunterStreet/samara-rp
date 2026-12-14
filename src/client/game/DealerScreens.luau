--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Input = game:GetService("UserInputService")
local Run = game:GetService("RunService")
local UI = script.Parent.Parent.ui
local ModalState = require(UI.ModalState)
local Audio = require(script.Parent.Parent.audio.AudioController)
local E, Button, Card, Icon, Theme =
	require(UI.Elements), require(UI.Button), require(UI.Card), require(UI.Icon), require(UI.Theme)
local Screens = {}
local PanelScroll = require(script.Parent.Parent.ui.PanelScroll)
local money = L10n.money
function Screens.create(player: Player, request: any, close: any): any
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn = "DealerUI", 46, false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	local overlay = E.frame(
		gui,
		"DealerOverlay",
		UDim2.fromScale(0, 0),
		UDim2.fromScale(1, 1),
		Theme.Colors.Scrim
	)
	overlay.BackgroundTransparency, overlay.Visible, overlay.Active = 0.32, false, true
	local progress = Card.create(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(340, 208))
	progress.AnchorPoint, progress.Visible = Vector2.new(0.5, 0.5), false
	progress.Name = "RefuelProgress"
	Icon.create(progress, "Fuel", 16, 16, 40)
	local progressTitle = E.label(
		progress,
		L10n.text("Text.b614ba4663dd"),
		66,
		12,
		250,
		44,
		21,
		Theme.Colors.Ink,
		Theme.Fonts.Heading
	)
	local progressDetail = E.label(progress, "", 20, 64, 300, 32, 17, Theme.Colors.Muted)
	local bar = E.frame(
		progress,
		"Track",
		UDim2.fromOffset(20, 108),
		UDim2.fromOffset(300, 10),
		Theme.Colors.AccentSoft
	)
	E.corner(bar, 5)
	local fill =
		E.frame(bar, "Fill", UDim2.fromScale(0, 0), UDim2.fromScale(0, 1), Theme.Colors.Accent)
	E.corner(fill, 5)
	local cancel = Button.create(
		progress,
		L10n.text("Text.7c47f7292ba4"),
		UDim2.fromOffset(20, 140),
		UDim2.fromOffset(300, 48),
		function()
			request("RefuelCancel")
		end,
		true
	)
	cancel.Name = "CancelRefuel"
	local resident = Card.create(gui, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(460, 310))
	resident.Name, resident.AnchorPoint, resident.Visible = "Resident", Vector2.new(0.5, 0.5), false
	Icon.create(resident, "Trophy", 24, 20, 64)
	E.label(
		resident,
		L10n.text("Text.ab40f089f72e"),
		100,
		18,
		330,
		64,
		28,
		Theme.Colors.Ink,
		Theme.Fonts.Heading
	)
	E.label(resident, L10n.text("Text.ba3d18acd80d"), 24, 88, 412, 54, 18, Theme.Colors.Ink)
	E.pill(
		resident,
		L10n.text("Text.85b5230fc37d"),
		24,
		151,
		412,
		Theme.Colors.AccentEdge,
		Theme.Colors.AccentSoft
	)
	E.pill(
		resident,
		L10n.text("Text.e655d0f835b1"),
		24,
		190,
		412,
		Theme.Colors.Muted,
		Theme.Colors.Disabled
	)
	local mode: string? = nil
	local state: any = nil
	local camera: Camera? = nil
	local preview: Model? = nil
	local viewport: ViewportFrame? = nil
	local cabinFrame: CFrame? = nil
	local cabinControl: TextButton? = nil
	local yaw, pitch, inside = 0.65, 0.25, false
	local dragging: InputObject? = nil
	local dragLast: Vector2? = nil
	local localResidentAck = false
	local connections: { RBXScriptConnection } = {}
	local stopTest = Button.create(
		gui,
		L10n.text("Text.b2c2d9c66e7c"),
		UDim2.new(0.5, -130, 1, -124),
		UDim2.fromOffset(260, 48),
		function()
			request("TestDriveStop")
		end,
		true
	)
	stopTest.Name, stopTest.Visible = "StopTestDrive", false
	local function blocked()
		player.PlayerGui:SetAttribute(
			"DealerOverlay",
			overlay.Visible or progress.Visible or resident.Visible
		)
	end
	local continue = Button.create(
		resident,
		L10n.text("Text.a42aee58d60a"),
		UDim2.fromOffset(24, 242),
		UDim2.fromOffset(412, 48),
		function()
			localResidentAck = true
			resident.Visible = false
			request("AckResident")
			blocked()
		end
	)
	continue.Name = "ResidentContinue"
	local function clearPreview()
		if preview then
			preview:Destroy()
		end
		preview = nil
		camera = nil
		cabinFrame, cabinControl = nil, nil
		viewport = nil
		dragging = nil
		dragLast = nil
	end
	local function source(id: string): Model?
		local district = workspace:FindFirstChild("SamaraDistrict")
		local interiors = workspace:FindFirstChild("Interiors")
		local room = if workspace:FindFirstChild("City")
			then interiors and interiors:FindFirstChild("Dealer")
			else district and district:FindFirstChild("DealerShowroom")
		local displays = room and room:FindFirstChild("Displays")
		local model = displays and displays:FindFirstChild(id)
		return if model and model:IsA("Model") then model else nil
	end
	local function driverView(model: Model): CFrame?
		local steering = model:FindFirstChild("Cabin_Steering", true)
		local cushion: BasePart? = nil
		if steering and steering:IsA("BasePart") then
			local nearest = math.huge
			for _, part in model:GetDescendants() do
				if part.Name == "Cabin_Cushion" and part:IsA("BasePart") then
					local distance = (steering.Position - part.Position).Magnitude
					if distance < nearest then
						nearest, cushion = distance, part
					end
				end
			end
			if cushion then
				local ahead = (steering.Position - cushion.Position) * Vector3.new(1, 0, 1)
				if ahead.Magnitude > 0.1 then
					local direction = ahead.Unit
					local eye = cushion.Position + Vector3.yAxis * 1.65 - direction * 0.25
					return CFrame.lookAt(eye, eye + direction * 8 - Vector3.yAxis * 1.45)
				end
			end
		end
		local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
		if seat then
			return seat.CFrame * CFrame.new(0, 1.65 + seat.Size.Y / 2, 0.1)
		end
		local proxy = model:FindFirstChild("DisplayBodyProxy", true)
		return if proxy and proxy:IsA("BasePart")
			then proxy.CFrame * CFrame.new(-1.25, 1.8, 0.6)
			else nil
	end
	local function showCabin(value: boolean)
		if value == inside or (value and not cabinFrame) then
			return
		end
		inside = value
		local car = state and state.DealerCard and source(state.DealerCard.Id)
		if car and preview then
			Audio.play(if value then "DoorOpen" else "DoorClose", car, 0.7)
		end
	end
	local function repaint()
		if not preview or not state or not state.DealerCard then
			return
		end
		local texture = state.DealerCard.ColorTextures[state.CarColor or 1]
		for _, p in preview:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("CreatorPaint") then
				p.Color = state.DealerCard.Colors[state.CarColor or 1]
			elseif p:IsA("MeshPart") and p:GetAttribute("TintGroup") == "VehiclePaint" then
				p.TextureID = texture
				p.Color = Color3.new(1, 1, 1)
			end
		end
	end
	local function cloneCar()
		if not viewport or not state or not state.DealerCard then
			return
		end
		local model = source(state.DealerCard.Id)
		if not model then
			return
		end
		preview = model:Clone()
		preview:PivotTo(CFrame.new())
		cabinFrame = driverView(preview)
		if cabinControl then
			cabinControl.Visible = cabinFrame ~= nil
		end
		local world = Instance.new("WorldModel")
		world.Parent = viewport
		preview.Parent = world
		for _, v in preview:GetDescendants() do
			if v:IsA("BasePart") then
				v.Anchored, v.CanCollide, v.CanTouch, v.CanQuery = true, false, false, false
			end
		end
		camera = Instance.new("Camera")
		camera.FieldOfView = 45
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		repaint()
	end
	local function layoutCard(): (Frame, number, number, boolean)
		clearPreview()
		for _, v in overlay:GetChildren() do
			v:Destroy()
		end
		local width, height = gui.AbsoluteSize.X, gui.AbsoluteSize.Y
		local touch = Input.TouchEnabled or gui.AbsoluteSize.Y < 520
		local factor = if touch then 1 else math.clamp(math.min(width / 1280, height / 720), 1, 1.5)
		local w, h = math.min(940, width / factor - 24), math.min(480, height / factor - 20)
		local card = Card.create(overlay, UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(w, h))
		card.Name, card.AnchorPoint = "CarCard", Vector2.new(0.5, 0.5)
		local sc = Instance.new("UIScale")
		sc.Scale, sc.Parent = factor, card
		local b = Button.create(
			card,
			"×",
			UDim2.new(1, -58, 0, 8),
			UDim2.fromOffset(48, 48),
			function()
				mode = nil
				overlay.Visible = false
				clearPreview()
				blocked()
				close()
			end,
			true
		)
		b.Name = "CloseDealer"
		return card, w, h, touch
	end
	local function render()
		if not state or not mode or gui.AbsoluteSize.Y < 170 then
			return
		end
		local card, w, h, touch = layoutCard()
		overlay.Visible = true
		blocked()
		if mode == "Fuel" then
			local offer = state.FuelOffer
			local compact = h < 300
			local header = if compact then 56 else 70
			local contentHeight = math.max(h - header, if compact then 190 else 220)
			local body = PanelScroll.body(card, header, w, h - header, contentHeight)
			Icon.create(card, "Fuel", 24, if compact then 8 else 20, 48)
			E.label(
				card,
				L10n.text("Text.702a11159e50"),
				84,
				if compact then 6 else 16,
				w - 160,
				if compact then 44 else 52,
				if compact then 23 else 27,
				Theme.Colors.Ink,
				Theme.Fonts.Heading
			)
			E.label(
				body,
				if offer
					then L10n.format("Text.6b1d766be00f", {
						model = offer.Name,
						amount = L10n.number(offer.Fuel, 2),
						capacity = L10n.number(offer.Capacity, 0),
					})
					else L10n.text("Text.e90ac3c2ee9d"),
				24,
				if compact then 0 else 6,
				w - 48,
				if compact then 32 else 40,
				19,
				Theme.Colors.Ink,
				Theme.Fonts.Strong
			)
			E.label(
				body,
				if offer and offer.Coupon
					then L10n.text("Text.7aaab49cc187")
					else money(state.FuelPrice) .. L10n.text("Text.970a16bab572"),
				24,
				if compact then 33 else 50,
				w - 48,
				32,
				17,
				Theme.Colors.AccentEdge
			)
			local bw = (w - 64) / 3
			for i, litres in { 5, 10, 20 } do
				local b = Button.create(
					body,
					tostring(litres) .. L10n.text("Text.f466c83f5197"),
					UDim2.fromOffset(24 + (i - 1) * (bw + 8), contentHeight - 112),
					UDim2.fromOffset(bw, 48),
					function()
						request("RefuelStart", tostring(litres))
					end,
					true
				)
				b.Name = "Fuel" .. litres
			end
			local b = Button.create(
				body,
				if offer and offer.Coupon
					then L10n.text("Text.8846d9e07130")
					else L10n.text("Text.70d7f884a29d"),
				UDim2.fromOffset(24, contentHeight - 56),
				UDim2.fromOffset(w - 48, 48),
				function()
					request("RefuelStart", "Full")
				end
			)
			b.Name = "FuelFull"
			return
		end
		local row = state.DealerCard
		if not row then
			return
		end
		local shell = card
		local narrow = w < 475
		local shellHeight = h
		local shortLandscape = not narrow and h < 310
		if narrow then
			h = 630
			card = PanelScroll.body(shell, 60, w, shellHeight - 64, h)
		end
		local left = if narrow then w - 16 else math.floor(w * (if touch then 0.34 else 0.46))
		local x = if narrow then 16 else left + 32
		local cw = w - x - 20
		local details, dx = card, x
		-- Keep the purchase and test-drive actions reachable while the specs and
		-- colour choices scroll on a short landscape phone.
		if shortLandscape then
			details = PanelScroll.body(card, 0, cw, h - 68, 294)
			local scroll = details.Parent :: ScrollingFrame
			scroll.Position = UDim2.fromOffset(x, 0)
			dx, cw = 0, cw - 7
			shell.CloseDealer.ZIndex = 4
		end
		viewport = Instance.new("ViewportFrame")
		viewport.Name, viewport.Size, viewport.Position =
			"CarView",
			UDim2.fromOffset(
				left - 20,
				if narrow then 148 elseif shortLandscape then h - 154 else h - 132
			),
			UDim2.fromOffset(16, if narrow then 4 else 16)
		viewport.BackgroundColor3, viewport.BorderSizePixel = Theme.Colors.Canvas, 0
		viewport.Ambient, viewport.LightColor =
			Color3.fromRGB(205, 215, 230), Color3.fromRGB(255, 247, 223)
		viewport.LightDirection, viewport.Parent = Vector3.new(-1, -1, -0.7), card
		E.corner(viewport, Theme.Radius.Card)
		cloneCar()
		viewport.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				dragging = input
				dragLast = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
		local viewW = left - 20
		local b1 = Button.create(
			card,
			L10n.text("Text.0710ff65819c"),
			UDim2.fromOffset(16, if narrow then 198 else h - 68),
			UDim2.fromOffset((viewW - 8) / 2, 48),
			function()
				showCabin(false)
			end,
			true
		)
		b1.Name = "ViewExterior"
		local b2 = Button.create(
			card,
			L10n.text("Text.24e6f00005ee"),
			UDim2.fromOffset(20 + viewW / 2, if narrow then 198 else h - 68),
			UDim2.fromOffset((viewW - 8) / 2, 48),
			function()
				showCabin(true)
			end,
			true
		)
		b2.Name, b2.Visible = "ViewInterior", cabinFrame ~= nil
		cabinControl = b2
		E.label(
			card,
			L10n.text("Text.7092b6a3e64f")
				.. row.GameSpeedLimitKmh
				.. L10n.text("Text.9f8dd84c1c6f"),
			20,
			if narrow then 160 elseif shortLandscape then h - 130 else h - 108,
			viewW - 8,
			if shortLandscape then 60 else 38,
			12,
			Theme.Colors.Muted
		)
		E.label(
			details,
			row.Name,
			dx,
			if narrow then 254 else 12,
			if narrow then cw else cw - 54,
			36,
			if touch then 24 else 30,
			Theme.Colors.Ink,
			Theme.Fonts.Heading
		)
		E.label(details, row.Class, dx, if narrow then 290 else 46, cw, 22, 14, Theme.Colors.Muted)
		E.label(
			details,
			money(row.Price),
			dx,
			if narrow then 316 else 66,
			cw,
			32,
			26,
			Theme.Colors.AccentEdge,
			Theme.Fonts.Numbers
		)
		local stackedStats = narrow or shortLandscape
		local tileH = if stackedStats then 60 elseif touch then 40 else 62
		local tileY = if narrow then 358 elseif touch then 100 else 118
		local values = {
			{
				"Speed",
				L10n.text("Text.222079706f63"),
				row.TopSpeedKmh .. L10n.text("Text.ea49235b0aa1"),
			},
			{
				"Bolt",
				L10n.format("Text.9d23cfcf938e", { speed = row.AccelTargetKmh }),
				L10n.format("Text.0c327c4fa17d", { seconds = L10n.number(row.AccelSeconds, 1) }),
			},
			{ "Seat", L10n.text("Text.88c42fc0b0ec"), L10n.number(row.Seats) },
			{
				"Fuel",
				L10n.text("Text.a3140a45c029"),
				L10n.number(row.LitresPer100Km) .. L10n.text("Text.972a83f1515a"),
			},
		}
		for i, v in values do
			local col = (i - 1) % 2
			local line = math.floor((i - 1) / 2)
			local tw = (cw - 8) / 2
			local tile = E.frame(
				details,
				"Stat" .. i,
				UDim2.fromOffset(dx + col * (tw + 8), tileY + line * (tileH + 4)),
				UDim2.fromOffset(tw, tileH),
				Theme.Colors.AccentSoft
			)
			E.corner(tile, 12)
			local valueTop = if stackedStats then 32 else 18
			Icon.create(tile, v[1], 6, if stackedStats then valueTop else (tileH - 24) / 2, 24)
			local captionX = if stackedStats then 6 else 36
			E.label(
				tile,
				v[2],
				captionX,
				1,
				tw - captionX - 4,
				valueTop,
				14,
				Theme.Colors.Muted,
				Theme.Fonts.Strong
			)
			E.label(
				tile,
				v[3],
				36,
				valueTop,
				tw - 40,
				tileH - valueTop,
				if touch then 14 else 18,
				Theme.Colors.Ink,
				Theme.Fonts.Strong
			)
		end
		local colorY = if narrow
			then 492
			elseif shortLandscape then 232
			elseif touch then 194
			else 270
		local swatches = Instance.new("ScrollingFrame")
		swatches.Name, swatches.Position, swatches.Size =
			"PaintSwatches", UDim2.fromOffset(dx, colorY), UDim2.fromOffset(cw, 54)
		swatches.BackgroundTransparency, swatches.BorderSizePixel, swatches.ScrollBarThickness =
			1, 0, 4
		swatches.ScrollingDirection, swatches.CanvasSize =
			Enum.ScrollingDirection.X, UDim2.fromOffset(#row.Colors * 54, 0)
		if (state.CarColor or 1) * 54 > cw then
			swatches.CanvasPosition = Vector2.new((state.CarColor or 1) * 54 - cw, 0)
		end
		swatches.Parent = details
		for i, color in row.Colors do
			local b = Button.create(
				swatches,
				"",
				UDim2.fromOffset((i - 1) * 54, 0),
				UDim2.fromOffset(48, 48),
				function()
					request("SelectCarColor", tostring(i))
				end,
				true
			)
			b.Name, b.BackgroundColor3 = "CarColor" .. i, color
			for _, n in { "Face", "Depth" } do
				local c = b[n]:FindFirstChildOfClass("UICorner")
				if c then
					c.CornerRadius = UDim.new(1, 0)
				end
			end
			if i == (state.CarColor or 1) then
				Icon.create(
					b.Face,
					"Check",
					13,
					13,
					22,
					if color.R + color.G + color.B > 1.8
						then Theme.Colors.Ink
						else Theme.Colors.Surface
				)
			end
		end
		local bw = (cw - 8) / 2
		local test = Button.create(
			card,
			L10n.text("Text.f71d0426be3b"),
			UDim2.fromOffset(x, h - 60),
			UDim2.fromOffset(bw, 48),
			function()
				request("TestDriveStart")
			end,
			true
		)
		test.Name = "StartTestDrive"
		local buy = Button.create(
			card,
			if row.Owned then L10n.text("Text.7c3c7573fe32") else L10n.text("Text.f647805b78de"),
			UDim2.fromOffset(x + bw + 8, h - 60),
			UDim2.fromOffset(bw, 48),
			function()
				request(if row.Owned then "SpawnPersonal" else "QuotePurchase", row.Id)
			end
		)
		buy.Name = "BuyVehicle"
		local quote = state.PurchaseConfirm
		if quote then
			for _, child in shell:GetChildren() do
				if child:IsA("GuiObject") and child.Name ~= "CloseDealer" then
					child.Visible = false
				end
			end
			local confirm = Card.create(
				shell,
				UDim2.fromScale(0.5, 0.5),
				UDim2.fromOffset(math.min(420, w - 40), 200)
			)
			confirm.Name, confirm.AnchorPoint = "PurchaseConfirmation", Vector2.new(0.5, 0.5)
			local qw = confirm.Size.X.Offset
			E.label(
				confirm,
				L10n.text("Text.99f334da478d")
					.. quote.Name
					.. L10n.text("Text.3ee7af593322")
					.. money(quote.Price)
					.. "?",
				20,
				16,
				qw - 40,
				72,
				23,
				Theme.Colors.Ink,
				Theme.Fonts.Heading
			)
			local b = Button.create(
				confirm,
				L10n.text("Text.0f7451c3f0cb"),
				UDim2.fromOffset(20, 104),
				UDim2.fromOffset(qw - 40, 52),
				function()
					request("ConfirmPurchase", quote.Token)
				end
			)
			b.Name = "ConfirmPurchase"
			E.label(
				confirm,
				L10n.text("Text.96663f91764f"),
				20,
				160,
				qw - 40,
				24,
				14,
				Theme.Colors.Muted
			)
		end
	end
	local api = {}
	function api.update(snapshot: any)
		state = snapshot
		progress.Visible = snapshot.Refuel ~= nil
		if snapshot.Refuel then
			fill.Size = UDim2.fromScale(snapshot.Refuel.Progress, 1)
			progressTitle.Text = if snapshot.Refuel.Pending
				then L10n.text("Text.66bcd46164de")
				else L10n.text("Text.b614ba4663dd")
			progressDetail.Text = L10n.format("Text.6f838a5982b5", {
				amount = L10n.number(snapshot.Refuel.Amount, 2),
				price = if snapshot.Refuel.Price == 0
					then L10n.text("Text.f52b8d5f44b7")
					else money(snapshot.Refuel.Price),
			})
			cancel.Visible = not snapshot.Refuel.Pending
		end
		blocked()
	end
	function api.render(which: string, snapshot: any)
		mode = which
		state = snapshot
		render()
	end
	function api.close()
		mode = nil
		overlay.Visible = false
		clearPreview()
		blocked()
	end
	local elapsed = 0
	table.insert(
		connections,
		Run.RenderStepped:Connect(function(dt)
			elapsed += dt
			if camera and preview and viewport then
				local center, size = preview:GetBoundingBox()
				if inside and cabinFrame then
					camera.CFrame = cabinFrame
				else
					local radius = math.max(size.X, size.Z) * 1.55
					local target = center.Position + Vector3.new(0, 0.4, 0)
					local offset = Vector3.new(
						math.sin(yaw) * math.cos(pitch),
						math.sin(pitch) + 0.15,
						math.cos(yaw) * math.cos(pitch)
					) * radius
					camera.CFrame = CFrame.lookAt(target + offset, target)
				end
			elseif viewport and elapsed > 0.5 then
				elapsed = 0
				cloneCar()
			end
			if state then
				stopTest.Visible = state.TestDrive ~= nil
					and not ModalState.blocked(player.PlayerGui)
				resident.Visible = state.ResidentPending == true
					and #(state.QuestRewards or {}) == 0
					and not localResidentAck
					and not overlay.Visible
					and not progress.Visible
					and not player.PlayerGui:GetAttribute("HUDOverlay")
					and not player.PlayerGui:GetAttribute("CivicOverlay")
					and not player.PlayerGui:GetAttribute("ArrivalActive")
				local w = math.min(460, gui.AbsoluteSize.X - 24)
				resident.Size = UDim2.fromOffset(w, 310)
				if w < 460 then
					local sc = resident:FindFirstChildOfClass("UIScale")
					if not sc then
						sc = Instance.new("UIScale")
						sc.Parent = resident
					end
					sc.Scale = math.min(w / 460, (gui.AbsoluteSize.Y - 12) / 310)
					resident.Size = UDim2.fromOffset(460, 310)
				end
			end
			blocked()
		end)
	)
	table.insert(
		connections,
		Input.InputChanged:Connect(function(input)
			if not dragging or not dragLast or inside then
				return
			end
			if input == dragging or input.UserInputType == Enum.UserInputType.MouseMovement then
				local pos = Vector2.new(input.Position.X, input.Position.Y)
				local delta = pos - dragLast
				dragLast = pos
				yaw += delta.X * 0.01
				pitch = math.clamp(pitch + delta.Y * 0.005, -0.05, 0.65)
			end
		end)
	)
	table.insert(
		connections,
		Input.InputEnded:Connect(function(input)
			if input == dragging or input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = nil
				dragLast = nil
			end
		end)
	)
	table.insert(
		connections,
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if mode then
				render()
			end
		end)
	)
	function api.destroy()
		for _, c in connections do
			c:Disconnect()
		end
		clearPreview()
		player.PlayerGui:SetAttribute("DealerOverlay", false)
		gui:Destroy()
	end
	return api
end
return Screens
