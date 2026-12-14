--!strict
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local Scroll = require(UI.PanelScroll)
local Weekly = require(script.Parent.WeeklyRanks)
local Screen = {}
local currentScope, currentCategory = "Server", "Drivers"

function Screen.render(body: Frame, w: number, h: number)
	local controls = E.frame(body, "WeeklyTabs", UDim2.new(), UDim2.fromOffset(w, 103))
	local result: Frame? = nil
	local tabButtons: { [string]: TextButton } = {}
	local draw: () -> ()
	local function tabs(ids: { string }, y: number, scope: boolean)
		local width = math.floor((w - 6 * (#ids - 1)) / #ids)
		for i, id in ids do
			local b = Button.create(
				controls,
				Text.text("Weekly." .. id),
				UDim2.fromOffset((i - 1) * (width + 6), y),
				UDim2.fromOffset(width, 48),
				function()
					if scope then
						currentScope = id
					else
						currentCategory = id
					end
					draw()
				end,
				true
			)
			b.Name = "Weekly" .. id
			tabButtons[id] = b
		end
	end
	tabs({ "Server", "Global" }, 0, true)
	tabs(Weekly.categories, 54, false)
	draw = function()
		if result then
			result:Destroy()
		end
		local box =
			E.frame(body, "WeeklyResults", UDim2.fromOffset(0, 108), UDim2.fromOffset(w, h - 108))
		result = box
		local scope, category = currentScope, currentCategory
		for id, b in tabButtons do
			local chosen = id == scope or id == category
			b.BackgroundColor3 = if chosen then Theme.Colors.AccentSoft else Theme.Colors.Surface
			local edge = b:FindFirstChildWhichIsA("UIStroke", true)
			if edge then
				edge.Color, edge.Thickness =
					if chosen then Theme.Colors.AccentEdge else Theme.Colors.Border,
					if chosen then 2 else 1
			end
		end
		local message =
			E.label(box, Text.text("Weekly.Loading"), 4, 0, w - 8, 45, 17, Theme.Colors.Muted)
		task.spawn(function()
			local data = Weekly.read(scope, category)
			if box.Parent == nil then
				return
			end
			if not data or not data.Available then
				message.Text = Text.text("Weekly.Unavailable")
				return
			end
			message:Destroy()
			local rows = data.Rows
			local firstRow, rowHeight, rowStep = 24, 36, 40
			local footerY = firstRow + math.max(1, #rows) * rowStep
			local height = math.max(h - 108, footerY + 40)
			local content = Scroll.body(box, 0, w, h - 108, height)
			local summary = Text.format("Weekly.Week", { date = Text.utcDate(data.WeekStart) })
			E.label(
				content,
				summary,
				5,
				0,
				w - 16,
				22,
				15,
				Theme.Colors.AccentEdge,
				Theme.Fonts.Strong
			)
			local earned = data.Badges and data.Badges[category]
			local prize = if earned
				then Text.format("Weekly.Won", { badge = Text.text("Badge.Weekly" .. category) })
				else Text.text("Weekly.Reward")
			E.label(content, prize, 5, footerY, w - 16, 36, 15, Theme.Colors.Muted)
			if #rows == 0 then
				E.label(
					content,
					Text.text("Weekly.Empty" .. category),
					5,
					firstRow,
					w - 16,
					rowHeight,
					16
				)
			end
			for i, row in rows do
				local width = w - 14
				local line = E.frame(
					content,
					"Place" .. i,
					UDim2.fromOffset(1, firstRow + (i - 1) * rowStep),
					UDim2.fromOffset(width, rowHeight),
					if i % 2 == 1 then Theme.Colors.AccentSoft else Theme.Colors.Surface
				)
				E.corner(line, 7)
				E.label(
					line,
					tostring(row.Rank),
					8,
					0,
					34,
					rowHeight,
					17,
					Theme.Colors.AccentEdge,
					Theme.Fonts.Strong
				)
				local col = math.floor((width - 46) * 0.42)
				local name = E.label(
					line,
					row.Name,
					43,
					0,
					col,
					rowHeight,
					17,
					Theme.Colors.Ink,
					Theme.Fonts.Strong
				)
				name.TextWrapped, name.TextTruncate = false, Enum.TextTruncate.AtEnd
				name:SetAttribute("LocalizationVerbatim", true)
				local detail = E.label(
					line,
					Weekly.detail(category, row),
					46 + col,
					0,
					width - 54 - col,
					rowHeight,
					15,
					Theme.Colors.Muted
				)
				detail.TextXAlignment = Enum.TextXAlignment.Right
			end
		end)
	end
	draw()
end
return table.freeze(Screen)
