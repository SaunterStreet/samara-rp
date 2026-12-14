--!strict
-- Static-data design proposal. Never loaded by the actual game.
local Art = require(script.Parent.Art)
local Map = require(script.Parent.MapView)
local Theory = require(script.Parent.TheoryData)
local Theme = require(script.Parent.UI.Theme)
local E = require(script.Parent.UI.Elements)
local Card = require(script.Parent.UI.Card)
local Button = require(script.Parent.UI.Button)
local Gallery = {}
local C = Theme.Colors
local function text(
	p: Instance,
	s: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number?,
	bold: boolean?,
	color: Color3?
)
	return E.label(
		p,
		s,
		x,
		y,
		w,
		h,
		size or 18,
		color or C.Ink,
		if bold then Theme.Fonts.Strong else Theme.Fonts.Body
	)
end
local function box(p: Instance, x: number, y: number, w: number, h: number, color: Color3?): Frame
	return Card.create(p, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), color)
end
local function action(
	p: Instance,
	label: string,
	x: number,
	y: number,
	w: number,
	callback: (() -> ())?,
	secondary: boolean?
)
	return Button.create(
		p,
		label,
		UDim2.fromOffset(x, y),
		UDim2.fromOffset(w, 48),
		callback or function() end,
		secondary
	)
end
local function iconAction(p: Instance, icon: string, x: number, y: number, callback: (() -> ())?)
	local b = action(p, "", x, y, 48, callback)
	Art.icon(b, icon, 5, 5, 38)
	return b
end
local function header(
	p: Instance,
	icon: string,
	title: string,
	subtitle: string?,
	w: number,
	mobile: boolean
)
	Art.icon(p, icon, 20, 12, 44)
	text(p, title, 74, 10, w - 150, 38, if mobile then 25 else 32, true)
	if subtitle then
		text(p, subtitle, 24, 58, w - 48, 26, 16, false, C.Muted)
	end
end
local function bankCard(p: Instance, index: number, x: number, y: number, w: number)
	local h = w * 0.625
	local image = Art.card(p, index, x, y, w, h)
	E.corner(image, math.min(20, w / 10))
	local ink = if index == 6 or index == 8 then C.Ink else Color3.new(1, 1, 1)
	text(
		image,
		"БЕРЕГ",
		w * 0.08,
		h * 0.08,
		w * 0.7,
		h * 0.22,
		math.max(13, w * 0.072),
		true,
		ink
	)
	if w >= 180 then
		local footer = E.frame(
			image,
			"CardFooter",
			UDim2.fromScale(0.06, 0.71),
			UDim2.fromScale(0.62, 0.22),
			C.Ink
		)
		E.corner(footer, 8)
		local label = text(
			footer,
			"Самара RP",
			0,
			0,
			w * 0.62,
			h * 0.22,
			math.max(14, w * 0.045),
			true,
			Color3.new(1, 1, 1)
		)
		label.TextXAlignment = Enum.TextXAlignment.Center
	end
	return image
