--!strict
local Workspace = game:GetService("Workspace")
-- Static layouts only. Intentionally outside default.project.json.
local UI = script.Parent.UI
local Theme = require(UI.Theme)
local E = require(UI.Elements)
local Icon = require(UI.Icon)
local Button = require(UI.Button)
local Card = require(UI.Card)
local Progress = require(UI.ProgressBar)
local Modal = require(UI.Modal)
local Toast = require(UI.Toast)
local HUD = require(UI.HUDWidgets)
local WorldMarker = require(UI.WorldMarker)
local Art = require(script.Parent.Art)
local Motion = require(UI.Motion)
local TweenService = game:GetService("TweenService")
local Gallery = {}
local C = Theme.Colors
local F = Theme.Fonts
local pages = {
	"hud",
	"quest",
	"passport",
	"passport-ready",
	"bank-queue",
	"bank-design",
	"bank-issued",
	"job",
	"theory",
	"car",
	"markers",
	"reward",
	"type",
}
local titles = {
	reward = "Маленький шаг — большая награда!",
	type = "Шрифт и категории · раунд 2",
	hud = "Всё важное — под рукой",
	quest = "Первый шаг в новом городе",
	passport = "Стань жителем Самары",
	["passport-ready"] = "Добро пожаловать домой",
	["bank-queue"] = "Твой первый банковский счёт",
	["bank-design"] = "Карта с твоим характером",
	["bank-issued"] = "Всё готово к новой жизни",
	job = "Первая работа — на твой выбор",
	theory = "Учиться легко, когда всё понятно",
	car = "Твоя первая машина",
	markers = "Город подскажет, куда идти",
}

local function label(
	p: Instance,
	t: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number?,
	color: Color3?,
	font: Font?
): TextLabel
	return E.label(p, t, x, y, w, h, size, color, font)
end
local function action(
	p: Instance,
	t: string,
	x: number,
	y: number,
	w: number,
	callback: (() -> ())?,
	secondary: boolean?
): TextButton
	return Button.create(p, t, UDim2.fromOffset(x, y), UDim2.fromOffset(w, 52), callback, secondary)
end
local function field(
	p: Instance,
	title: string,
	value: string,
	x: number,
	y: number,
	w: number
): TextBox
	label(p, title, x, y, w, 22, 14, C.Muted, F.Strong)
	local box = Instance.new("TextBox")
	box.Name, box.Position, box.Size =
		"FictionalName", UDim2.fromOffset(x, y + 26), UDim2.fromOffset(w, 48)
	box.BackgroundColor3, box.BorderSizePixel, box.Text = C.Canvas, 0, value
	box.FontFace, box.TextSize, box.TextColor3 = F.Body, 18, C.Ink
	box.TextXAlignment, box.ClearTextOnFocus = Enum.TextXAlignment.Left, false
	box.PlaceholderText, box.Parent = "Вымышленное имя", p
	E.corner(box, 12)
	E.stroke(box)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 14)
	pad.Parent = box
	return box
end
local function stepper(
	p: Instance,
	values: { string },
	selected: number,
	x: number,
	y: number,
	w: number
)
	local each = w / #values
	for i, title in values do
		local complete = i < selected
		local color = if i <= selected then C.Accent else C.Muted
		local circle = E.frame(
			p,
			"Step",
			UDim2.fromOffset(x + (i - 1) * each, y),
			UDim2.fromOffset(24, 24),
			if i <= selected then C.AccentSoft else C.Disabled
		)
		E.corner(circle, 12)
		if complete then
			Icon.create(circle, "Check", 4, 4, 16, C.Accent)
		else
			local n = label(circle, tostring(i), 0, 0, 24, 24, 13, color, F.Strong)
			n.TextXAlignment = Enum.TextXAlignment.Center
		end
		label(p, title, x + 32 + (i - 1) * each, y, each - 36, 24, 14, color, F.Strong)
	end
end
local function bankCard(
	p: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	variant: number
): Frame
	local background = ({ C.ButtonAccent, Theme.Categories.Shops, C.Sun })[variant]
	local ink = if variant == 3 then C.Ink else Color3.new(1, 1, 1)
	local card = E.frame(p, "BankCard", UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), background)
	E.corner(card, if w < 180 then 12 else 20)
	E.stroke(card, background:Lerp(C.Ink, 0.2), 2)
	local mini = w < 180
	card.BackgroundColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(background:Lerp(Color3.new(1, 1, 1), 0.08), background)
	g.Rotation = 90
	g.Parent = card
	if variant == 1 then
		for i = 1, 3 do
			E.line(
				card,
				Vector2.new(w * 0.5, h * 0.22 + i * 8),
				Vector2.new(w - 12, h * 0.16 + i * 8),
				C.AccentSoft,
				if mini then 2 else 4
			)
		end
	elseif variant == 2 then
		local moon = E.frame(
			card,
			"Moon",
			UDim2.fromOffset(w * 0.62, h * 0.2),
			UDim2.fromOffset(h * 0.32, h * 0.32),
			Color3.fromHex("EAD7FF")
		)
		E.corner(moon, 999)
		Icon.create(card, "Star", w * 0.48, h * 0.16, if mini then 10 else 24, C.Sun)
	else
		Icon.create(card, "Star", w * 0.62, h * 0.14, if mini then 24 else 62, C.Ink)
	end
	label(
		card,
		if mini then "САМАРА" else "САМАРА БАНК",
		if mini then 10 else 20,
		if mini then 7 else 16,
		w - 20,
		if mini then 16 else 28,
		if mini then 10 else 18,
		ink,
		F.Heading
	)
	local chip = E.frame(
		card,
		"Chip",
		UDim2.fromOffset(if mini then 10 else 22, h * 0.48),
		UDim2.fromOffset(if mini then 16 else 32, if mini then 12 else 24),
		Color3.fromHex("FFE5A3")
	)
	E.corner(chip, 4)
	label(
		card,
		if mini then "2048" else "•••• 2048",
		if mini then 10 else 20,
		h - (if mini then 22 else 42),
		w - 20,
		24,
		if mini then 11 else 18,
		ink,
		F.Numbers
	)
	return card
