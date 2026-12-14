--!strict
local L = require(game.ReplicatedStorage.Shared.localization.Text)
local Finish = require(game.ReplicatedStorage.Shared.vehicle.CarFinish)
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local Panel = {}
function Panel.render(
	body: Frame,
	w: number,
	h: number,
	row: any,
	action: any,
	back: () -> ()
): (any) -> ()
	local list = Instance.new("ScrollingFrame")
	list.Name, list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness =
		"VehicleFinishes", 1, 0, 5
	list.Position, list.Size, list.Parent =
		UDim2.fromOffset(0, 54), UDim2.fromOffset(w, h - 54), body
	local controls = {}
	local y = 2
	local function title(key: string)
		E.label(list, L.text(key), 4, y, w - 14, 30, 18, Theme.Colors.Ink, Theme.Fonts.Strong)
		y += 32
	end
	local function choices(field: string, names: { string }, columns: number, indices: { number }?)
		local width = math.floor((w - 12) / columns) - 5
		for i, name in names do
			local index = if indices then indices[i] else i
			local b = Button.create(
				list,
				name,
				UDim2.fromOffset(
					4 + (i - 1) % columns * (width + 5),
					y + math.floor((i - 1) / columns) * 54
				),
				UDim2.fromOffset(width, 48),
				function()
					if row.Token then
						action(
							"ChangeVehicleFinish",
							row.Id .. ":" .. row.Token .. ":" .. field .. ":" .. index
						)
					end
				end,
				true
			)
			b.Name = "Finish_" .. field .. "_" .. index
			local outline = E.stroke(b.Face, Theme.Colors.Accent, 2)
			outline.Enabled = false
			if field == "Color" then
				local color = row.Colors[i]
				b.BackgroundColor3, b.Face.BackgroundColor3 = color, color
				b.Face.Caption.TextColor3 = if color.R + color.G + color.B > 1.7
					then Theme.Colors.Ink
					else Theme.Colors.Surface
			end
			table.insert(controls, { button = b, field = field, index = index, outline = outline })
		end
		y += math.ceil(#names / columns) * 54 + 8
	end
	title("Text.f234bf4fbc0a")
	choices("Color", table.create(#row.Colors, " "), math.max(3, math.floor((w - 12) / 54)))
	title("Garage.Coating")
	choices("Coat", { L.text("Garage.Enamel"), L.text("Garage.Metallic") }, 2)
	title("Text.b2426d82f482")
	choices("Rim", {
		L.text("Text.8dc774fff2a9"),
		L.text("Garage.FiveSpoke"),
		L.text("Garage.TwinSpoke"),
		L.text("Garage.Turbine"),
		L.text("Garage.Perforated"),
	}, if w >= 480 then 3 else 2)
	title("Text.25f0a46e78b5")
	choices(
		"Tint",
		{ L.text("Text.c8586c29392d"), L.text("Text.bec0df889230"), L.text("Text.1eecfcaa7bdb") },
		if w >= 480 then 3 else 2
	)
	title("Text.50b37f27333d")
	local plates = { L.text("Text.3f7186f8f0dc") }
	for i = 2, #Finish.Plates do
		table.insert(plates, Finish.Plates[i] .. " · " .. L.money(row.PlatePrice))
	end
	choices("Plate", plates, if w >= 520 then 2 else 1)
	if row.GiftStickers and (row.GiftStickers.River or row.GiftStickers.Sun) then
		title("PostGift.Decals")
		local labels, indices = { L.text("PostGift.None") }, { 1 }
		for index, id in Finish.Stickers do
			if row.GiftStickers[id] then
				table.insert(labels, L.text("PostGift." .. id))
				table.insert(indices, index)
			end
		end
		choices("Sticker", labels, 2, indices)
	end
	list.CanvasSize = UDim2.fromOffset(0, y)
	local b = Button.create(
		body,
		L.text("Text.3a56399aebc5"),
		UDim2.fromOffset(0, 0),
		UDim2.fromOffset(w, 48),
		back,
		true
	)
	b.Name = "FinishBack"
	local function update(nextRow: any)
		row = nextRow
		for _, c in controls do
			local chosen = if c.field == "Color"
				then row.Color == c.index
				else (row.Looks[c.field] or 1) == c.index
			c.outline.Enabled = chosen
			if c.field == "Color" then
				c.button.Text = if chosen then "✓" else ""
			end
		end
	end
	update(row)
	return update
end
return Panel