end
function Gallery.render(gui: ScreenGui, screen: string, state: any)
	local viewport = workspace.CurrentCamera.ViewportSize
	local mobile = viewport.X / viewport.Y > 1.8 and viewport.Y < 650
	local factor = if mobile then 1 else math.min(viewport.X / 1280, viewport.Y / 720)
	local w, h = viewport.X / factor, viewport.Y / factor
	local root = E.frame(gui, "Canvas", UDim2.new(), UDim2.fromOffset(w, h))
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = factor, root
	local safe = if mobile then 48 else 24
	local function hud(driving: boolean)
		Map.Player = if driving
			then Vector2.new(175, 75)
			elseif screen == "markers" then Vector2.new(-19, 331)
			else Vector2.new(-35, 315)
		local walletW = if mobile then 188 else 230
		local wallet = box(root, safe, 18, walletW, if mobile then 62 else 80)
		Art.icon(wallet, "Money", 8, 5, if mobile then 34 else 42)
		text(wallet, "18 450 ₽", 48, 5, walletW - 58, 30, if mobile then 23 else 29, true)
		Art.icon(wallet, "Level", 10, if mobile then 38 else 45, 22)
		text(wallet, "3", 34, if mobile then 34 else 43, 22, 26, 17, true)
		local progress = E.frame(
			wallet,
			"LevelProgress",
			UDim2.fromOffset(61, if mobile then 44 else 53),
			UDim2.fromOffset(walletW - 78, 8),
			C.Border
		)
		E.corner(progress, 8)
		E.corner(E.frame(progress, "Fill", UDim2.new(), UDim2.fromScale(0.57, 1), C.Accent), 8)
		local taskW = if mobile then math.min(300, w - 2 * safe - walletW - 76) else 390
		local goal =
			box(root, if mobile then safe + walletW + 12 else (w - taskW) / 2, 18, taskW, 48)
		Art.icon(goal, "Passport", 5, 4, 40)
		text(
			goal,
			"Получи паспорт",
			49,
			3,
			taskW - 106,
			42,
			if mobile then 17 else 20,
			true
		)
		text(
			goal,
			tostring(math.round((Map.Goal - Map.Player).Magnitude)) .. " м",
			taskW - 58,
			3,
			52,
			42,
			17,
			true,
			C.Muted
		)
		iconAction(root, "Phone", w - safe - 48, 18, function()
			state:SetAttribute("Screen", "phone")
		end)
		local d = if mobile then 116 else 166
		local radarY = h - d - (if mobile then 118 else 24)
		local forward = workspace.CurrentCamera.CFrame.LookVector
		local heading = math.deg(math.atan2(forward.X, -forward.Z))
		Map.radar(root, safe, radarY, d, if driving then 260 else 115, heading)
		text(
			root,
			"© OpenStreetMap",
			safe + 4,
			radarY + d + 3,
			d + 4,
			16,
			10,
			false,
			Color3.new(1, 1, 1)
		)
		local mb = iconAction(root, "Map", safe + d + 12, radarY + d - 48, function()
			state:SetAttribute("Screen", "map")
		end)
		if not mobile then
			text(mb, "M", 32, 32, 16, 16, 12, true, Color3.new(1, 1, 1))
		end
		if mobile then
			-- Layout reference for Roblox movement/jump safe zones; never interactive.
			local joy = E.frame(
				root,
				"JoystickSafeArea",
				UDim2.fromOffset(safe + 12, h - 98),
				UDim2.fromOffset(80, 80),
				Color3.fromHex("101C2E")
			)
			joy.BackgroundTransparency = 0.72
			E.corner(joy, 80)
			local thumb = E.frame(
				joy,
				"Thumb",
				UDim2.fromOffset(25, 25),
				UDim2.fromOffset(30, 30),
				Color3.new(1, 1, 1)
			)
			thumb.BackgroundTransparency = 0.55
			E.corner(thumb, 30)
		end
		if driving then
			local speed = box(root, w - safe - 153, h - (if mobile then 176 else 112), 153, 90)
			text(speed, "36", 15, 6, 80, 45, 38, true)
			text(speed, "км/ч", 91, 22, 52, 24, 14, true, C.Muted)
			Art.icon(speed, "Fuel", 10, 52, 26)
			text(speed, "11 / 45 л", 41, 50, 100, 24, 15, true)
			local fuel = E.frame(
				speed,
				"FuelBar",
				UDim2.fromOffset(15, 78),
				UDim2.fromOffset(123, 4),
				C.Border
			)
			E.corner(fuel, 4)
			E.corner(E.frame(fuel, "Fill", UDim2.new(), UDim2.fromScale(11 / 45, 1), C.Accent), 4)
			for i, name in { "Exit", "Reset", "Lights", "Indicators", "Belt" } do
				iconAction(root, name, w - safe - (6 - i) * 52, if mobile then 82 else 90)
			end
			if mobile then
				action(root, "Газ", w - safe - 64, h - 68, 64)
				action(root, "Тормоз", w - safe - 158, h - 68, 84, nil, true)
			end
		end
	end
	if screen == "hud-walk" or screen == "hud-drive" or screen == "markers" then
		hud(screen == "hud-drive")
		return
	end
	local veil = E.frame(root, "ModalBackdrop", UDim2.new(), UDim2.fromScale(1, 1), C.Ink)
	veil.BackgroundTransparency, veil.Active = 0.3, true
	local panelW = if mobile then math.min(700, w - safe * 2) else 1000
	local panelH = if mobile then 360 else 600
	local panel = box(root, (w - panelW) / 2, (h - panelH) / 2, panelW, panelH)
	panel.Active = true
	local function close()
		state:SetAttribute("Screen", "hud-walk")
	end
	local closeButton = action(panel, "×", panelW - 62, 10, 48, close, true)
	closeButton.Name = "CloseModal"
	if screen == "map" then
		header(panel, "Map", "Карта Самары", nil, panelW, mobile)
		local mapW = panelW - (if mobile then 178 else 224)
		Map.full(panel, 16, 66, mapW, panelH - 82)
		local legendX = mapW + 30
		text(panel, "МЕСТА", legendX, 70, 148, 26, 15, true, C.Muted)
		for i, row in
			{
				{ "Passport", "Город" },
				{ "Work", "Работа" },
				{ "Dealer", "Транспорт" },
				{ "Shop", "Магазины" },
			}
		do
			local b = action(
				panel,
				row[2],
				legendX,
				102 + (i - 1) * 52,
				if mobile then 130 else 164,
				nil,
				true
			)
			Art.icon(b, row[1], 3, 8, 32)
			local caption = b:FindFirstChild("Caption", true)
			if caption and caption:IsA("TextLabel") then
				caption.Position, caption.Size = UDim2.fromOffset(37, 0), UDim2.new(1, -40, 1, 0)
				caption.TextSize = 15
			end
			b.Activated:Connect(function()
				local category = row[2]
				local mapFrame = panel:FindFirstChild("CityMap")
				if mapFrame then
					mapFrame:SetAttribute(category, mapFrame:GetAttribute(category) == false)
				end
			end)
		end
		if not mobile then
			Art.icon(panel, "Quest", legendX, 334, 34)
			text(panel, "Твоя цель", legendX + 42, 334, 132, 32, 17, true)
			Art.icon(panel, "Map", legendX, 378, 34)
			text(panel, "Твоя метка", legendX + 42, 378, 132, 32, 17, true)
			text(
				panel,
				"Перетащи карту.\nНажми, чтобы поставить метку.",
				legendX,
				449,
				170,
				83,
				17,
				false,
				C.Muted
			)
		end
	elseif screen == "bank" then
		header(panel, "Bank", "Выбери свою карту", nil, panelW, mobile)
		local selected = state:GetAttribute("CardDesign") or 1
		local previewW = if mobile then 226 else 388
		local previewX, previewY = 24, if mobile then 79 else 112
		bankCard(panel, selected, previewX, previewY, previewW)
		text(
			panel,
			Art.Cards[selected],
			previewX,
			previewY + previewW * 0.625 + 8,
			previewW,
			32,
			if mobile then 21 else 26,
			true
		)
		text(
			panel,
			"Твой стиль. Все карты работают одинаково.",
			previewX,
			if mobile then 272 else 436,
			previewW,
			if mobile then 42 else 56,
			if mobile then 14 else 18,
			false,
			C.Muted
		)
		local gx, gy = if mobile then 276 else 456, if mobile then 86 else 121
		local cellW = if mobile then math.floor((panelW - gx - 56) / 5) else 88
		for i, name in Art.Cards do
			local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
			local x, y = gx + col * (cellW + 8), gy + row * (if mobile then 80 else 110)
			local b = Instance.new("TextButton")
			b.Name, b.Text, b.BackgroundTransparency = "CardDesign" .. i, "", 1
			b.Position, b.Size, b.Parent =
				UDim2.fromOffset(x, y), UDim2.fromOffset(cellW, if mobile then 72 else 100), panel
			local image = bankCard(b, i, 0, 0, cellW)
			if i == selected then
				E.stroke(image, C.Accent, 3)
			end
			local caption =
				text(b, name, -3, cellW * 0.625 + 4, cellW + 6, 28, if mobile then 11 else 13, true)
			caption.TextXAlignment = Enum.TextXAlignment.Center
			b.Activated:Connect(function()
				state:SetAttribute("CardDesign", i)
			end)
		end
		action(panel, "Получить карту", gx, panelH - 72, panelW - gx - 24)
	elseif screen == "theory" then
		local index = math.clamp(state:GetAttribute("TheoryIndex") or 1, 1, #Theory)
		local question = Theory[index]
		header(panel, "School", "Теория · " .. index .. " из 10", nil, panelW, mobile)
		local imageW = if mobile then 224 else 420
		local imageY = if mobile then 84 else 108
		local image = Art.theory(panel, index, 24, imageY, imageW, imageW * 0.625)
		E.corner(image, 18)
		text(panel, question.Topic, 24, 54, imageW, 26, if mobile then 17 else 22, true, C.Muted)
		local rx = imageW + 48
		local rw = panelW - rx - 24
		text(
			panel,
			question.Question,
			rx,
			if mobile then 63 else 84,
			rw,
			if mobile then 70 else 105,
			if mobile then 19 else 26,
			true
		)
		for i, answer in question.Answers do
			local y = (if mobile then 139 else 212) + (i - 1) * (if mobile then 52 else 83)
			local b = action(panel, answer, rx, y, rw, function()
				state:SetAttribute("Answer", i)
			end, true)
			local cap = b:FindFirstChild("Caption", true)
			if cap and cap:IsA("TextLabel") then
				cap.TextSize = if mobile then 16 else 20
			end
			if
				state:GetAttribute("Answer")
				and (state:GetAttribute("Answer") == i or i == question.Correct)
			then
				local face = b:FindFirstChild("Face")
				local stroke = face and face:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color, stroke.Thickness =
						if i == question.Correct then C.Success else C.Danger, 3
				end
			end
		end
		local selected = state:GetAttribute("Answer")
		if selected then
			local feedback = box(
				panel,
				24,
				if mobile then 231 else 395,
				imageW,
				if mobile then 89 else 124,
				if selected == question.Correct then C.SuccessSoft else C.WarningSoft
			)
			text(
				feedback,
				if selected == question.Correct then "Верно!" else "Разберёмся",
				12,
				4,
				imageW - 24,
				26,
				19,
				true,
				if selected == question.Correct then C.Success else C.Warning
			)
			text(
				feedback,
				question.Explanation,
				12,
				31,
				imageW - 24,
				if mobile then 55 else 78,
				if mobile then 14 else 19
			)
		else
			text(
				panel,
				"Выбери один ответ.\nМожно ошибиться дважды.",
				24,
				if mobile then 237 else 409,
				imageW,
				70,
				if mobile then 15 else 19,
				false,
				C.Muted
			)
		end
		if selected then
			action(panel, "Дальше", rx, if mobile then 303 else panelH - 76, rw, function()
				state:SetAttribute("TheoryIndex", index % 10 + 1)
				state:SetAttribute("Answer", nil)
			end)
		end
	elseif screen == "transport" then
		header(panel, "Dealer", "Мой транспорт", nil, panelW, mobile)
		local rowH = if mobile then 109 else 181
		for i, row in
			{
				{ "Dealer", "Волна Классик", "На парковке · 140 м" },
				{
					"Courier",
					"Городской мопед",
					"Подарок за 10 доставок",
				},
			}
		do
			local y = (if mobile then 71 else 102) + (i - 1) * (rowH + 14)
			local card = box(panel, 20, y, panelW - 40, rowH, C.AccentSoft)
			Art.icon(card, row[1], 10, 13, if mobile then 64 else 104)
			local left = if mobile then 88 else 140
			text(card, row[2], left, 8, panelW - left - 62, 34, if mobile then 22 else 29, true)
			text(
				card,
				row[3],
				left,
				40,
				panelW - left - 62,
				25,
				if mobile then 14 else 18,
				false,
				C.Muted
			)
			local bx = if mobile then panelW - 365 else panelW - 416
			action(
				card,
				"Подогнать",
				bx,
				if mobile then 56 else 101,
				if mobile then 128 else 164
			)
			action(
				card,
				"Эвакуация · 500 ₽",
				bx + (if mobile then 137 else 180),
				if mobile then 56 else 101,
				if mobile then 164 else 188,
				nil,
				true
			)
		end
		if not mobile then
			text(
				panel,
				"Подогнать — бесплатно. Пустой транспорт вернётся в гараж через 5 минут.",
				28,
				520,
				panelW - 56,
				48,
				18,
				false,
				C.Muted
			)
		end
	elseif screen == "phone" then
		header(
			panel,
			"Phone",
			"Твой телефон",
			"Всё нужное — под рукой",
			panelW,
			mobile
		)
		for i, row in
			{
				{ "Passport", "Документы" },
				{ "Bank", "Кошелёк" },
				{ "Dealer", "Мой транспорт" },
				{ "Map", "Карта" },
				{ "Work", "Работа" },
				{ "Home", "Дом · скоро" },
			}
		do
			local cols = 3
			local cellW = (panelW - 64) / cols
			local x, y =
				24 + (i - 1) % cols * (cellW + 8),
				(if mobile then 91 else 113) + math.floor((i - 1) / cols) * (if mobile
					then 113
					else 198)
			local card = box(panel, x, y, cellW - 8, if mobile then 101 else 174, C.AccentSoft)
			local s = if mobile then 56 else 104
			Art.icon(card, row[1], (cellW - 8 - s) / 2, 4, s)
			local label = text(
				card,
				row[2],
				4,
				if mobile then 65 else 118,
				cellW - 16,
				30,
				if mobile then 16 else 23,
				true
			)
			label.TextXAlignment = Enum.TextXAlignment.Center
			local b = Instance.new("TextButton")
			b.Text, b.BackgroundTransparency, b.Size, b.Parent = "", 1, UDim2.fromScale(1, 1), card
			b.Activated:Connect(function()
				state:SetAttribute(
					"Screen",
					({ "passport", "bank", "transport", "map", "job", "phone" })[i]
				)
			end)
		end
	elseif screen == "passport" then
		header(panel, "Passport", "Твой паспорт", nil, panelW, mobile)
		local book = box(
			panel,
			24,
			if mobile then 72 else 108,
			panelW - 48,
			if mobile then 210 else 354,
			Color3.fromHex("EFE5D4")
		)
		local half = (panelW - 48) / 2
		E.frame(
			book,
			"Spine",
			UDim2.fromOffset(half - 2, 12),
			UDim2.fromOffset(4, if mobile then 186 else 330),
			Color3.fromHex("C4AB8B")
		)
		local Avatar = require(script.Parent.UI.AvatarPortrait)
		local player = game.Players.LocalPlayer
		Avatar.capture(player)
		Avatar.create(
			book,
			UDim2.fromOffset(22, 20),
			UDim2.fromOffset(if mobile then 105 else 190, if mobile then 133 else 238),
			player.UserId,
			{}
		)
		text(
			book,
			"САМАРА",
			if mobile then 140 else 232,
			22,
			half - (if mobile then 152 else 240),
			31,
			if mobile then 19 else 25,
			true
		)
		text(
			book,
			"Игровой документ",
			22,
			if mobile then 164 else 283,
			half - 44,
			30,
			if mobile then 15 else 20,
			true,
			C.Muted
		)
		text(
			book,
			"МАКСИМ\nВОЛЖСКИЙ",
			half + 24,
			24,
			half - 48,
			if mobile then 67 else 100,
			if mobile then 23 else 34,
			true
		)
		text(
			book,
			"Дата рождения · 12.06.2002\nСерия · СМ   Номер · 024183\nВымышленные данные",
			half + 24,
			if mobile then 100 else 166,
			half - 48,
			if mobile then 88 else 140,
			if mobile then 14 else 20,
			false,
			C.Muted
		)
		action(panel, "Показать рядом", panelW - 236, panelH - 58, 212)
	elseif screen == "job" then
		header(panel, "Courier", "Курьер на мопеде", nil, panelW, mobile)
		Art.icon(panel, "Courier", 28, if mobile then 76 else 125, if mobile then 145 else 260)
		local x = if mobile then 192 else 344
		text(
			panel,
			"Доставляй посылки по городу",
			x,
			if mobile then 83 else 122,
			panelW - x - 30,
			65,
			if mobile then 23 else 34,
			true
		)
		text(
			panel,
			"Забери посылку → отвези по адресу.\nМопед для смены уже ждёт.",
			x,
			if mobile then 153 else 220,
			panelW - x - 30,
			if mobile then 55 else 94,
			if mobile then 16 else 23
		)
		text(
			panel,
			"≈ 300 ₽ за доставку",
			x,
			if mobile then 216 else 350,
			panelW - x - 30,
			38,
			if mobile then 23 else 32,
			true,
			C.Success
		)
		text(
			panel,
			"10 доставок — и свой мопед!",
			x,
			if mobile then 251 else 401,
			panelW - x - 30,
			30,
			if mobile then 16 else 22,
			true,
			C.Muted
		)
		action(
			panel,
			"Начать смену",
			panelW - (if mobile then 268 else 342),
			panelH - 60,
			if mobile then 244 else 318
		)
	elseif screen == "car" then
		header(panel, "Dealer", "Волна Классик", nil, panelW, mobile)
		text(panel, "Классический седан", 28, 58, 400, 28, 18, false, C.Muted)
		Art.icon(panel, "Dealer", 34, if mobile then 91 else 137, if mobile then 160 else 300)
		local x = if mobile then 226 else 420
		text(
			panel,
			"15 000 ₽",
			x,
			if mobile then 74 else 104,
			panelW - x - 24,
			48,
			if mobile then 32 else 46,
			true
		)
		for i, row in
			{
				{ "Dealer", "Скорость", "70 км/ч" },
				{ "Reset", "0–60", "8,8 с" },
				{ "Player", "Места", "5" },
				{ "Fuel", "Расход", "8 л / 100 км" },
			}
		do
			local cw = (panelW - x - 34) / 2
			local sx, sy =
				x + (i - 1) % 2 * (cw + 10),
				(if mobile then 128 else 182)
					+ math.floor((i - 1) / 2) * (if mobile then 59 else 96)
			local tile = box(panel, sx, sy, cw, if mobile then 51 else 83, C.AccentSoft)
			Art.icon(tile, row[1], 4, 5, if mobile then 38 else 52)
			text(
				tile,
				row[2],
				if mobile then 46 else 67,
				3,
				cw - 48,
				22,
				if mobile then 12 else 15,
				false,
				C.Muted
			)
			text(
				tile,
				row[3],
				if mobile then 46 else 67,
				22,
				cw - 48,
				27,
				if mobile then 17 else 22,
				true
			)
		end
		for i, color in { Color3.fromHex("55776A"), C.Accent, C.Coral, C.Sun } do
			local swatch = E.frame(
				panel,
				"Paint",
				UDim2.fromOffset(32 + (i - 1) * 50, panelH - 64),
				UDim2.fromOffset(40, 40),
				color
			)
			E.corner(swatch, 40)
			if i == 1 then
				E.stroke(swatch, C.Ink, 3)
			end
		end
		action(panel, "Тест-драйв", x, panelH - 60, (panelW - x - 34) / 2, nil, true)
		action(
			panel,
			"Купить",
			x + (panelW - x - 34) / 2 + 10,
			panelH - 60,
			(panelW - x - 34) / 2
		)
	elseif screen == "reward" then
		header(panel, "Quest", "Награда!", nil, panelW, mobile)
		Art.icon(
			panel,
			"Courier",
			if mobile then 45 else 95,
			if mobile then 85 else 134,
			if mobile then 160 else 285
		)
		local x = if mobile then 244 else 470
		text(
			panel,
			"Твой первый мопед",
			x,
			if mobile then 83 else 139,
			panelW - x - 32,
			66,
			if mobile then 29 else 41,
			true
		)
		text(
			panel,
			"10 доставок позади. Так держать!",
			x,
			if mobile then 151 else 230,
			panelW - x - 32,
			58,
			if mobile then 18 else 24
		)
		Art.icon(panel, "Money", x, if mobile then 216 else 330, 40)
		text(
			panel,
			"+500 ₽",
			x + 50,
			if mobile then 213 else 330,
			230,
			43,
			if mobile then 27 else 34,
			true,
			C.Success
		)
		action(panel, "Забрать", x, panelH - 66, panelW - x - 32)
	elseif screen == "icons" then
		header(panel, "Quest", "Один стиль · 24 иконки", nil, panelW, mobile)
		for i, name in Art.Names do
			local cellW = (panelW - 48) / 6
			local x, y =
				24 + (i - 1) % 6 * cellW,
				70 + math.floor((i - 1) / 6) * (if mobile then 65 else 122)
			Art.icon(panel, name, x, y, 48)
			Art.icon(panel, name, x + 51, y + 8, 32)
			text(panel, name, x, y + 47, cellW - 5, 20, if mobile then 11 else 14, true)
		end
	else
		header(panel, "Quest", "Выбери макет", nil, panelW, mobile)
	end
end
return Gallery
