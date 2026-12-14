--!strict
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local Scroll = require(UI.PanelScroll)
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Screen = {}
local badges = require(game.ReplicatedStorage.Shared.civic.WorkBadges)
local function heading(parent: Instance, title: string, y: number, width: number)
	E.label(parent, title, 0, y, width, 26, 19, Theme.Colors.Ink, Theme.Fonts.Strong)
end
local function button(
	parent: Instance,
	id: string,
	label: string,
	x: number,
	y: number,
	w: number,
	cb: () -> (),
	secondary: boolean?
)
	local b = Button.create(
		parent,
		label,
		UDim2.fromOffset(x, y),
		UDim2.fromOffset(w, Theme.Touch.Minimum),
		cb,
		secondary
	)
	b.Name = id
	b.TextSize = 16
	return b
end
local function calendar(parent: Instance, w: number, t: any)
	heading(parent, Text.format("Today.Calendar", { n = t.Cycle }), 0, w)
	local gap = 4
	local cell = math.floor((w - gap * 6) / 7)
	for i = 1, 7 do
		local got = i < t.Slot or (i == t.Slot and not t.Ready)
		local current = i == t.Slot
		local square = E.frame(
			parent,
			"Day" .. i,
			UDim2.fromOffset((i - 1) * (cell + gap), 31),
			UDim2.fromOffset(cell, 60),
			if current then Theme.Colors.AccentEdge else Theme.Colors.AccentSoft
		)
		E.corner(square, 8)
		local ink = if current then Color3.new(1, 1, 1) else Theme.Colors.Ink
		local day = E.label(
			square,
			if cell >= 52 then Text.format("Today.Day", { n = i }) else tostring(i),
			0,
			3,
			cell,
			24,
			14,
			ink
		)
		day.TextXAlignment = Enum.TextXAlignment.Center
		local reward = E.label(
			square,
			if got then "✓" elseif i == 7 then "" else Text.number(t.Amounts[i]),
			0,
			29,
			cell,
			25,
			16,
			ink,
			Theme.Fonts.Strong
		)
		reward.TextXAlignment = Enum.TextXAlignment.Center
		if i == 7 and not got then
			local mid = math.floor(cell / 2)
			local ribbon = E.frame(
				square,
				"Ribbon",
				UDim2.fromOffset(mid - 5, 41),
				UDim2.fromOffset(10, 10),
				Theme.Colors.Warning
			)
			ribbon.Rotation = 45
			local enamel = E.frame(
				square,
				"Pin",
				UDim2.fromOffset(mid - 10, 30),
				UDim2.fromOffset(20, 20),
				Theme.Colors.WarningSoft
			)
			E.corner(enamel, 10)
			E.stroke(enamel, Theme.Colors.Warning, 2)
			local inset = E.frame(
				enamel,
				"Centre",
				UDim2.fromOffset(6, 6),
				UDim2.fromOffset(8, 8),
				Theme.Colors.AccentEdge
			)
			E.corner(inset, 4)
		end
	end