end
local function routePicture(p: Instance, x: number, y: number, w: number, h: number)
	local f = E.frame(
		p,
		"RoadSituation",
		UDim2.fromOffset(x, y),
		UDim2.fromOffset(w, h),
		Color3.fromHex("DCE9DF")
	)
	E.corner(f, 18)
	local road = E.frame(
		f,
		"Road",
		UDim2.fromScale(0.23, 0),
		UDim2.fromScale(0.54, 1),
		Color3.fromHex("657883")
	)
	for n = 0, 4 do
		E.frame(
			road,
			"Lane",
			UDim2.new(0.5, -1, 0, n * h / 4),
			UDim2.fromOffset(2, h / 7),
			C.Surface
		)
	end
	E.frame(road, "StopLine", UDim2.fromScale(0.54, 0.40), UDim2.new(0.43, 0, 0, 5), C.Surface)
	for n = 0, 4 do
		E.frame(
			road,
			"Crossing",
			UDim2.fromScale(0.02 + n * 0.2, 0.25),
			UDim2.new(0.11, 0, 0, 16),
			C.Surface
		)
	end
	local car =
		E.frame(f, "YourCar", UDim2.fromScale(0.56, 0.61), UDim2.fromScale(0.14, 0.23), C.Accent)
	E.corner(car, 8)
	E.frame(
		car,
		"Windshield",
		UDim2.fromScale(0.1, 0.15),
		UDim2.fromScale(0.8, 0.22),
		Color3.fromHex("CAE8E4")
	)
	E.frame(
		car,
		"RearWindow",
		UDim2.fromScale(0.1, 0.65),
		UDim2.fromScale(0.8, 0.13),
		Color3.fromHex("CAE8E4")
	)
	local signal =
		E.frame(f, "TrafficLight", UDim2.fromScale(0.80, 0.15), UDim2.fromOffset(24, 68), C.Ink)
	E.corner(signal, 9)
	for i = 1, 3 do
		local dot = E.frame(
			signal,
			"Signal",
			UDim2.fromOffset(6, 7 + (i - 1) * 19),
			UDim2.fromOffset(12, 12),
			if i == 1 then Color3.fromHex("FA6971") else C.Muted
		)
		E.corner(dot, 6)
	end
	local title = label(f, "ТВОЯ МАШИНА", 8, h - 26, w - 16, 20, 12, C.Ink, F.Strong)
	title.TextXAlignment = Enum.TextXAlignment.Center
end
local function minimap(parent: Instance, x: number, y: number, w: number, h: number)
	local f = Card.create(parent, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), C.AccentSoft)
	f.ClipsDescendants = true
	for i = 1, 4 do
		local road = E.frame(
			f,
			"MapStreet",
			UDim2.fromOffset(8, 8 + i * (h - 24) / 5),
			UDim2.fromOffset(w - 16, 8),
			C.Surface
		)
		road.Rotation = 0
	end
	for i = 1, 3 do
		local road = E.frame(
			f,
			"MapStreet",
			UDim2.fromOffset(i * (w - 16) / 4, 8),
			UDim2.fromOffset(8, h - 16),
			C.Surface
		)
		road.Rotation = 0
	end
	E.line(f, Vector2.new(w * 0.25, h * 0.8), Vector2.new(w * 0.48, h * 0.49), C.Accent, 5)
	E.line(f, Vector2.new(w * 0.48, h * 0.49), Vector2.new(w * 0.8, h * 0.38), C.Accent, 5)
	Icon.create(f, "Pin", w * 0.8 - 12, h * 0.38 - 22, 24, C.Accent)
	local dot = E.frame(
		f,
		"Player",
		UDim2.fromOffset(w * 0.25 - 6, h * 0.8 - 6),
		UDim2.fromOffset(12, 12),
		C.Accent
	)
	E.corner(dot, 6)
	E.stroke(dot, C.Surface, 3)
	if w > 130 then
		E.pill(f, "Карта · макет", 8, 8, 112, C.Muted, C.Surface)
	end
end

