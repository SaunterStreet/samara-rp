--!strict
local RS = game.ReplicatedStorage.Shared
local Text = require(RS.localization.Text)
local Catalog = require(RS.world.PostcardCatalog)
local UI = script.Parent.Parent.ui
local E, Theme = require(UI.Elements), require(UI.Theme)
local draw = require(script.Parent.PostcardArt)
local Album = {}
function Album.render(parent: Frame, w: number, h: number, album: any)
	local count = if album then album.Count else 0
	local found = if album then album.Found else {}
	local ordered = table.create(#Catalog)
	for _, collected in { true, false } do
		for _, card in Catalog do
			if (found[card.Id] == true) == collected then
				table.insert(ordered, card)
			end
		end
	end
	local header = E.label(
		parent,
		Text.format("Postcard.Progress", { found = count }),
		4,
		0,
		w - 8,
		26,
		17,
		Theme.Colors.Ink,
		Theme.Fonts.Strong
	)
	header.Name = "PostcardProgress"
	local nextReward = if count < 5 then "Frame" elseif count < 10 then "Pin" else "Item"
	local threshold = if count < 5 then 5 elseif count < 10 then 10 else 20
	E.label(
		parent,
		tostring(threshold) .. " / 20 · " .. Text.text("Postcard." .. nextReward),
		4,
		25,
		w - 8,
		27,
		14,
		Theme.Colors.Muted
	)
	local list = Instance.new("ScrollingFrame")
	list.Name, list.Position, list.Size =
		"PostcardAlbum", UDim2.fromOffset(0, 54), UDim2.fromOffset(w, math.max(60, h - 54))
	list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = 1, 0, 4
	list.Parent = parent
	local cols = if w < 500 then 2 else 3
	local width = math.floor((w - 8 - (cols - 1) * 8) / cols)
	local tileHeight = math.clamp(math.floor(width * 0.67), 84, 145)
	list.CanvasSize = UDim2.fromOffset(0, math.ceil(#Catalog / cols) * (tileHeight + 6))
	local visible: { [number]: Frame } = {}
	local function show()
		local first = math.max(0, math.floor(list.CanvasPosition.Y / (tileHeight + 6)) - 1) * cols
			+ 1
		local last = math.min(
			#Catalog,
			first + cols * (math.ceil(list.AbsoluteSize.Y / (tileHeight + 6)) + 3) - 1
		)
		for i, tile in visible do
			if i < first or i > last then
				tile:Destroy()
				visible[i] = nil
			end
		end
		for i = first, last do
			if visible[i] then
				continue
			end
			local row = ordered[i]
			local owns = found[row.Id] == true
			local tile = E.frame(
				list,
				"Card_" .. row.Id,
				UDim2.fromOffset(
					(i - 1) % cols * (width + 8),
					math.floor((i - 1) / cols) * (tileHeight + 6)
				),
				UDim2.fromOffset(width, tileHeight),
				Theme.Colors.Surface
			)
			local pic = E.frame(
				tile,
				"Illustration",
				UDim2.fromOffset(2, 2),
				UDim2.fromOffset(width - 4, tileHeight - 36)
			)
			draw(pic, row.Art, owns)
			E.label(
				tile,
				if owns then Text.text("Postcard." .. row.Id) else Text.text("Postcard.Mystery"),
				4,
				tileHeight - 34,
				width - 8,
				30,
				14,
				if owns then Theme.Colors.Ink else Theme.Colors.Muted
			)
			visible[i] = tile
		end
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(show)
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(show)
	show()
end
return Album
