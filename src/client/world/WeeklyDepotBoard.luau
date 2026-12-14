--!strict
local Collection = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local UI = script.Parent.Parent.ui
local E, Theme = require(UI.Elements), require(UI.Theme)
local Weekly = require(script.Parent.Parent.game.WeeklyRanks)
local Pages = require(game.ReplicatedStorage.Shared.civic.PhoneActions)
local Board = {}
local scopes = { "Server", "Global" }

local function face(part: BasePart, side: Enum.NormalId, pg: PlayerGui): any
	local gui = Instance.new("SurfaceGui")
	gui.Name, gui.Adornee, gui.Face = "DepotWeeklyRanks", part, side
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize, gui.MaxDistance, gui.LightInfluence, gui.Brightness =
		Vector2.new(800, 440), 125, 0, 1.3
	gui:SetAttribute("LocalizationVerbatim", true)
	gui.Parent = pg
	local base = E.frame(gui, "Panel", UDim2.new(), UDim2.fromScale(1, 1), Theme.Colors.HUD)
	local title = E.label(base, "", 20, 8, 755, 44, 33, Theme.Colors.HUDText, Theme.Fonts.Strong)
	local legend = E.label(base, "", 20, 418, 755, 21, 16, Theme.Colors.HUDMuted)
	local cols = {}
	for i, scope in scopes do
		local x = 20 + (i - 1) * 389
		local heading =
			E.label(base, "", x, 59, 370, 32, 22, Theme.Colors.HUDAccessory, Theme.Fonts.Strong)
		local status = E.label(base, "", x, 99, 366, 72, 19, Theme.Colors.HUDMuted)
		local rows = {}
		for j = 1, 10 do
			local y = 100 + (j - 1) * 32
			local who = E.label(base, "", x, y, 235, 30, 19, Theme.Colors.HUDText)
			who.TextWrapped, who.TextTruncate = false, Enum.TextTruncate.AtEnd
			local score = E.label(base, "", x + 237, y, 130, 30, 18, Theme.Colors.HUDAccessory)
			score.TextXAlignment = Enum.TextXAlignment.Right
			rows[j] = { who, score }
		end
		cols[scope] = { heading = heading, status = status, rows = rows }
	end
	return { gui = gui, title = title, legend = legend, columns = cols }
end

function Board.start(): () -> ()
	local pg = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local boards: { [BasePart]: any } = {}
	local function add(instance: Instance)
		if not instance:IsA("BasePart") or boards[instance] then
			return
		end
		local sides =
			{ face(instance, Enum.NormalId.Front, pg), face(instance, Enum.NormalId.Back, pg) }
		local record = { nextChange = 0, index = 0, faces = sides, generation = 0 }
		boards[instance] = record
		task.spawn(function()
			while boards[instance] == record do
				local camera = workspace.CurrentCamera
				if
					camera
					and (camera.CFrame.Position - instance.Position).Magnitude <= 125
					and os.clock() >= record.nextChange
				then
					record.nextChange = os.clock() + 12
					record.index = record.index % #Weekly.categories + 1
					local category = Weekly.categories[record.index]
					record.generation += 1
					local generation = record.generation
					for _, side in sides do
						side.title.Text = Text.text("Weekly.Title")
							.. "  ·  "
							.. Text.text("Weekly." .. category)
						side.legend.Text = Text.text("Weekly.Legend" .. category)
					end
					for _, scope in scopes do
						for _, side in sides do
							local col = side.columns[scope]
							col.heading.Text = Text.text("Weekly." .. scope)
							col.status.Text = Text.text("Weekly.Loading")
							for _, labels in col.rows do
								labels[1].Text, labels[2].Text = "", ""
							end
						end
						task.spawn(function()
							local data = Weekly.read(scope, category)
							if boards[instance] ~= record or generation ~= record.generation then
								return
							end
							local rows = if data and data.Available then data.Rows else nil
							for _, side in sides do
								local col = side.columns[scope]
								col.status.Text = if not rows
									then Text.text("Weekly.Unavailable")
									elseif #rows == 0 then Text.text(
										"Weekly.Empty" .. category
									)
									else ""
								for i, row in rows or {} do
									local labels = col.rows[i]
									if labels then
										local spacious = #rows <= 4
										local y = if spacious
											then 150 + (i - 1) * 60
											else 100 + (i - 1) * 32
										for _, label in labels do
											label.Position =
												UDim2.fromOffset(label.Position.X.Offset, y)
											label.Size = UDim2.fromOffset(
												label.Size.X.Offset,
												if spacious then 52 else 30
											)
											label.TextSize = if spacious then 30 else 21
										end
										labels[1].Text = tostring(row.Rank) .. ".  " .. row.Name
										labels[2].Text = if category == "Drivers"
											then Text.format("Weekly.BoardDrivers", {
												passengers = row.Passengers,
												onTime = row.OnTime,
												stops = row.Stops,
											})
											else Text.number(row.Trips)
									end
								end
							end
						end)
					end
				end
				task.wait(2)
			end
		end)
	end
	local function remove(instance: Instance)
		local record = boards[instance :: BasePart]
		if not record then
			return
		end
		boards[instance :: BasePart] = nil
		for _, side in record.faces do
			side.gui:Destroy()
		end
	end
	local read = game:GetService("ProximityPromptService").PromptTriggered
		:Connect(function(prompt, player)
			if
				player == Players.LocalPlayer
				and prompt.Name == "ReadWeeklyBoard"
				and prompt.Parent
				and boards[prompt.Parent :: BasePart]
			then
				Pages.open(pg, "WeeklyRanks")
			end
		end)
	local added = Collection:GetInstanceAddedSignal("SamaraWeeklyBoard"):Connect(add)
	local removed = Collection:GetInstanceRemovedSignal("SamaraWeeklyBoard"):Connect(remove)
	for _, part in Collection:GetTagged("SamaraWeeklyBoard") do
		add(part)
	end
	local locale = Text.changed(function()
		for _, record in boards do
			record.nextChange = 0
		end
	end)
	return function()
		read:Disconnect()
		added:Disconnect()
		removed:Disconnect()
		locale()
		for part in boards do
			remove(part)
		end
	end
end
return table.freeze(Board)
