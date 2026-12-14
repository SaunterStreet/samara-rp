--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Text = require(Replicated.Shared.localization.Text)
local Keys: any = require(Replicated.Shared.localization.RoadOrderText)
local Theme = require(script.Parent.Parent.ui.Theme)
local View = {}
local Feedback = require(script.Parent.Parent.ui.SoundFeedback)
local integer = Text.number
local function display(key: string, fields: any): string
	local values = {}
	for k, v in fields do
		values[k] = if type(v) == "number" then integer(v) else v
	end
	return Text.format(key, values)
end
local function clockText(seconds: number): string
	local n = math.max(0, math.ceil(seconds))
	return string.format("%02d:%02d", math.floor(n / 60), n % 60)
end
local function banner(gui: Instance, name: string, at: number, height: number): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.AnchorPoint = Vector2.new(0.5, 0)
	l.Position = UDim2.new(0.5, 0, 0, at)
	l.Size = UDim2.new(0.88, 0, 0, height)
	l.Visible = false
	l.ZIndex = 52
	l.TextWrapped = true
	l.TextColor3 = Theme.Colors.Ink
	l.BackgroundColor3 = Theme.Colors.WarningSoft
	l.BackgroundTransparency = 0.03
	l.TextSize = 18
	l.FontFace = Theme.Fonts.Strong
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 10)
	c.Parent = l
	local bound = Instance.new("UISizeConstraint")
	bound.MaxSize = Vector2.new(510, 10000)
	l.AutomaticSize = Enum.AutomaticSize.Y
	bound.Parent = l
	l.Parent = gui
	return l
end
function View.hud(gui: ScreenGui, bind: any, notify: (string, number?) -> ()): any
	local status = banner(gui, "RoadSanction", 56, 39)
	local last: any = nil
	local stopActive = false
	local function draw()
		local v = last
		if not v then
			status.Visible = false
			return
		end
		local text = nil
		if v.Remaining > 0 then
			text = Text.format(
				Keys.Detained,
				{ time = clockText(v.ReleaseAt - workspace:GetServerTimeNow()) }
			)
		elseif stopActive then
			text = Text.text(Keys.Stop)
		elseif v.SuspendedUntil > os.time() then
			text = Text.format(Keys.Suspended, { time = clockText(v.SuspendedUntil - os.time()) })
		elseif v.PurchaseHold then
			text = Text.text(Keys.PurchaseHold)
		end
		status.TextSize = if v.Remaining > 0 then 23 else 18
		status.Visible = text ~= nil
		status.Text = text or ""
	end
	local function receive(kind: string, data: any)
		if kind == "Response" and data and data.code == "Paid" then
			Feedback.play("Money")
		end
		if kind == "Stop" then
			stopActive = true
		elseif kind == "Clear" or kind == "Whistle" or kind == "CellDoor" then
			stopActive = false
		end
		if type(data) ~= "table" or not data.key then
			return
		end
		notify(display(data.key, data), if kind == "Fine" then 6 else 4)
		draw()
	end
	local e = Replicated:WaitForChild("RoadOrderNotice") :: RemoteEvent
	bind(e.OnClientEvent, receive)
	task.spawn(function()
		while gui.Parent do
			task.wait(1)
			if status.Parent then
				draw()
			end
		end
	end)
	return function(v: any)
		if last and v and v.Tier > last.Tier then
			Feedback.play("Sanction")
		end
		if v and v.Tier >= 1 and (not last or last.Tier ~= v.Tier or last.Debt ~= v.Debt) then
			notify(display(Keys.Warning, { amount = v.Debt }), 4)
		end
		last = v
		draw()
	end
end
function View.ledger(
	body: Frame,
	w: number,
	h: number,
	v: any,
	label: any,
	control: any,
	action: any,
	open: any
)
	local total = v and v.Debt or 0
	label(body, display(Keys.Debt, { amount = total }), 12, 0, w - 203, 42, 20, true)
	control(body, "OpenFineGuide", Text.text(Keys.Guide), w - 185, 0, 179, function()
		open("FineGuide")
	end, true)
	if not v or #v.Ledger == 0 then
		label(body, Text.text(Keys.Clean), 12, 54, w - 24, 50, 16, false)
		return
	end
	local top = 55
	if v.Tier >= 1 or v.PurchaseHold or v.SuspendedUntil > os.time() then
		local note = if v.Remaining > 0
			then Text.format(
				Keys.Detained,
				{ time = clockText(v.ReleaseAt - workspace:GetServerTimeNow()) }
			)
			elseif v.SuspendedUntil > os.time() then Text.format(
				Keys.Suspended,
				{ time = clockText(v.SuspendedUntil - os.time()) }
			)
			elseif v.PurchaseHold then Text.text(Keys.PurchaseHold)
			else display(Keys.Warning, { amount = total })
		local alert = label(body, note, 10, 48, w - 20, 43, 15, true)
		alert.TextColor3 = Theme.Colors.Warning
		top = 96
	end
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "FineHistory"
	scroll.Position = UDim2.fromOffset(6, top)
	scroll.Size = UDim2.fromOffset(w - 12, h - top - 3)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.CanvasSize = UDim2.fromOffset(0, #v.Ledger * 87)
	scroll.Parent = body
	for i = #v.Ledger, 1, -1 do
		local row = v.Ledger[i]
		local y = (#v.Ledger - i) * 87
		local place = if row.Place == "" then Text.text(Keys.PracticePlace) else row.Place
		label(
			scroll,
			DateTime.fromUnixTimestamp(row.At):FormatLocalTime("DD.MM.YYYY HH:mm", "ru-ru")
				.. " · "
				.. place,
			6,
			y,
			w - 36,
			24,
			14,
			false
		)
		label(
			scroll,
			Text.text(Keys[row.Reason]) .. " · " .. Text.money(row.Amount),
			6,
			y + 24,
			math.max(120, w - 166),
			47,
			16,
			true
		)
		if row.Due > 0 then
			control(
				scroll,
				"Pay_" .. row.Id,
				Text.text(Keys.Pay) .. " " .. Text.money(row.Due),
				w - 151,
				y + 26,
				124,
				function()
					action("RoadPay", row.Id)
				end,
				true
			)
		else
			label(scroll, Text.text(Keys.Settled), w - 132, y + 30, 100, 32, 14, false)
		end
	end
end
function View.guide(body: Frame, w: number, h: number, v: any, label: any, control: any, open: any)
	if not v or not v.Guide then
		return
	end
	local sections =
		{ Keys.RulesDetection, Keys.RulesFees, Keys.RulesDebt, Keys.RulesLicense, Keys.RulesTime }
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "FineRules"
	scroll.Size = UDim2.fromOffset(w, h - 58)
	scroll.BackgroundTransparency, scroll.BorderSizePixel, scroll.ScrollBarThickness = 1, 0, 5
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.Parent = body
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll
	for i, key in sections do
		local line = label(scroll, display(key, v.Guide), 0, 0, w - 20, 0, 16, false)
		line.LayoutOrder = i
		line.AutomaticSize = Enum.AutomaticSize.Y
	end
	control(body, "BackToFines", Text.text(Keys.Fines), 4, h - 52, 160, function()
		open("Fines")
	end, true)
end
return View