end
function Screen.render(
	page: string,
	parent: Frame,
	w: number,
	h: number,
	state: any,
	action: any,
	open: any,
	close: any,
	navigate: any
)
	local daily = state.DailyQuests
	local t = daily and daily.Today
	if not t then
		E.label(parent, Text.text("Today.Locked"), 4, 0, w - 8, 52, 17)
		return
	end
	if page == "TodayBadges" then
		local visibleBadges = table.clone(badges)
		for _, category in require(game.ReplicatedStorage.Shared.civic.WeeklyCategories) do
			local id = "Weekly" .. category
			if t.Marks[id] then
				table.insert(visibleBadges, 1, id)
			end
		end
		local list = Scroll.body(parent, 0, w, h, 54 * (#visibleBadges + 1) + 40)
		local width = w - 12
		local y = 0
		if t.Editions > 0 then
			local edition = t.Edition or t.Editions
			local middle: TextButton
			local function labelEdition()
				return Text.format("Today.Edition", { n = edition })
			end
			button(list, "OlderEdition", "‹", 0, y, 48, function()
				edition = if edition > 1 then edition - 1 else t.Editions
				middle.Text = labelEdition()
			end, true)
			middle = button(list, "WearCalendar", labelEdition(), 54, y, width - 108, function()
				action("WearBadge", "Calendar:" .. edition)
			end, true)
			button(list, "NewerEdition", "›", width - 48, y, 48, function()
				edition = edition % t.Editions + 1
				middle.Text = labelEdition()
			end, true)
			y += 54
		end
		for _, id in visibleBadges do
			local owned = t.Marks[id] == true
			local row = button(
				list,
				"Badge_" .. id,
				(if t.Equipped == id then "◆ " elseif owned then "✓ " else "○ ")
					.. Text.text("Badge." .. id),
				0,
				y,
				width,
				function()
					if owned then
						action("WearBadge", id)
					end
				end,
				true
			)
			row.Active, row.Selectable = owned, owned
			y += 54
		end
		return
	end
	if page == "TodayAlbum" then
		require(script.Parent.PostcardAlbum).render(parent, w, h, state.Postcards)
		return
	end
	if page == "TodayTasks" then
		require(script.Parent.DailyQuestScreen).render(parent, w, h, daily, action)
		return
	end
	local quick = page == "LoginGift"
	local width = w - 12
	local list = Scroll.body(parent, 0, w, h, if quick then 160 else 460)
	calendar(list, width, t)
	local claimLabel = if t.Ready
		then (if t.Slot == 7
			then Text.format("Today.TakePin", { n = t.Cycle })
			else Text.format("Today.Take", { money = Text.money(t.Amounts[t.Slot]) }))
		else Text.text("Today.Received")
	local claim = button(list, "ClaimLoginGift", claimLabel, 0, 101, width, function()
		if t.Ready then
			action("TodayClaim", tostring(t.Day))
		end
	end, not t.Ready)
	claim.Active, claim.Selectable = t.Ready, t.Ready
	if quick then
		if not t.Ready then
			task.defer(close)
		end
		return
	end
	local y = 158
	if state.CityNews then
		heading(list, Text.text("Today.News"), y, width)
		E.label(
			list,
			require(script.Parent.CityNews).details(state.CityNews),
			0,
			y + 26,
			width,
			67,
			15,
			Theme.Colors.Muted
		)
		y += 100
	end
	local gift = state.PostGift
	if gift then
		local label = if gift.Ready
			then Text.text("Today.ParcelReady")
			else Text.format("Today.ParcelIn", {
				hours = math.max(1, math.ceil((gift.NextAt - workspace:GetServerTimeNow()) / 3600)),
			})
		button(list, "LocatePost", label, 0, y, width, function()
			if state.PostGiftDoor then
				navigate(state.PostGiftDoor, Text.text("Today.PostOffice"))
			end
		end, true)
		y += 54
	end
	local half = math.floor((width - 6) / 2)
	button(list, "DailyTasks", Text.text("Today.Tasks"), 0, y, half, function()
		open("TodayTasks")
	end, true)
	button(
		list,
		"WorkBook",
		Text.format("Today.Marks", { n = t.MarkCount }),
		half + 6,
		y,
		half,
		function()
			open("TodayBadges")
		end,
		true
	)
	y += 54
	button(
		list,
		"OpenPostcards",
		Text.format("Today.Postcards", { n = if state.Postcards then state.Postcards.Count else 0 }),
		0,
		y,
		width,
		function()
			open("TodayAlbum")
		end,
		true
	)
	list.Size = UDim2.fromOffset(width, y + 52)
	local sc = list.Parent :: ScrollingFrame
	sc.CanvasSize = UDim2.fromOffset(0, y + 52)
end
return table.freeze(Screen)
