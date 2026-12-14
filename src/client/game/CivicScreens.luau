--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Input = game:GetService("UserInputService")
local Http = game:GetService("HttpService")
local Tween = game:GetService("TweenService")
local UI = script.Parent.Parent.ui
local E = require(UI.Elements)
local Card = require(UI.Card)
local Button = require(UI.Button)
local Icon = require(UI.Icon)
local Motion = require(UI.Motion)
local Portrait = require(UI.AvatarPortrait)
local BankCard = require(UI.BankCard)
local Theme = require(UI.Theme)
local PanelScroll = require(UI.PanelScroll)
local Designs = require(game.ReplicatedStorage.Shared.civic.BankDesigns)
local RoadKeys = require(game.ReplicatedStorage.Shared.localization.RoadOrderText)
local RoadView = require(script.Parent.RoadOrderView)
local LocaleKeys = require(game:GetService("ReplicatedStorage").Shared.localization.LocaleKeys)
local SoundSettings = require(script.Parent.AudioSettingsScreen)
local Feedback = require(UI.SoundFeedback)
local Pages = require(game.ReplicatedStorage.Shared.civic.PhoneActions)
local PhoneHome = require(script.Parent.PhoneHome)
local Screens = {}
local supported = {
	Factions = true,
	Passport = true,
	Bank = true,
	PhoneShop = true,
	Phone = true,
	ATM = true,
	Daily = true,
	MyTransport = true,
	Fines = true,
}
function Screens.create(player: Player, callbacks: any): any
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.ZIndexBehavior =
		"CivicUI", false, 55, Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local state: any = nil
	local page: string? = nil
	local overlay: Frame? = nil
	local currentKey = ""
	local status: TextLabel? = nil
	local draft = {
		First = "",
		Last = "",
		Birth = { Day = 12, Month = 6, Year = 2000 },
	}
	local casesOpen = false
	local selectedDesign = 1
	local shownDocument: any = nil
	local offeredName = false
	local towConfirmation: string? = nil
	local finishCar: string? = nil
	local refreshFinish: ((any) -> ())? = nil
	local connections: { RBXScriptConnection } = {}
	local drawingConnections: { RBXScriptConnection } = {}
	local api = {}
	local function clear()
		refreshFinish = nil
		for _, c in drawingConnections do
			c:Disconnect()
		end
		table.clear(drawingConnections)
		if overlay then
			overlay:Destroy()
			overlay = nil
		end
		status = nil
	end
	function api.close()
		clear()
		page = nil
		finishCar = nil
		towConfirmation = nil
		shownDocument = nil
		currentKey = ""
		player.PlayerGui:SetAttribute("CivicOverlay", false)
	end
	local render: () -> ()
	local function action(id: string, payload: any?)
		callbacks.request(id, payload)
	end
	local function navigate(target: Vector3?, label: string)
		if target then
			callbacks.navigate(target, label)
			api.close()
		end
	end
	local function open(nextPage: string)
		if page and page ~= nextPage then
			Feedback.play("UISwipe")
		end
		page = nextPage
		currentKey = ""
		render()
	end
	local function label(
		parent: Instance,
		value: string,
		x: number,
		y: number,
		w: number,
		h: number,
		size: number?,
		strong: boolean?
	): TextLabel
		return E.label(
			parent,
			value,
			x,
			y,
			w,
			h,
			size or 17,
			Theme.Colors.Ink,
			if strong then Theme.Fonts.Strong else Theme.Fonts.Body
		)
	end
	local function control(
		parent: Instance,
		name: string,
		text: string,
		x: number,
		y: number,
		w: number,
		fn: () -> (),
		secondary: boolean?
	): TextButton
		local b = Button.create(
			parent,
			text,
			UDim2.fromOffset(x, y),
			UDim2.fromOffset(w, 48),
			fn,
			secondary
		)
		b.Name = name

		return b
	end
	local function phoneViewport(
		parent: Instance,
		id: string,
		x: number,
		y: number,
		w: number,
		h: number
	)
		local v = Instance.new("ViewportFrame")
		v.Name, v.Position, v.Size = "Phone_" .. id, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
		v.BackgroundTransparency, v.Ambient, v.LightColor =
			1, Color3.fromRGB(210, 210, 220), Color3.new(1, 1, 1)
		v.Parent = parent
		local world = Instance.new("WorldModel")
		world.Parent = v
		local assets = game.ReplicatedStorage:FindFirstChild("CivicPhoneModels")
		local source = assets and assets:FindFirstChild(id)
		local extent = Vector3.new(1, 2.5, 0.3)
		if source and source:IsA("Model") then
			local model = source:Clone()
			model.Parent = world
			local _, size = model:GetBoundingBox()
			extent = size
		end
		local camera = Instance.new("Camera")
		camera.FieldOfView = 32
		local distance = extent.Y / (2 * math.tan(math.rad(16))) * 1.2
		camera.CFrame =
			CFrame.lookAt(Vector3.new(distance * 0.32, distance * 0.1, -distance), Vector3.zero)
		camera.Parent = v
		v.CurrentCamera = camera
	end
	local function passport(
		parent: Frame,
		w: number,
		h: number,
		document: any,
		shared: boolean,
		social: boolean?
	)
		local gap = 14
		local left = math.floor(w * 0.35)
		local paper1 = E.frame(
			parent,
			"LeftPage",
			UDim2.fromOffset(0, 0),
			UDim2.fromOffset(left, h),
			Theme.Colors.AccentSoft
		)
		local paper2 = E.frame(
			parent,
			"RightPage",
			UDim2.fromOffset(left + gap, 0),
			UDim2.fromOffset(w - left - gap, h),
			Theme.Colors.Surface
		)
		E.corner(paper1, 12)
		E.corner(paper2, 12)
		E.stroke(paper1, Theme.Colors.Border, 2)
		E.stroke(paper2, Theme.Colors.Border, 2)
		local portraitH = math.max(100, h - 62)
		Portrait.create(
			paper1,
			UDim2.fromOffset(14, 12),
			UDim2.fromOffset(left - 28, portraitH),
			document.OwnerUserId,
			document.Appearance
		)
		label(paper1, L10n.text("Text.127e37406f7e"), 12, h - 44, left - 24, 36, 13, true)
		local rw = w - left - gap
		local fullName = label(
			paper2,
			document.FullName or L10n.text("Text.228c45c0bd13"),
			14,
			4,
			rw - 28,
			46,
			if h < 195 then 19 elseif h < 280 then 23 else 29,
			true
		)
		if document.FullName then
			fullName:SetAttribute("LocalizationVerbatim", true)
		end
		local birth = document.Birth
		label(
			paper2,
			string.format(L10n.text("Text.9d87b0ac0e08"), birth.Day, birth.Month, birth.Year),
			14,
			if h < 195 then 34 elseif h < 250 then 46 else 53,
			rw - 28,
			28,
			16
		)
		label(
			paper2,
			L10n.text("Text.b10666f4911a"),
			14,
			if h < 195 then 57 elseif h < 250 then 76 else 83,
			rw - 28,
			28,
			16
		)
		label(
			paper2,
			L10n.text("Text.240b8a9e1b5b") .. document.Series .. " · № " .. document.Number,
			14,
			if h < 195 then 81 elseif h < 250 then 106 else 113,
			rw - 28,
			30,
			15,
			true
		)
		local note = label(paper2, L10n.text("Text.5164c73a2d81"), 14, 146, rw - 28, 26, 14)
		note.TextColor3 = Theme.Colors.Muted
		note.Visible = h >= 250
		control(
			paper2,
			if shared
				then "CloseSharedPassport"
				elseif social then "ShowPassportNearby"
				else "ShowPassport",
			if shared
				then L10n.text("Text.a7a4033657e8")
				elseif social then L10n.text("Text.e1963361c2ae")
				else L10n.text("Text.c459a8469cdb"),
			14,
			h - 56,
			rw - 28,
			function()
				if social then
					action("CivicShowPassport")
				else
					api.close()
				end
			end,
			shared
		)
	end
	local function history(parent: Frame, w: number, h: number)
		local flow = state.CivicFlow
		local left = math.min(290, math.floor(w * 0.43))
		if flow.BankCard then
			BankCard.create(
				parent,
				0,
				4,
				left,
				math.min(150, h - 80),
				flow.BankCard.Design,
				flow.BankCard.Id,
				player:GetAttribute("RPName") or (flow.Passport and flow.Passport.FullName),
				flow.BankCard.DesignVersion
			)
		else
			Icon.create(parent, "Bank", left / 2 - 28, 16, 56)
		end
		label(parent, L10n.money(state.Balance), 0, h - 65, left, 48, 30, true)
		local list = Instance.new("ScrollingFrame")
		list.Name, list.Position, list.Size =
			"History", UDim2.fromOffset(left + 20, 0), UDim2.fromOffset(w - left - 20, h)
		list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = 1, 0, 4
		list.Parent = parent
		label(list, L10n.text("Text.46a871b8318c"), 0, 0, w - left - 24, 30, 20, true)
		for i, entry in flow.History or {} do
			label(list, entry.Label, 0, 38 + (i - 1) * 52, w - left - 120, 44, 15)
			local amount = label(
				list,
				(if entry.Amount > 0 then "+" else "") .. L10n.money(entry.Amount),
				w - left - 116,
				38 + (i - 1) * 52,
				90,
				44,
				16,
				true
			)
			amount.TextColor3 = if entry.Amount > 0 then Theme.Colors.Success else Theme.Colors.Ink
		end
		if #(flow.History or {}) == 0 then
			label(list, L10n.text("Text.90aabc3813ba"), 0, 40, w - left - 32, 80, 17)
		end
		list.CanvasSize = UDim2.fromOffset(0, 44 + #(flow.History or {}) * 52)
	end
	render = function()
		if not page or not state or not state.CivicFlow then
			return
		end
		clear()
		player.PlayerGui:SetAttribute("CivicOverlay", true)
		local flow = state.CivicFlow
		local compact = Input.TouchEnabled or gui.AbsoluteSize.Y < 500
		local size = gui.AbsoluteSize
		local factor = if compact
			then 1
			else math.clamp(math.min(size.X / 1280, size.Y / 720), 1, 2)
		local handset = page == "Phone"
		local shortPhone = handset and size.Y / factor < 470
		-- A real portrait handset where the screen is tall enough; landscape phones keep
		-- the wide window so the app grid stays above the thumbs.
		local width = math.min(
			if page == "LoginGift"
				then 600
				elseif page == "Daily" or page == "TodayBadges" then 680
				elseif handset then (if shortPhone then 470 else 344)
				else 1000,
			size.X / factor - 24
		)
		local height = math.min(
			if page == "LoginGift"
				then 242
				elseif handset then (if shortPhone then 370 else 640)
				else 570,
			size.Y / factor - 24
		)
		overlay = E.frame(
			gui,
			"Overlay",
			UDim2.fromScale(0, 0),
			UDim2.fromScale(1, 1),
			Theme.Colors.Scrim
		)
		overlay.BackgroundTransparency, overlay.Active = 0.5, true
		local canvas = E.frame(
			overlay,
			"Canvas",
			UDim2.fromOffset(0, 0),
			UDim2.fromOffset(size.X / factor, size.Y / factor)
		)
		local scale = Instance.new("UIScale")
		scale.Scale, scale.Parent = factor, canvas
		local shell = Card.create(
			canvas,
			UDim2.new(0.5, -width / 2, 0.5, -height / 2),
			UDim2.fromOffset(width, height)
		)
		shell.Name = "CivicWindow"
		if handset then
			local case =
				require(game.ReplicatedStorage.Shared.civic.PhoneCases)[flow.PhoneCase or ""]
			local line = shell:FindFirstChildOfClass("UIStroke")
			if line then
				line.Thickness, line.Color, line.Transparency =
					6, if case then Color3.fromHex(case) else Color3.fromHex("2B343D"), 0
			end
			local corners = shell:FindFirstChildOfClass("UICorner")
			if corners then
				corners.CornerRadius = UDim.new(0, if shortPhone then 24 else 34)
			end
			shell.BackgroundColor3 = Theme.Colors.Canvas
			local wallpaper = Instance.new("UIGradient")
			wallpaper.Rotation = 115
			wallpaper.Color = ColorSequence.new(Color3.fromHex("FFFFFF"), Color3.fromHex("9FC9B8"))
			wallpaper.Parent = shell
		end
		local displayPage = if page == "SharedPassport"
			then "PassportReady"
			elseif page == "Passport" then flow.Stage or "PassportForm"
			elseif page == "Bank" then flow.Stage or "BankStart"
			else page
		local names = {
			PassportForm = L10n.text("Text.8486e5ba108f"),
			PassportPhoto = L10n.text("Text.9ba8822738df"),
			PassportReady = L10n.text("Text.88af4be216d8"),
			BankStart = L10n.text("Text.ad6ffc425364"),
			BankQueue = L10n.text("Text.f2e872413ba2"),
			BankCalled = L10n.text("Text.b844506a7e21"),
			BankDesign = L10n.text("Text.0b42df436ea9"),
			BankSign = L10n.text("Text.72ae734bcf6f"),
			BankReady = L10n.text("Text.ce1bd7a771be"),
			PhoneShop = L10n.text("Text.6028cb844a92"),
			Phone = L10n.text("Text.6b557083c441"),
			AudioSettings = L10n.text(LocaleKeys.Preferences),
			Daily = L10n.text("Today.Title"),
			TodayTasks = L10n.text("Today.Tasks"),
			TodayBadges = L10n.text("Today.WorkBook"),
			TodayAlbum = L10n.text("Today.Album"),
			WeeklyRanks = L10n.text("Weekly.Title"),
			Factions = L10n.text("Faction.Title"),
			LoginGift = L10n.text("Today.Gift"),
			Documents = L10n.text("Text.dc9694fc6c53"),
			Wallet = L10n.text("Text.8e320ddc2e9f"),
			TripThanks = L10n.text("Text.c0227af1637c"),
			MyTransport = L10n.text("Text.d639e242fb78"),
			Fines = L10n.text(RoadKeys.Fines),
			FineGuide = L10n.text(RoadKeys.Guide),
			ATM = L10n.text("Text.04973c471dd5"),
		}
		-- Daily gifts, tasks and badges are rewards, not documents.
		local reward = displayPage == "Daily"
			or displayPage == "LoginGift"
			or displayPage == "TodayTasks"
			or displayPage == "TodayBadges"
			or displayPage == "TodayAlbum"
			or displayPage == "WeeklyRanks"
		local headingKind = if displayPage == "MyTransport"
			then "Car"
			elseif page == "Bank" or displayPage == "Wallet" or displayPage == "ATM" then "Bank"
			elseif page == "Phone" or page == "PhoneShop" then "Phone"
			elseif reward then "Star"
			else "Book"
		local narrowTitle = width < 470
		local titleX = if narrowTitle then 48 else 72
		if handset then
			require(UI.HUDIcons).create(shell, "Phone", 12, 15, 26, Theme.Colors.AccentEdge)
			PhoneHome.header(shell, width)
		else
			Icon.create(
				shell,
				headingKind,
				if narrowTitle then 10 else 20,
				if narrowTitle then 16 else 10,
				if narrowTitle then 30 else 40
			)
		end
		label(
			shell,
			names[displayPage] or L10n.text("Text.457cffb1b42d"),
			titleX,
			5,
			width - titleX - (if handset then 166 else 72),
			52,
			if narrowTitle then 18 elseif compact then 23 else 30,
			true
		)
		control(shell, "CloseCivic", "×", width - 68, 8, 48, api.close, true)
		local padding = if handset then 12 elseif compact then 16 else 24
		local hasStatus = page == "Passport" or page == "Bank" or page == "PhoneShop"
		local form = displayPage == "PassportForm"
		local footer = if form then 61 elseif hasStatus and flow.Error then 39 else 12
		local contentTop = if handset then 57 else 64
		local w, h = width - padding * 2, height - contentTop - footer
		local body =
			E.frame(shell, "Content", UDim2.fromOffset(padding, contentTop), UDim2.fromOffset(w, h))
		if hasStatus then
			local privacy = if displayPage == "PassportForm"
				then L10n.text("Text.3ec7e105623f")
				else ""
			status = label(
				shell,
				flow.Error or privacy,
				padding,
				if form then height - 58 else height - 35,
				if form then math.floor(w * 0.5) - 8 else w,
				if form then 52 else 28,
				14
			)
			status.TextColor3 = if flow.Error then Theme.Colors.Danger else Theme.Colors.Muted
		end
		-- The core UI takes a larger share on a short landscape phone. Give forms their
		-- measured content height and make the sheet scroll when two rows would intersect.
		local minimumHeight = ({
			PassportUpgrade = 202,
			PassportForm = if w < 440 then 232 else 134,
			PassportPhoto = 150,
			PassportReady = 164,
			Documents = 164,
			BankStart = 154,
			BankCalled = 154,
			BankQueue = 170,
			BankDesign = if w < 475 then 520 else 168,
			BankSign = 164,
			BankReady = 154,
			PhoneShop = if w < 475 then 0 else 224,
		})[displayPage]
		if minimumHeight and h < minimumHeight then
			body = PanelScroll.body(body, 0, w, h, minimumHeight)
			w, h = w - 5, minimumHeight
		end
		if displayPage == "PassportUpgrade" then
			Icon.create(body, "Book", 16, 12, 74)
			label(
				body,
				L10n.text("Text.724eaea6d8e0"),
				116,
				0,
				w - 130,
				76,
				if compact then 23 else 30,
				true
			)
			label(body, L10n.text("Text.f6c1d78b2272"), 116, 90, w - 130, 48, 17)
			control(
				body,
				"UpgradePassport",
				L10n.text("Text.7acbc22d612e"),
				116,
				h - 48,
				w - 130,
				function()
					navigate(state.Passport, L10n.text("Text.687b7210111e"))
				end
			)
		elseif displayPage == "PassportForm" then
			local narrow = w < 440
			local left = if narrow then 0 else math.floor(w * 0.32)
			if not narrow then
				Portrait.create(
					body,
					UDim2.fromOffset(0, 0),
					UDim2.fromOffset(left, h - 54),
					player.UserId,
					nil,
					true
				)
			end
			local x = if narrow then 0 else left + 20
			local rw = w - x
			local fw = math.floor((rw - 12) / 2)
			local inlineError = label(body, flow.Error or "", x, 68, rw, 24, 14)
			inlineError.Name = "NameError"
			inlineError.Visible = h >= 166
			inlineError.TextColor3 = Theme.Colors.Danger
			for i, field in { "First", "Last" } do
				local bx = x + (i - 1) * (fw + 12)
				label(
					body,
					if i == 1
						then L10n.text("Text.36d7629d67dc")
						else L10n.text("Text.353eafa3bb36"),
					bx,
					0,
					fw,
					20,
					14,
					true
				)
				local box = Instance.new("TextBox")
				box.Name, box.Text = field, draft[field]
				box.Position, box.Size = UDim2.fromOffset(bx, 20), UDim2.fromOffset(fw, 48)
				box.PlaceholderText = if i == 1
					then L10n.text("PX.FirstNameHint")
					else L10n.text("PX.LastNameHint")
				box.PlaceholderColor3 = Theme.Colors.Muted
				box.TextSize, box.FontFace, box.TextColor3 = 18, Theme.Fonts.Body, Theme.Colors.Ink
				box.ClearTextOnFocus, box.BackgroundColor3, box.BorderSizePixel =
					false, Theme.Colors.AccentSoft, 0
				box:SetAttribute("LocalizationVerbatim", true)
				box.Parent = body
				box.InputBegan:Connect(function(input)
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						box:CaptureFocus()
					end
				end)
				E.corner(box, 12)
				E.stroke(box, Theme.Colors.Border, 2)
				box:GetPropertyChangedSignal("Text"):Connect(function()
					draft[field] = box.Text
					inlineError.Text = ""
					box.BackgroundColor3 = Theme.Colors.AccentSoft
				end)
			end
			control(
				body,
				"SuggestName",
				L10n.text("Text.93790c7f3ed1"),
				0,
				if narrow then 181 else h - 48,
				if narrow then rw else left,
				function()
					local first = body:FindFirstChild("First") :: TextBox
					local last = body:FindFirstChild("Last") :: TextBox
					local feminine = math.random(2) == 1
					local givenNames = if feminine
						then { "Text.25f4b213274e", "Text.e696306c274b" }
						else { "Text.0dff75393349", "Text.cc0781950ffe" }
					local surnames = if feminine
						then {
							"Text.baa955fd1733",
							"Text.dc129c9be9a5",
							"Text.7c09608a6810",
							"Text.fe425d41e507",
						}
						else {
							"Text.cd62a8777e5a",
							"Text.cf2a8dadc442",
							"Text.3a7c753bca61",
							"Text.76cfa5398d62",
						}
					first.Text = L10n.text(givenNames[math.random(#givenNames)])
					last.Text = L10n.text(surnames[math.random(#surnames)])
				end
			)
			label(
				body,
				L10n.text("Text.87621966505f"),
				x,
				if h < 166 then 68 else 94,
				rw,
				20,
				14,
				true
			)
			local dw = math.floor((rw - 16) / 3)
			-- Each button says what it changes: a child should not guess which is the month.
			local function dateText(key: string): string
				return L10n.text("PX.Birth." .. key) .. "\n" .. tostring(draft.Birth[key])
			end
			local dateButtons: { [string]: TextButton } = {}
			for i, key in { "Day", "Month", "Year" } do
				local b: TextButton
				b = control(
					body,
					key,
					dateText(key),
					x + (i - 1) * (dw + 8),
					if h < 166 then 86 else 116,
					dw,
					function()
						local lo, hi =
							if key == "Year" then 1980 else 1,
							if key == "Day" then 31 elseif key == "Month" then 12 else 2008
						draft.Birth[key] = if draft.Birth[key] >= hi
							then lo
							else draft.Birth[key] + 1
						-- Never offer 31 April or 30 February: the server would refuse it.
						local m, y = draft.Birth.Month, draft.Birth.Year
						local days = if m == 2
							then (if y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0) then 29 else 28)
							elseif m == 4 or m == 6 or m == 9 or m == 11 then 30
							else 31
						if key == "Day" and draft.Birth.Day > days then
							draft.Birth.Day = 1
						elseif draft.Birth.Day > days then
							draft.Birth.Day = days
						end
						for k, other in dateButtons do
							other.Text = dateText(k)
						end
					end,
					true
				)
				b.TextSize = 15
				dateButtons[key] = b
			end
			control(
				shell,
				"SubmitPassport",
				L10n.text("Text.208e993c9e14"),
				padding + math.floor((width - 2 * padding) * 0.5),
				height - 56,
				math.ceil((width - 2 * padding) * 0.5),
				function()
					for _, field in { "First", "Last" } do
						local v = draft[field]
						if not utf8.len(v) or (utf8.len(v) or 0) < 2 then
							local box = body:FindFirstChild(field) :: TextBox
							inlineError.Text = L10n.text("PX.NameMissing")
							if status then
								status.Text = inlineError.Text
								status.TextColor3 = Theme.Colors.Danger
							end
							box.PlaceholderText = L10n.text("PX.NameMissing")
							box.BackgroundColor3 = Theme.Colors.WarningSoft
							box:CaptureFocus()
							return
						end
					end
					action("CivicPassportSubmit", Http:JSONEncode(draft))
				end
			)
		elseif displayPage == "PassportPhoto" then
			local left = math.floor(w * 0.43)
			Portrait.create(
				body,
				UDim2.fromOffset(0, 0),
				UDim2.fromOffset(left, h),
				player.UserId,
				nil,
				true
			)
			label(
				body,
				L10n.text("Text.e6f2ab2d7cc9"),
				left + 22,
				if h < 206 then 0 else 12,
				w - left - 22,
				if h < 206 then 46 else 70,
				if compact then 23 else 31,
				true
			)
			label(
				body,
				L10n.text("Text.34839da07aed"),
				left + 22,
				if h < 206 then 48 else 94,
				w - left - 22,
				if h < 206 then 42 else 50,
				17
			)
			control(
				body,
				"TakePhoto",
				L10n.text("Text.b8a17a606e3f"),
				left + 22,
				h - 48,
				w - left - 22,
				function()
					local flash = E.frame(
						shell,
						"CameraFlash",
						UDim2.fromScale(0, 0),
						UDim2.fromScale(1, 1),
						Color3.new(1, 1, 1)
					)
					flash.ZIndex = 40
					Tween:Create(flash, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
					task.delay(0.3, function()
						flash:Destroy()
					end)
					Portrait.capture(player)
					action("CivicTakePhoto", flow.PhotoToken)
				end
			)
		elseif displayPage == "PassportReady" or displayPage == "Documents" then
			local document = shownDocument or flow.Passport
			if document then
				passport(
					body,
					w,
					h,
					document,
					shownDocument ~= nil,
					displayPage == "Documents" and shownDocument == nil
				)
			else
				Icon.create(body, "Book", 16, 8, 70)
				label(
					body,
					if flow.NeedsPassportName
						then L10n.text("Text.aa45ce9a15e7")
						else L10n.text("Text.816db20d7603"),
					110,
					8,
					w - 120,
					96,
					24,
					true
				)
				control(
					body,
					"FindPassport",
					L10n.text("Text.7acbc22d612e"),
					110,
					h - 48,
					w - 120,
					function()
						navigate(state.Passport, L10n.text("Text.687b7210111e"))
					end
				)
			end
		elseif
			displayPage == "BankStart"
			or displayPage == "BankQueue"
			or displayPage == "BankCalled"
		then
			local left = math.floor(w * 0.38)
			local ticket = Card.create(
				body,
				UDim2.fromOffset(0, 0),
				UDim2.fromOffset(left, h),
				Theme.Colors.AccentSoft
			)
			Icon.create(ticket, "Bank", left / 2 - 24, 12, 48)
			local num = label(
				ticket,
				flow.Ticket or L10n.text("Text.d90df2da629e"),
				10,
				66,
				left - 20,
				70,
				if flow.Ticket then 40 else 19,
				true
			)
			num.TextXAlignment = Enum.TextXAlignment.Center
			local x, rw = left + 24, w - left - 24
			label(
				body,
				if displayPage == "BankCalled"
					then L10n.text("Text.3a1fcd10eb3f")
					elseif displayPage == "BankQueue" then L10n.text("Text.6fd17fd111c6")
					else L10n.text("Text.5685a144493e"),
				x,
				4,
				rw,
				if h < 194 then 48 else 78,
				if h < 194 then 20 elseif compact then 23 else 30,
				true
			)
			label(body, L10n.text("Text.b2888fd2660e"), x, if h < 194 then 54 else 92, rw, 40, 17)
			if displayPage == "BankStart" then
				control(
					body,
					"TakeTicket",
					L10n.text("Text.79609dcd03a9"),
					x,
					h - 48,
					rw,
					function()
						action("CivicBankTicket")
					end
				)
			elseif displayPage == "BankCalled" then
				control(
					body,
					"GoToOperator",
					L10n.text("Text.9dfcd99425f7"),
					x,
					h - 48,
					rw,
					function()
						navigate(flow.BankOperator, L10n.text("Text.2c833d2d48cf"))
					end
				)
			else
				label(body, L10n.text("Text.f59d485f2614"), x, h - 62, rw, 62, 17)
			end
		elseif displayPage == "BankDesign" then
			local narrow = w < 475
			local left = if narrow
				then math.min(230, w - 8)
				else math.min(350, math.floor(w * 0.38), math.floor((h - 48) / 0.625))
			local holder = player:GetAttribute("RPName")
				or (flow.Passport and flow.Passport.FullName)
				or L10n.text("Text.ffa6bb631054")
			local preview = E.frame(
				body,
				"CardPreview",
				UDim2.fromOffset(0, 8),
				UDim2.fromOffset(left, left * 0.625 + 40)
			)
			local function showPreview()
				preview:ClearAllChildren()
				BankCard.create(preview, 0, 0, left, left * 0.625, selectedDesign, nil, holder)
				label(
					preview,
					Designs.Names[selectedDesign],
					0,
					left * 0.625 + 8,
					left,
					30,
					if compact then 19 else 25,
					true
				)
			end
			showPreview()
			local gx = if narrow then 0 else left + 22
			local gridTop = if narrow then left * 0.625 + 56 else 8
			local columns = if narrow then 3 else 5
			local rows = math.ceil(Designs.Count / columns)
			local cellW = math.floor((w - gx - 8 * (columns - 1)) / columns)
			local cellH =
				math.max(48, math.min(cellW * 0.625 + 20, (h - gridTop - 56 - 8 * rows) / rows))
			local pitch = cellH + 8
			local selected: { Frame } = {}
			for i = 1, Designs.Count do
				local x, y =
					gx + (i - 1) % columns * (cellW + 8),
					gridTop + math.floor((i - 1) / columns) * pitch
				local art = BankCard.create(body, x, y, cellW, cellH, i)
				art.Name = "CardDesign" .. i
				E.stroke(
					art,
					if i == selectedDesign then Theme.Colors.Accent else Theme.Colors.Border,
					if i == selectedDesign then 3 else 1
				)
				selected[i] = art
				local choose = Instance.new("TextButton")
				choose.Name, choose.Text, choose.Size, choose.BackgroundTransparency =
					"Design" .. i, "", UDim2.fromScale(1, 1), 1
				choose.Parent = art
				choose.Activated:Connect(function()
					selectedDesign = i
					showPreview()
					for n, frame in selected do
						local stroke = frame:FindFirstChildOfClass("UIStroke")
						if stroke then
							stroke.Color, stroke.Thickness =
								if n == i then Theme.Colors.Accent else Theme.Colors.Border,
								if n == i then 3 else 1
						end
					end
				end)
			end
			control(
				body,
				"ChooseCard",
				L10n.text("Text.78e58564de7e"),
				gx,
				h - 48,
				w - gx,
				function()
					action("CivicBankDesign", tostring(selectedDesign))
				end
			)
		elseif displayPage == "BankSign" then
			label(body, L10n.text("Text.717d2f389ffd"), 0, 0, w, 32, 17, true)
			local ink = Instance.new("TextButton")
			ink.Name, ink.Text, ink.Position, ink.Size =
				"Signature", "", UDim2.fromOffset(0, 40), UDim2.fromOffset(w, h - 104)
			ink.BackgroundColor3, ink.BorderSizePixel, ink.AutoButtonColor =
				Theme.Colors.AccentSoft, 0, false
			ink.Parent = body
			E.corner(ink, 16)
			E.stroke(ink, Theme.Colors.Border, 2)
			ink.ClipsDescendants = true
			local points = {}
			local pointer: InputObject? = nil
			local mouse = false
			local function add(input: InputObject)
				local p = input.Position
				local size2 = ink.AbsoluteSize
				local q = Vector2.new(
					math.clamp((p.X - ink.AbsolutePosition.X) / size2.X, 0, 1),
					math.clamp((p.Y - ink.AbsolutePosition.Y) / size2.Y, 0, 1)
				)
				q = Vector2.new(math.round(q.X * 1000) / 1000, math.round(q.Y * 1000) / 1000)
				if #points >= 80 then
					return
				end
				if #points > 0 then
					local before = points[#points]
					local a = Vector2.new(before[1], before[2])
					if (q - a).Magnitude < 0.006 then
						return
					end
					local localSize = Vector2.new(ink.Size.X.Offset, ink.Size.Y.Offset)
					E.line(ink, a * localSize, q * localSize, Theme.Colors.Accent, 3)
				end
				table.insert(points, { q.X, q.Y })
			end
			table.insert(
				drawingConnections,
				ink.InputBegan:Connect(function(input)
					if
						input.UserInputType == Enum.UserInputType.Touch
						or input.UserInputType == Enum.UserInputType.MouseButton1
					then
						pointer = input
						mouse = input.UserInputType == Enum.UserInputType.MouseButton1
						add(input)
					end
				end)
			)
			table.insert(
				drawingConnections,
				Input.InputChanged:Connect(function(input)
					if
						pointer
						and (
							input == pointer
							or mouse and input.UserInputType == Enum.UserInputType.MouseMovement
						)
					then
						add(input)
					end
				end)
			)
			table.insert(
				drawingConnections,
				Input.InputEnded:Connect(function(input)
					if
						input == pointer
						or input.UserInputType == Enum.UserInputType.MouseButton1
					then
						pointer = nil
						mouse = false
					end
				end)
			)
			control(body, "SignCard", L10n.text("Text.c9ffac2caf57"), 0, h - 48, w, function()
				action("CivicBankSign", Http:JSONEncode(points))
			end)
		elseif displayPage == "BankReady" then
			if flow.BankCard then
				BankCard.create(
					body,
					12,
					8,
					math.min(350, w * 0.48),
					math.min(205, h - 12),
					flow.BankCard.Design,
					flow.BankCard.Id,
					player:GetAttribute("RPName") or (flow.Passport and flow.Passport.FullName),
					flow.BankCard.DesignVersion
				)
			end
			local x = math.floor(w * 0.52)
			label(
				body,
				L10n.text("Text.13a317b311b0"),
				x,
				if h < 210 then 0 else 16,
				w - x,
				if h < 210 then 46 else 65,
				if compact then 23 else 31,
				true
			)
			label(
				body,
				L10n.text("Text.bd9fc134d074"),
				x,
				if h < 210 then 48 else 90,
				w - x,
				if h < 210 then 48 else 58,
				17
			)
			control(body, "FinishBank", L10n.text("Text.c459a8469cdb"), x, h - 48, w - x, api.close)
		elseif displayPage == "PhoneShop" then
			local tab = math.floor((w - 10) / 2)
			for index, tabKey in { "PX.ModelTab", "PX.CaseTab" } do
				control(
					body,
					if index == 1 then "PhoneModels" else "PhoneCases",
					L10n.text(tabKey),
					(index - 1) * (tab + 10),
					0,
					tab,
					function()
						casesOpen = index == 2
						render()
					end,
					casesOpen ~= (index == 2)
				)
			end
			body = E.frame(body, "ShopStock", UDim2.fromOffset(0, 56), UDim2.fromOffset(w, h - 56))
			h -= 56
			if casesOpen then
				local cases = require(game.ReplicatedStorage.Shared.civic.PhoneCases)
				local content = PanelScroll.body(body, 0, w, h, 3 * 84)
				for idx, id in { "Birch", "River", "Clay" } do
					local row = E.frame(
						content,
						"Case_" .. id,
						UDim2.fromOffset(0, (idx - 1) * 84),
						UDim2.fromOffset(w - 8, 77),
						Theme.Colors.AccentSoft
					)
					local swatch = E.frame(
						row,
						"CaseColor",
						UDim2.fromOffset(16, 7),
						UDim2.fromOffset(36, 63),
						Color3.fromHex(cases[id])
					)
					E.corner(swatch, 6)
					local lens = E.frame(
						swatch,
						"CameraLens",
						UDim2.fromOffset(6, 6),
						UDim2.fromOffset(9, 9),
						Theme.Colors.Scrim
					)
					E.corner(lens, 5)
					label(row, L10n.text("PX.Case." .. id), 64, 0, w - 186, 76, 17, true)
					control(
						row,
						"BuyCase_" .. id,
						if flow.PhoneCase == id
							then L10n.text("Text.2f39e1fe866e")
							elseif flow.OwnedPhoneCases and flow.OwnedPhoneCases[id] then L10n.text(
								"PX.Use"
							)
							else L10n.money(flow.CasePrices[id]),
						w - 117,
						14,
						105,
						function()
							action("CivicBuyCase", id)
						end,
						flow.PhoneCase == id
					)
				end
			else
				local vertical = w < 475
				local cardW = if vertical then w - 10 else math.floor((w - 24) / 3)
				local cardH = if vertical then 182 else h
				local cardParent = if vertical
					then PanelScroll.body(body, 0, w, h, #flow.Phones * (cardH + 8))
					else body
				for index, item in flow.Phones do
					local x = if vertical then 0 else (index - 1) * (cardW + 12)
					local yOffset = if vertical then (index - 1) * (cardH + 8) else 0
					local f = Card.create(
						cardParent,
						UDim2.fromOffset(x, yOffset),
						UDim2.fromOffset(cardW, cardH),
						Theme.Colors.AccentSoft
					)
					f.Name = "Option_" .. item.Id
					phoneViewport(
						f,
						item.Id,
						8,
						4,
						if vertical then 90 else cardW - 16,
						if vertical
							then 108
							elseif cardH < 215 then 40
							elseif compact then 66
							else 190
					)
					local y = if vertical
						then 16
						elseif cardH < 215 then 40
						elseif compact then 70
						else 206
					local textX = if vertical then 106 else 10
					label(
						f,
						item.Name,
						textX,
						y,
						cardW - textX - 10,
						30,
						if compact then 18 else 24,
						true
					)
					label(
						f,
						item.Feature,
						textX,
						y + 32,
						cardW - textX - 10,
						if vertical then 66 else 40,
						14
					)
					control(
						f,
						"Buy_" .. item.Id,
						if flow.PhoneModel == item.Id
							then L10n.text("Text.2f39e1fe866e")
							elseif flow.OwnedPhones and flow.OwnedPhones[item.Id] then L10n.text(
								"PX.Use"
							)
							else L10n.money(item.Price),
						8,
						cardH - 56,
						cardW - 16,
						function()
							action("CivicBuyPhone", item.Id)
						end,
						flow.PhoneModel ~= nil
					)
				end
			end
		elseif displayPage == "Fines" then
			RoadView.ledger(body, w, h, state.RoadOrder, label, control, action, open)
		elseif displayPage == "FineGuide" then
			RoadView.guide(body, w, h, state.RoadOrder, label, control, open)
		elseif displayPage == "Factions" then
			require(script.Parent.FactionScreen).render(body, w, h)
		elseif displayPage == "WeeklyRanks" then
			require(script.Parent.WeeklyRanksScreen).render(body, w, h)
		elseif
			displayPage == "Daily"
			or displayPage == "TodayBadges"
			or displayPage == "TodayTasks"
			or displayPage == "TodayAlbum"
			or displayPage == "LoginGift"
		then
			require(script.Parent.TodayScreen).render(
				displayPage,
				body,
				w,
				h,
				state,
				action,
				open,
				api.close,
				navigate
			)
		elseif displayPage == "AudioSettings" then
			SoundSettings.render(body, w, h, callbacks.audioPreferences, control, function()
				open("Phone")
			end)
		elseif displayPage == "Phone" then
			if not flow.PhoneModel then
				control(
					body,
					"AudioSettings",
					L10n.text(LocaleKeys.Preferences),
					0,
					h - 48,
					math.min(178, math.floor(w * 0.38)),
					function()
						open("AudioSettings")
					end,
					true
				)
				local short = h < 205
				local iconSize = if short then 48 else 68
				local x = iconSize + 22
				Icon.create(body, "Phone", 4, 4, iconSize)
				label(
					body,
					L10n.text("PX.WaitingPhone"),
					x,
					0,
					w - x,
					if short then 42 else 56,
					if short then 20 else 25,
					true
				)
				label(
					body,
					L10n.text("PX.PhoneHere"),
					x,
					if short then 43 else 64,
					w - x,
					if short then 39 else 48,
					16
				)
				local hasPassport = flow.Passport ~= nil
				control(
					body,
					"FindPhoneShop",
					if hasPassport
						then L10n.text("Text.3eab22d6793f")
						else L10n.text("PX.GoPassport"),
					math.min(190, math.floor(w * 0.40)),
					h - 48,
					w - math.min(190, math.floor(w * 0.40)),
					function()
						if hasPassport then
							navigate(state.PhoneShop, L10n.text("Text.8c58c2ad6a4c"))
						else
							navigate(state.Passport, L10n.text("Text.687b7210111e"))
						end
					end
				)
			else
				PhoneHome.render(
					body,
					w,
					h,
					function(app)
						if app == "PhoneTaxi" or app == "PhoneTransit" or app == "PhoneJobs" then
							api.close()
							action(
								if app == "PhoneTaxi"
									then "PhoneTaxi"
									elseif app == "PhoneTransit" then "OpenTransit"
									else "OpenOccupations"
							)
						elseif app == "CityMap" or app == "PhoneQuests" then
							api.close()
							if app == "CityMap" then
								callbacks.map()
							else
								callbacks.quest()
							end
						elseif app == "Photo" then
							api.close()
							require(script.Parent.PhotoClient).open()
						elseif
							app == "Friends"
							or app == "Messages"
							or app == "Events"
							or app == "Business"
						then
							api.close()
							Pages.open(player.PlayerGui, app)
						else
							if app == "MyTransport" then
								action("OpenMyTransport")
							end
							open(app)
						end
					end,
					state.DailyQuests and state.DailyQuests.Today ~= nil,
					state.PostGift and state.PostGift.Ready
				)
			end
		elseif displayPage == "TripThanks" then
			local tip = state.TransportTip
			local eligible = tip
				and tip.CanTip
				and not (state.Taxi and state.Taxi.Trip)
				and not (state.Transit and state.Transit.Ride)
			local message = if eligible
				then "Text.fbca32a3544b"
				elseif tip and tip.Pending then "Text.c6f54f42a81b"
				else "Text.a949ad98d838"
			label(body, L10n.text(message), 0, 0, w, math.min(72, h - 48), 16)
			if eligible then
				local cell = math.floor((w - 16) / 3)
				for index, amount in { 50, 100, 200 } do
					control(
						body,
						"Tip_" .. amount,
						L10n.money(amount),
						(index - 1) * (cell + 8),
						h - 48,
						cell,
						function()
							action("TransportTip", tip.Id .. "|" .. amount)
						end
					)
				end
			end
		elseif displayPage == "MyTransport" then
			local transport = state.PersonalTransport or { Cars = {} }
			local finishRow = nil
			for _, row in transport.Cars do
				if row.Id == finishCar then
					finishRow = row
					break
				end
			end
			if finishRow then
				refreshFinish = require(script.Parent.CarFinishPanel).render(
					body,
					w,
					h,
					finishRow,
					action,
					function()
						finishCar = nil
						render()
					end
				)
			elseif towConfirmation then
				local selected
				for _, r in transport.Cars do
					if r.Id == towConfirmation then
						selected = r
					end
				end
				label(
					body,
					L10n.text("Text.dd73a33027c0") .. L10n.money(transport.TowPrice or 500) .. "?",
					0,
					8,
					w,
					60,
					24,
					true
				)
				label(body, L10n.text("Text.abd1ded35399"), 0, 76, w, 56, 18)
				control(
					body,
					"ConfirmTow",
					L10n.text("Text.9b0de36eb610"),
					0,
					h - 48,
					w / 2 - 6,
					function()
						if selected and selected.Token then
							action("TowPersonal", selected.Id .. ":" .. selected.Token)
						end
						towConfirmation = nil
						render()
					end
				)
				control(
					body,
					"CancelTow",
					L10n.text("Text.8fbe9b75cbdf"),
					w / 2 + 6,
					h - 48,
					w / 2 - 6,
					function()
						towConfirmation = nil
						render()
					end,
					true
				)
			else
				local list = Instance.new("ScrollingFrame")
				list.Name, list.BackgroundTransparency, list.Size, list.CanvasSize, list.ScrollBarThickness =
					"OwnedTransport",
					1,
					UDim2.new(1, 0, 1, -56),
					UDim2.fromOffset(0, #transport.Cars * 170),
					6
				list.Parent = body
				for index, row in transport.Cars do
					local y = (index - 1) * 170
					local text = ({
						Garage = L10n.text("Text.7c3c7573fe32"),
						Parked = L10n.text("Text.a24c188941d1"),
						Occupied = L10n.text("Text.6bd3f982d2f4"),
						Recovery = L10n.text("Text.dfd3622975d3"),
						Impounded = L10n.text("Text.52b840d00b45"),
					})[row.Status] or L10n.text("Text.7c3c7573fe32")
					local tile = Card.create(
						list,
						UDim2.fromOffset(4, y + 4),
						UDim2.fromOffset(w - 20, 160),
						Theme.Colors.AccentSoft
					)
					tile.ZIndex = 1
					Icon.create(
						list,
						if row.Id == "moped" then "Courier" else "Car",
						16,
						y + 20,
						60
					)
					label(list, row.Name, 90, y + 6, w - 112, 32, if compact then 21 else 25, true)
					label(list, text, 90, y + 42, math.max(120, w * 0.4 - 90), 48, 16)
					if row.Id ~= "moped" then
						control(
							list,
							"Customize_" .. row.Id,
							L10n.text("Text.d6b2063ace3e"),
							12,
							y + 102,
							w - 32,
							function()
								finishCar = row.Id
								render()
							end,
							true
						)
					end
					local command = if row.Status == "Impounded"
						then "CollectPersonal"
						elseif row.Status == "Recovery" then "TowPersonal"
						else "CallPersonal"
					local caption = if command == "CollectPersonal"
						then L10n.text("Text.e276492e344d")
						elseif command == "TowPersonal" then L10n.text("Text.850a8a9bfa9d")
						else L10n.text("Text.65e7697219a8")
					control(
						list,
						"Transport_" .. row.Id,
						caption,
						w * 0.43,
						y + 38,
						w * 0.57 - 12,
						function()
							if command == "TowPersonal" then
								towConfirmation = row.Id
								render()
							elseif row.Token then
								action(command, row.Id .. ":" .. row.Token)
							end
						end
					)
				end
				if #transport.Cars == 0 then
					label(list, L10n.text("Text.45a5f73ed205"), 8, 8, w - 24, 80, 22, true)
				end
				control(
					body,
					"FindImpound",
					L10n.text("Text.058039096650"),
					0,
					h - 48,
					w,
					function()
						navigate(transport.Impound, L10n.text("Text.e44fb21dc0d2"))
					end,
					true
				)
			end
		elseif displayPage == "Wallet" or displayPage == "ATM" then
			history(body, w, h)
		end
		Motion.enter(shell)
		currentKey = page
			.. ":"
			.. tostring(flow.Stage)
			.. ":"
			.. tostring(flow.Error ~= nil)
			.. ":"
			.. tostring(flow.Ticket)
			.. ":"
			.. tostring(flow.PhoneModel)
			.. tostring(flow.PhoneCase)
			.. ":"
			.. tostring(flow.Passport and flow.Passport.FullName)
			.. ":"
			.. tostring(state.PersonalTransport and state.PersonalTransport.Revision)
			.. ":"
			.. tostring(state.DailyQuests and state.DailyQuests.Revision)
			.. ":"
			.. tostring(
				if page == "Fines" then state.RoadOrder and state.RoadOrder.Revision else ""
			)
	end
	function api.open(name: string, snapshot: any): boolean
		if not supported[name] then
			return false
		end
		-- Repeated panel snapshots must not destroy a pressed button or a focused field.
		if page == name then
			api.update(snapshot)
			return true
		end
		state = snapshot
		shownDocument = nil
		page = name
		currentKey = ""
		render()
		return true
	end
	function api.update(snapshot: any)
		if
			state
			and state.CivicFlow
			and state.CivicFlow.Passport
			and snapshot.CivicFlow
			and not snapshot.CivicFlow.Passport
		then
			draft.First, draft.Last = "", ""
		end
		state = snapshot
		if not state.CivicFlow then
			return
		end
		if not page and state.CivicFlow.OfferPassportName and not offeredName then
			offeredName = true
			page = "PassportUpgrade"
			action("CivicAckNameOffer")
			render()
		end
		if not page then
			return
		end
		local f = state.CivicFlow
		local tip = if page == "TripThanks" then state.TransportTip else nil
		local key = page
			.. ":"
			.. tostring(f.Stage)
			.. ":"
			.. tostring(f.Error ~= nil)
			.. ":"
			.. tostring(f.Ticket)
			.. ":"
			.. tostring(f.PhoneModel)
			.. tostring(f.PhoneCase)
			.. ":"
			.. tostring(f.Passport and f.Passport.FullName)
			.. ":"
			.. tostring(state.PersonalTransport and state.PersonalTransport.Revision)
			.. ":"
			.. tostring(state.DailyQuests and state.DailyQuests.Revision)
			.. (if tip
				then tostring(tip.Id) .. tostring(tip.CanTip) .. tostring(tip.Pending)
				else "")
			.. ":"
			.. tostring(
				if page == "Fines" then state.RoadOrder and state.RoadOrder.Revision else ""
			)
		-- A receipt can arrive between pointer-down and pointer-up on Back.
		-- Keep the actual garage controls alive while acknowledged changes arrive.
		if page == "MyTransport" and finishCar and refreshFinish and state.PersonalTransport then
			for _, row in state.PersonalTransport.Cars do
				if row.Id == finishCar then
					currentKey = key
					refreshFinish(row)
					return
				end
			end
		end
		if key ~= currentKey then
			currentKey = key
			render()
		elseif status then
			status.Text = f.Error
				or (
					if page == "Passport" and (f.Stage or "PassportForm") == "PassportForm"
						then L10n.text("Text.3ec7e105623f")
						else ""
				)
			status.TextColor3 = if f.Error then Theme.Colors.Danger else Theme.Colors.Muted
		end
	end
	function api.language(snapshot: any)
		state = snapshot
		if page then
			currentKey = ""
			render()
		end
	end
	function api.isOpen(): boolean
		return page ~= nil
	end
	local lastSize = gui.AbsoluteSize
	table.insert(
		connections,
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if (lastSize - gui.AbsoluteSize).Magnitude > 8 then
				lastSize = gui.AbsoluteSize
				if page then
					render()
				end
			end
		end)
	)
	task.spawn(function()
		local remote = game.ReplicatedStorage:WaitForChild("CivicDocument", 120)
		if remote and gui.Parent then
			table.insert(
				connections,
				(remote :: RemoteEvent).OnClientEvent:Connect(function(document)
					callbacks.closeLegacy()
					Feedback.play("PhoneMessage")
					shownDocument = document
					page = "SharedPassport"
					currentKey = ""
					render()
				end)
			)
		end
	end)
	table.insert(
		connections,
		Pages.connect(player.PlayerGui, function(target)
			if target == "NameSettings" then
				api.close()
			end
			if
				target == "Daily"
				or target == "WeeklyRanks"
				or target == "LoginGift"
				or target == "TodayBadges"
				or target == "AudioSettings"
			then
				if state and state.Ready then
					callbacks.closeLegacy()
					open(target)
				end
			end
		end)
	)
	local stopLifestyle = require(script.Parent.LifestyleScreen).create(player, function()
		if state and state.Ready then
			callbacks.closeLegacy()
			open("Phone")
		end
	end)
	function api.destroy()
		stopLifestyle()
		Portrait.clear()
		api.close()
		for _, c in connections do
			c:Disconnect()
		end
		gui:Destroy()
	end
	return api
end
return Screens