function Gallery.start(player: Player, host: Instance): () -> ()
	assert(game:GetService("RunService"):IsStudio(), "UI review is Studio-only")
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn =
		"SamaraUIReview", 1000, true, false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local screenIndex = 1
	local assets = host:FindFirstChild("ArtAssets")
	assert(assets, "Review assets missing")
	local appearanceDeadline = os.clock() + 10
	while not player:HasAppearanceLoaded() and os.clock() < appearanceDeadline do
		task.wait(0.1)
	end
	Art.captureAvatar(player, assets)
	local scene, camera, anchors = Art.world(workspace, assets)
	local previousCamera = Workspace.CurrentCamera
	Workspace.CurrentCamera = camera
	local reviewFrame = camera.CFrame
	local runService = game:GetService("RunService")
	runService:BindToRenderStep(
		"SamaraUIReviewCamera",
		Enum.RenderPriority.Camera.Value + 1,
		function()
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = reviewFrame
		end
	)
	local markers: { BillboardGui } = {}
	local connections: { RBXScriptConnection } = {}
	local render: () -> ()
	local function go(name: string)
		local index = table.find(pages, name)
		if index then
			screenIndex = index
			host:SetAttribute("Screen", name)
		end
	end
	local function note(value: string)
		Toast.create(gui:FindFirstChild("DesignCanvas") or gui, value, 2.5)
	end
	render = function()
		for _, v in gui:GetChildren() do
			v:Destroy()
		end
		local size = camera.ViewportSize
		local mobile = size.Y < 600
		local layoutScale = if mobile then 1 else math.min(size.X / 1280, size.Y / 720)
		local sw, sh = math.max(size.X / layoutScale, 640), math.max(size.Y / layoutScale, 320)
		local canvas =
			E.frame(gui, "DesignCanvas", UDim2.fromOffset(0, 0), UDim2.fromOffset(sw, sh))
		local scale = Instance.new("UIScale")
		scale.Name, scale.Scale, scale.Parent = "ViewportScale", layoutScale, canvas
		local p = if mobile then 12 else 32
		local page = host:GetAttribute("Screen") or pages[screenIndex]
		for _, m in markers do
			m:Destroy()
		end
		table.clear(markers)
		if page == "markers" then
			markers = {
				WorldMarker.create(anchors[1], "Book", "Вход", "35 м", 14, mobile),
				WorldMarker.create(anchors[2], "Briefcase", "Работа", "60 м", 14, mobile),
				WorldMarker.create(anchors[3], "Car", "Твоя машина", "12 м", 14, mobile),
			}
		end
		local isWorld = page == "hud" or page == "markers"
		local bg = E.frame(
			canvas,
			"Canvas",
			UDim2.fromScale(0, 0),
			UDim2.fromScale(1, 1),
			if isWorld then nil else C.Canvas
		)
		if not isWorld then
			local wash = Instance.new("UIGradient")
			wash.Color = ColorSequence.new(C.Canvas, Color3.fromHex("FFF3D6"))
			wash.Rotation = 65
			wash.Parent = bg
			local orb = E.frame(
				bg,
				"SunnyCorner",
				UDim2.fromOffset(sw - 180, -70),
				UDim2.fromOffset(280, 280),
				C.Sun
			)
			orb.BackgroundTransparency = 0.7
			E.corner(orb, 999)
			local cloud = E.frame(
				bg,
				"BlueCorner",
				UDim2.fromOffset(-90, sh - 130),
				UDim2.fromOffset(260, 260),
				C.Accent
			)
			cloud.BackgroundTransparency = 0.9
			E.corner(cloud, 999)
			label(
				bg,
				"САМАРА RP",
				p,
				if mobile then 10 else 30,
				160,
				30,
				if mobile then 20 else 23,
				C.Accent,
				F.Heading
			)
		end
		local title = titles[page] or "Samara RP"
		if not isWorld then
			label(
				bg,
				title,
				if mobile then 190 else 230,
				if mobile then 10 else 30,
				sw - 420,
				30,
				if mobile then 16 else 19,
				C.Muted,
				F.Strong
			)
		end

		if page == "hud" or page == "markers" then
			if page == "hud" then
				HUD.summary(
					bg,
					p,
					if mobile then 12 else 28,
					mobile,
					host:GetAttribute("Capture") ~= true
				)
				local qw = if mobile then 288 else 370
				HUD.quest(
					bg,
					(sw - qw) / 2 + (if mobile then 10 else 0),
					if mobile then 12 else 28,
					qw,
					mobile
				)
				local mw, mh = if mobile then 96 else 172, if mobile then 72 else 124
				minimap(bg, p, if mobile then 72 else sh - mh - 28, mw, mh)
				local phone = Button.create(
					bg,
					"",
					UDim2.fromOffset(
						sw - (if mobile then 60 else 92),
						if mobile then 12 else sh - 92
					),
					UDim2.fromOffset(if mobile then 48 else 64, if mobile then 48 else 64),
					function()
						note("Телефон — следующий шаг")
					end
				)
				phone.Name = "PhoneButton"
				local face = phone:FindFirstChild("Face") :: Frame
				local depth = phone:FindFirstChild("Depth") :: Frame
				for _, v in { face, depth } do
					for _, c in v:GetChildren() do
						if c:IsA("UICorner") then
							c.CornerRadius = UDim.new(1, 0)
						end
					end
				end
				phone.BackgroundColor3 = Theme.Categories.Shops
				Icon.create(
					face,
					"Phone",
					if mobile then 10 else 15,
					if mobile then 10 else 15,
					if mobile then 28 else 34,
					C.Surface
				)
				if not mobile then
					local tip =
						Card.create(bg, UDim2.new(0.5, -150, 1, -86), UDim2.fromOffset(300, 52))
					Icon.create(tip, "Arrow", 14, 14, 24)
					label(
						tip,
						"Через 120 м · прямо",
						50,
						4,
						238,
						44,
						18,
						C.Ink,
						F.Strong
					)
				end
			else
				local hint =
					Card.create(bg, UDim2.new(0.5, -190, 1, -90), UDim2.fromOffset(380, 56))
				Icon.create(hint, "Pin", 16, 16, 24)
				label(
					hint,
					"Подойди к метке — появится действие",
					52,
					6,
					312,
					44,
					16
				)
			end
		else
			local cw = if mobile then math.min(sw - 88, 930) else 1100
			local ch = if mobile then math.min(sh - 82, 330) else 570
			local x, y = (sw - cw) / 2, if mobile then 54 else 102
			local shell: Frame
			if page == "quest" then
				shell = select(1, Modal.create(bg, Vector2.new(cw, ch)))
			else
				shell = Card.create(bg, UDim2.fromOffset(x, y), UDim2.fromOffset(cw, ch))
			end
			local pad = if mobile then 20 else 40
			local left = if mobile then math.floor(cw * 0.40) else 460
			local rightX = left + pad
			local rightW = cw - rightX - pad
			local h1 = if mobile then 24 else 34
			local body = if mobile then 16 else 18
			local top = if mobile then 18 else 40
			local bottom = ch - pad - 52
			if page ~= "quest" then
				Motion.enter(shell, host:GetAttribute("ReducedMotion") == true)
			end

			if page == "reward" then
				Motion.confetti(shell, host:GetAttribute("Capture") == true)
				local ix = if mobile then (left - 112) / 2 else cw / 2 - 70
				Icon.create(
					shell,
					"Trophy",
					ix,
					if mobile then 50 else 24,
					if mobile then 112 else 140
				)
				local tx, tw = if mobile then rightX else 0, if mobile then rightW else cw
				local headline = label(
					shell,
					"Награда!",
					tx,
					if mobile then top else 174,
					tw,
					if mobile then 48 else 68,
					if mobile then 34 else 48,
					C.Ink,
					F.Heading
				)
				headline.TextXAlignment = Enum.TextXAlignment.Center
				local sub = label(
					shell,
					"Первый шаг сделан!",
					tx,
					if mobile then top + 48 else 246,
					tw,
					28,
					if mobile then 17 else 22,
					C.Muted,
					F.Strong
				)
				sub.TextXAlignment = Enum.TextXAlignment.Center
				local ry = if mobile then top + 92 else 304
				local rw = if mobile then rightW else 270
				local rx = if mobile then rightX else cw / 2 - rw - 8
				local cash = Card.create(
					shell,
					UDim2.fromOffset(rx, ry),
					UDim2.fromOffset(rw, if mobile then 56 else 84),
					C.WarningSoft
				)
				Icon.create(
					cash,
					"Wallet",
					12,
					if mobile then 12 else 22,
					if mobile then 30 else 40
				)
				local value = label(
					cash,
					"+1 250 ₽",
					if mobile then 52 else 68,
					4,
					rw - 68,
					if mobile then 48 else 76,
					if mobile then 28 else 34,
					C.Ink,
					F.Numbers
				)
				Motion.count(value, 0, 1250, function(n: number): string
					return "+"
						.. (if n >= 1000
							then tostring(math.floor(n / 1000)) .. " " .. string.format(
								"%03d",
								n % 1000
							)
							else tostring(n))
						.. " ₽"
				end, host:GetAttribute("Capture") == true)
				local level = Card.create(
					shell,
					UDim2.fromOffset(
						if mobile then rx else cw / 2 + 8,
						if mobile then ry + 66 else ry
					),
					UDim2.fromOffset(rw, if mobile then 48 else 84),
					C.SuccessSoft
				)
				Icon.create(level, "Star", 12, if mobile then 10 else 22, if mobile then 28 else 40)
				label(
					level,
					"+1 уровень · 3",
					if mobile then 52 else 68,
					4,
					rw - 64,
					if mobile then 40 else 76,
					if mobile then 22 else 28,
					C.Ink,
					F.Heading
				)
				local collect = action(
					shell,
					"Забрать",
					if mobile then rightX else cw / 2 - 170,
					bottom,
					if mobile then rightW else 340,
					function()
						note(
							"Награда в макете — без изменения профиля"
						)
					end
				)
				collect.BackgroundColor3, collect.TextColor3 = C.Sun, C.Ink
			elseif page == "type" then
				label(
					shell,
					"NUNITO BLACK · 900",
					pad,
					top,
					cw - pad * 2,
					24,
					14,
					C.AccentEdge,
					F.Strong
				)
				label(
					shell,
					"Привет, Самара!",
					pad,
					top + 34,
					cw - pad * 2,
					if mobile then 50 else 80,
					if mobile then 34 else 54,
					C.Ink,
					F.Heading
				)
				label(
					shell,
					"Aa Яя Ёё Жж Щщ · 12 450 ₽",
					pad,
					top + (if mobile then 88 else 128),
					cw - pad * 2,
					44,
					if mobile then 23 else 36,
					C.Ink,
					F.Numbers
				)
				label(
					shell,
					"NUNITO REGULAR · 400",
					pad,
					top + (if mobile then 140 else 234),
					cw - pad * 2,
					24,
					14,
					C.Muted,
					F.Strong
				)
				label(
					shell,
					"Ёжик, Щука и новый житель Самары. Понятно с первого взгляда.",
					pad,
					top + (if mobile then 166 else 272),
					cw - pad * 2,
					44,
					if mobile then 17 else 24,
					C.Ink,
					F.Body
				)
				local items = { "Book", "Briefcase", "Car", "Phone", "Wallet" }
				for i, kind in items do
					Icon.create(
						shell,
						kind,
						pad + (i - 1) * (if mobile then 64 else 100),
						ch - pad - (if mobile then 40 else 64),
						if mobile then 40 else 64
					)
				end
			elseif page == "quest" then
				Art.viewport(shell, assets, "Avatar", pad, pad, left - pad * 2, ch - pad * 2)
				E.pill(shell, "ГЛАВА 01 · ПРИБЫТИЕ", rightX, top, 212)
				label(
					shell,
					"Твой город.\nТвоя история.",
					rightX,
					top + 42,
					rightW,
					if mobile then 68 else 100,
					h1,
					C.Ink,
					F.Heading
				)
				label(
					shell,
					"Начни с игрового паспорта —\nон откроет новые возможности.",
					rightX,
					top + (if mobile then 110 else 152),
					rightW,
					50,
					body,
					C.Muted
				)
				local dy = if mobile then top + 167 else 304
				Icon.create(shell, "Book", rightX, dy, 24, C.Accent)
				label(
					shell,
					"Паспортный стол  ·  120 м",
					rightX + 36,
					dy - 3,
					rightW - 36,
					30,
					body,
					C.Ink,
					F.Strong
				)
				action(shell, "Показать путь  →", rightX, bottom, rightW, function()
					go("hud")
				end)
			elseif page == "passport" then
				Art.viewport(shell, assets, "Avatar", pad, pad, left - pad * 2, ch - pad * 2)
				E.pill(
					shell,
					"ФОТО ТВОЕГО АВАТАРА",
					pad + 16,
					ch - pad - 50,
					212,
					C.Accent,
					C.Surface
				)
				stepper(shell, { "Имя", "Фото", "Паспорт" }, 1, rightX, top, rightW)
				label(
					shell,
					"Как тебя зовут?",
					rightX,
					top + 36,
					rightW,
					42,
					h1,
					C.Ink,
					F.Heading
				)
				label(
					shell,
					"Придумай имя своего персонажа",
					rightX,
					top + 80,
					rightW,
					28,
					body,
					C.Muted
				)
				local fy = top + (if mobile then 111 else 145)
				field(shell, "Имя", "Миша", rightX, fy, (rightW - 12) / 2)
				field(
					shell,
					"Фамилия",
					"Ветров",
					rightX + (rightW + 12) / 2,
					fy,
					(rightW - 12) / 2
				)
				label(
					shell,
					"Только вымышленные данные",
					rightX,
					fy + 78,
					rightW,
					24,
					14,
					C.Muted
				)
				action(
					shell,
					"Сфотографироваться",
					rightX,
					bottom,
					rightW,
					function()
						Art.captureAvatar(player, assets)
						host:SetAttribute("PhotoTaken", true)
						local flash = E.frame(
							gui,
							"PhotoFlash",
							UDim2.fromScale(0, 0),
							UDim2.fromScale(1, 1),
							Color3.new(1, 1, 1)
						)
						flash.ZIndex = 50
						local t = TweenService:Create(
							flash,
							TweenInfo.new(0.2),
							{ BackgroundTransparency = 1 }
						)
						t:Play()
						task.delay(0.2, function()
							if host.Parent then
								go("passport-ready")
							end
						end)
					end
				)
			elseif page == "passport-ready" then
				label(
					shell,
					"Твой первый документ!",
					pad,
					top,
					cw - pad * 2 - 182,
					42,
					h1,
					C.Ink,
					F.Heading
				)
				E.pill(shell, "ЖИТЕЛЬ САМАРЫ", cw - pad - 172, top + 6, 172)
				local by, bh = top + 60, ch - top - 60 - pad - 68
				local book = E.frame(
					shell,
					"PassportBook",
					UDim2.fromOffset(pad, by),
					UDim2.fromOffset(cw - pad * 2, bh),
					C.AccentEdge
				)
				E.corner(book, 18)
				local bw = cw - pad * 2
				local half = bw / 2
				local leftPage = E.frame(
					book,
					"LeftPage",
					UDim2.fromOffset(5, 5),
					UDim2.fromOffset(half - 9, bh - 10),
					Color3.fromHex("FFFAE9")
				)
				E.corner(leftPage, 12)
				local rightPage = E.frame(
					book,
					"RightPage",
					UDim2.fromOffset(half + 4, 5),
					UDim2.fromOffset(half - 9, bh - 10),
					Color3.fromHex("FFFDF6")
				)
				E.corner(rightPage, 12)
				label(
					leftPage,
					"ПАСПОРТ ЖИТЕЛЯ",
					12,
					4,
					half - 36,
					22,
					if mobile then 14 else 18,
					C.AccentEdge,
					F.Heading
				)
				Art.viewport(leftPage, assets, "Photo", 12, 32, if mobile then 86 else 168, bh - 52)
				label(
					leftPage,
					"САМАРА RP",
					if mobile then 108 else 204,
					36,
					half - (if mobile then 128 else 224),
					28,
					if mobile then 15 else 24,
					C.AccentEdge,
					F.Heading
				)
				label(
					leftPage,
					"Это твой\nигровой документ",
					if mobile then 108 else 204,
					72,
					half - (if mobile then 128 else 224),
					58,
					if mobile then 14 else 18,
					C.Muted
				)
				label(
					rightPage,
					"МИША ВЕТРОВ",
					18,
					16,
					half - 42,
					32,
					if mobile then 21 else 28,
					C.Ink,
					F.Heading
				)
				label(
					rightPage,
					"12.05.2008 · Самара\nСерия RP · 2048 001",
					18,
					54,
					half - 42,
					bh - 66,
					if mobile then 14 else 19,
					C.Muted
				)
				action(
					shell,
					"Дальше — в банк →",
					cw - pad - (if mobile then 292 else 380),
					bottom,
					if mobile then 292 else 380,
					function()
						go("bank-queue")
					end
				)
				label(
					shell,
					"Фото твоего аватара",
					pad,
					bottom,
					cw - pad * 2 - (if mobile then 310 else 400),
					52,
					14,
					C.Muted
				)
			elseif page == "bank-queue" then
				local ticket = Card.create(
					shell,
					UDim2.fromOffset(pad, pad),
					UDim2.fromOffset(left - pad * 2, ch - pad * 2),
					C.AccentSoft
				)
				local tw = left - pad * 2
				Icon.create(ticket, "Bank", tw / 2 - 20, if mobile then 16 else 66, 40, C.Accent)
				local center = label(
					ticket,
					"ТВОЙ ТАЛОН",
					12,
					if mobile then 62 else 130,
					tw - 24,
					24,
					14,
					C.Accent,
					F.Strong
				)
				center.TextXAlignment = Enum.TextXAlignment.Center
				local num = label(
					ticket,
					"A-024",
					12,
					if mobile then 90 else 178,
					tw - 24,
					if mobile then 60 else 100,
					if mobile then 42 else 66,
					C.Ink,
					F.Numbers
				)
				num.TextXAlignment = Enum.TextXAlignment.Center
				E.line(
					ticket,
					Vector2.new(16, ch - pad * 2 - 52),
					Vector2.new(tw - 16, ch - pad * 2 - 52),
					C.Border,
					1
				)
				local f = label(
					ticket,
					"САМАРА БАНК",
					12,
					ch - pad * 2 - 44,
					tw - 24,
					32,
					14,
					C.Muted,
					F.Strong
				)
				f.TextXAlignment = Enum.TextXAlignment.Center
				stepper(
					shell,
					{ "Талон", "Карта", "Готово" },
					1,
					rightX,
					top,
					rightW
				)
				label(
					shell,
					"Твоя очередь!",
					rightX,
					top + 40,
					rightW,
					42,
					h1,
					C.Ink,
					F.Heading
				)
				label(
					shell,
					"Оператор ждёт тебя у окна № 2.\nОткрытие счёта бесплатно.",
					rightX,
					top + 90,
					rightW,
					58,
					body,
					C.Muted
				)
				E.pill(
					shell,
					"ОКНО 2  ·  A-024",
					rightX,
					top + (if mobile then 160 else 240),
					190
				)
				action(
					shell,
					"Подойти к оператору  →",
					rightX,
					bottom,
					rightW,
					function()
						go("bank-design")
					end
				)
			elseif page == "bank-design" then
				local chosen = tonumber(host:GetAttribute("CardDesign")) or 1
				bankCard(
					shell,
					pad,
					if mobile then 52 else 178,
					left - pad * 2,
					if mobile then 156 else 230,
					chosen
				)
				stepper(
					shell,
					{ "Талон", "Карта", "Готово" },
					2,
					rightX,
					top,
					rightW
				)
				label(
					shell,
					"Выбери свою карту",
					rightX,
					top + 40,
					rightW,
					42,
					h1,
					C.Ink,
					F.Heading
				)
				label(
					shell,
					"Выбери свой дизайн · бесплатно",
					rightX,
					top + 85,
					rightW,
					28,
					body,
					C.Muted
				)
				local names = { "Волга", "Космос", "Солнце" }

				for i, name in names do
					local iw = (rightW - 16) / 3
					local ih = if mobile then 64 else 94
					local bx = rightX + (i - 1) * (iw + 8)
					local option = Instance.new("TextButton")
					option.FontFace = F.Strong
					option.Name, option.Text, option.BackgroundTransparency =
						"CardDesign" .. i, "", 1
					option.Position, option.Size, option.Parent =
						UDim2.fromOffset(bx, top + 120), UDim2.fromOffset(iw, ih + 28), shell
					E.corner(option, 14)
					E.stroke(
						option,
						if chosen == i then C.Accent else C.Border,
						if chosen == i then 3 else 1
					)
					bankCard(option, 4, 4, iw - 8, ih - 8, i)
					local caption = label(option, name, 4, ih + 2, iw - 8, 24, 14, C.Ink, F.Strong)
					caption.TextXAlignment = Enum.TextXAlignment.Center
					if chosen == i then
						Icon.create(option, "Check", iw - 24, ih - 24, 20, C.Surface)
					end
					option.Activated:Connect(function()
						host:SetAttribute("CardDesign", i)
					end)
				end
				if not mobile then
					label(
						shell,
						"0 ₽ за открытие и обслуживание",
						rightX,
						top + (if mobile then 220 else 268),
						rightW,
						24,
						14,
						C.Muted
					)
				end
				action(shell, "Получить карту", rightX, bottom, rightW, function()
					go("bank-issued")
				end)
			elseif page == "bank-issued" then
				local chosen = tonumber(host:GetAttribute("CardDesign")) or 1
				bankCard(
					shell,
					pad,
					if mobile then 45 else 172,
					left - pad * 2,
					if mobile then 160 else 236,
					chosen
				)
				stepper(
					shell,
					{ "Талон", "Карта", "Готово" },
					3,
					rightX,
					top,
					rightW
				)
				label(
					shell,
					"Карта — твоя!",
					rightX,
					top + 42,
					rightW,
					42,
					h1,
					C.Ink,
					F.Heading
				)
				label(
					shell,
					"Счёт открыт. Теперь всё готово\nдля первой зарплаты.",
					rightX,
					top + 92,
					rightW,
					56,
					body,
					C.Muted
				)
				E.pill(
					shell,
					"✓  КАРТА В ДОКУМЕНТАХ",
					rightX,
					top + (if mobile then 166 else 260),
					240
				)
				action(
					shell,
					"Выбрать первую работу  →",
					rightX,
					bottom,
					rightW,
					function()
						go("job")
					end
				)
			elseif page == "job" then
				local art = E.frame(
					shell,
					"JobArt",
					UDim2.fromOffset(pad, pad),
					UDim2.fromOffset(left - pad * 2, ch - pad * 2),
					C.AccentSoft
				)
				E.corner(art, 20)
				Art.viewport(art, assets, "Avatar", 0, 0, left - pad * 2, ch - pad * 2)
				local box = E.frame(
					art,
					"Parcel",
					UDim2.new(0.5, -48, 0.58, 0),
					UDim2.fromOffset(96, 74),
					Color3.fromHex("D9B681")
				)
				E.corner(box, 8)
				E.stroke(box, Color3.fromHex("BA986A"), 2)
				E.frame(
					box,
					"Tape",
					UDim2.fromOffset(41, 0),
					UDim2.fromOffset(14, 74),
					Color3.fromHex("F6EAD0")
				)
				Icon.create(box, "Arrow", 30, 24, 32, C.Ink)
				E.pill(art, "БЕЗ ПРАВ И ОПЫТА", 12, 12, 192, C.Accent, C.Surface)
				E.pill(shell, "ПЕРВАЯ РАБОТА", rightX, top, 164)
				label(shell, "Курьер", rightX, top + 42, rightW, 42, h1, C.Ink, F.Heading)
				label(
					shell,
					"Забирай посылки и доставляй\nих жителям. Мопед выдадим!",
					rightX,
					top + 86,
					rightW,
					56,
					body,
					C.Muted
				)
				local sy = top + (if mobile then 149 else 236)
				Icon.create(shell, "Wallet", rightX, sy, 24, C.Accent)
				label(
					shell,
					"250 ₽ за доставку",
					rightX + 36,
					sy - 3,
					rightW - 36,
					30,
					20,
					C.Ink,
					F.Numbers
				)
				label(
					shell,
					"Доступно с уровня 1",
					rightX,
					sy + 34,
					rightW,
					24,
					14,
					C.Muted
				)
				action(
					shell,
					"Попробовать работу  →",
					rightX,
					bottom,
					rightW,
					function()
						note("Макет: найм не выполняется")
					end
				)
			elseif page == "theory" then
				local pictureH = if mobile then ch - pad * 2 else 410
				routePicture(shell, pad, pad, left - pad * 2, pictureH)
				if not mobile then
					label(
						shell,
						"Смотри на сигнал светофора",
						pad,
						480,
						left - pad * 2,
						40,
						17,
						C.Muted
					)
				end
				label(
					shell,
					"АВТОШКОЛА  ·  ВОПРОС 2 ИЗ 6",
					rightX,
					top,
					rightW,
					24,
					14,
					C.Accent,
					F.Strong
				)
				Progress.create(
					shell,
					UDim2.fromOffset(rightX, top + 32),
					UDim2.fromOffset(rightW, 5),
					2 / 6
				)
				label(
					shell,
					"Красный сигнал.\nТвоё действие?",
					rightX,
					top + 50,
					rightW,
					if mobile then 52 else 90,
					h1,
					C.Ink,
					F.Heading
				)
				local choices = {
					"Остановлюсь перед стоп-линией",
					"Проеду, если дорога свободна",
					"Поеду за машиной впереди",
				}
				for i, choice in choices do
					local selected = host:GetAttribute("TheoryChoice") == i
					local by = top
						+ (if mobile then 110 else 210)
						+ (i - 1) * (if mobile then 56 else 60)
					local b = action(
						shell,
						tostring(i) .. "   " .. choice,
						rightX,
						by,
						rightW,
						function()
							host:SetAttribute("TheoryChoice", i)
						end,
						true
					)
					b.TextSize = if mobile then 15 else 17
					if mobile then
						b.Size = UDim2.fromOffset(rightW, 48)
					end
					if selected then
						E.stroke(b, if i == 1 then C.Accent else C.Danger, 2)
					end
				end
				if not mobile then
					label(
						shell,
						"Не спеши — таймера нет",
						rightX,
						ch - pad - 34,
						rightW,
						24,
						14,
						C.Muted
					)
				end
			elseif page == "car" then
				Art.viewport(
					shell,
					assets,
					"Car",
					pad,
					pad,
					left - pad * 2,
					ch - pad * 2 - (if mobile then 64 else 0),
					tonumber(host:GetAttribute("CarColor")) or 1
				)
				E.pill(
					shell,
					"СЕДАН · 5 МЕСТ",
					pad + 12,
					pad + 12,
					if mobile then 200 else 224,
					C.Accent,
					C.Surface
				)
				label(shell, "Волна 24", rightX, top, rightW - 130, 42, h1, C.Ink, F.Heading)
				label(
					shell,
					"45 000 ₽",
					cw - pad - 150,
					top,
					150,
					42,
					if mobile then 23 else 30,
					C.Ink,
					F.Numbers
				)
				label(
					shell,
					"Седан · спокойный характер",
					rightX,
					top + 46,
					rightW,
					28,
					body,
					C.Muted
				)

				local sy = top + (if mobile then 80 else 115)
				local stats = {
					{ "Speed", "Скорость", "145 км/ч" },
					{ "Bolt", "0–100", "15,5 с" },
					{ "Seat", "Места", "5" },
					{ "Fuel", "Расход", "9 л / 100 км" },
				}
				local gap = if mobile then 8 else 12
				local cellW = (rightW - gap) / 2
				local cellH = if mobile then 48 else 76
				for i, stat in stats do
					local xx = rightX + ((i - 1) % 2) * (cellW + gap)
					local yy = sy + math.floor((i - 1) / 2) * (cellH + gap)
					local cell = E.frame(
						shell,
						"CarStat" .. i,
						UDim2.fromOffset(xx, yy),
						UDim2.fromOffset(cellW, cellH),
						Color3.fromHex("EDF6EC")
					)
					E.corner(cell, 14)
					E.stroke(cell, Color3.fromHex("BEDFC7"), 1)
					Icon.create(
						cell,
						stat[1],
						if mobile then 8 else 14,
						if mobile then 12 else 22,
						if mobile then 24 else 32
					)
					local tx = if mobile then 40 else 58
					label(
						cell,
						stat[2],
						tx,
						if mobile then 2 else 8,
						cellW - tx - 4,
						18,
						if mobile then 12 else 14,
						C.Muted
					)
					label(
						cell,
						stat[3],
						tx,
						if mobile then 20 else 32,
						cellW - tx - 4,
						26,
						if mobile then 16 else 22,
						C.Ink,
						F.Numbers
					)
				end
				local cy = if mobile then ch - pad - 48 else sy + 192
				if not mobile then
					label(shell, "Цвет", rightX, cy, 54, 48, 14, C.Muted)
				end
				for i, hex in { "2B6971", "B7B2A3", "8E5347", "37414E" } do
					local bx = (if mobile then pad else rightX + 60) + (i - 1) * 56
					local swatch = Instance.new("TextButton")
					swatch.FontFace = F.Strong
					swatch.Name, swatch.Text, swatch.BackgroundTransparency = "CarColor" .. i, "", 1
					swatch.Position, swatch.Size, swatch.Parent =
						UDim2.fromOffset(bx, cy), UDim2.fromOffset(48, 48), shell
					local fill = E.frame(
						swatch,
						"Color",
						UDim2.fromOffset(4, 4),
						UDim2.fromOffset(40, 40),
						Color3.fromHex(hex)
					)
					E.corner(fill, 999)
					E.stroke(
						fill,
						if i == (tonumber(host:GetAttribute("CarColor")) or 1)
							then C.Ink
							else C.Surface,
						if i == (tonumber(host:GetAttribute("CarColor")) or 1) then 3 else 2
					)
					if i == (tonumber(host:GetAttribute("CarColor")) or 1) then
						Icon.create(fill, "Check", 11, 11, 18, if i == 2 then C.Ink else C.Surface)
					end
					swatch.Activated:Connect(function()
						host:SetAttribute("CarColor", i)
					end)
				end
				action(
					shell,
					"Тест-драйв · 2 мин",
					rightX,
					bottom,
					(rightW - 12) * 0.52,
					function()
						note("Макет: поездка не запускается")
					end,
					true
				)
				action(
					shell,
					"Купить",
					rightX + (rightW - 12) * 0.52 + 12,
					bottom,
					(rightW - 12) * 0.48,
					function()
						note("Макет: покупка не выполняется")
					end
				)
			end
		end
		if host:GetAttribute("Capture") ~= true then
			local controls = E.frame(
				gui,
				"ReviewControls",
				UDim2.new(0.5, -280, 1, -24),
				UDim2.fromOffset(560, 24),
				C.Surface
			)
			E.corner(controls, 8)
			local help = label(
				controls,
				"МАКЕТ  ·  ← / → экраны   ·   "
					.. tostring(screenIndex)
					.. " / "
					.. tostring(#pages),
				0,
				0,
				560,
				24,
				12,
				C.Muted,
				F.Strong
			)
			help.TextXAlignment = Enum.TextXAlignment.Center
		end
		gui:SetAttribute("Viewport", tostring(camera.ViewportSize))
		gui:SetAttribute("Layout", if mobile then "PhoneLandscape" else "Desktop")
		gui:SetAttribute("ViewportScale", layoutScale)
	end
	table.insert(
		connections,
		host:GetAttributeChangedSignal("Screen"):Connect(function()
			screenIndex = table.find(pages, host:GetAttribute("Screen")) or screenIndex
			render()
		end)
	)
	for _, name in { "Capture", "CardDesign", "TheoryChoice", "CarColor" } do
		table.insert(connections, host:GetAttributeChangedSignal(name):Connect(render))
	end
	table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(render))
	table.insert(
		connections,
		game:GetService("UserInputService").InputBegan
			:Connect(function(input: InputObject, processed: boolean)
				if processed then
					return
				end
				if input.KeyCode == Enum.KeyCode.Right then
					screenIndex = screenIndex % #pages + 1
					go(pages[screenIndex])
				elseif input.KeyCode == Enum.KeyCode.Left then
					screenIndex = (screenIndex - 2) % #pages + 1
					go(pages[screenIndex])
				end
			end)
	)
	render()
	return function()
		runService:UnbindFromRenderStep("SamaraUIReviewCamera")
		for _, c in connections do
			c:Disconnect()
		end
		if Workspace.CurrentCamera == camera then
			Workspace.CurrentCamera = previousCamera
		end
		gui:Destroy()
		scene:Destroy()
	end
end
return Gallery
