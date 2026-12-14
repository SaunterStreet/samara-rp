--!strict
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Art = require(game.ReplicatedStorage.Shared.civic.FurnitureArt)
local UI = script.Parent.Parent.ui
local E, B, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local Gallery = require(UI.CatalogueViewport)
local C = Theme.Colors
local staples =
	{ "Chair", "Table", "Bed", "Sofa", "Shelf", "Closet", "Plant", "Lamp", "Desk", "Rug" }
local Planner = {}
local function size(def: any, turn: number): (number, number)
	return if turn % 2 == 0 then def.W else def.D, if turn % 2 == 0 then def.D else def.W
end

function Planner.show(
	root: Frame,
	w: number,
	h: number,
	data: any,
	state: any,
	redraw: () -> (),
	request: any,
	done: () -> (),
	remove: any
)
	local radius = data.Radius
	local span = radius * 2
	local contentH = h - 54
	local side = math.max(100, math.min(math.floor(w * 0.42), contentH - 30))
	local rx, rw = side + 10, w - side - 10
	local kinds = table.clone(staples)
	for _, kind in { "WinterGlobe", "WinterPine", "WinterLantern" } do
		if data.Home.Stored and (data.Home.Stored[kind] or 0) > 0 then
			table.insert(kinds, kind)
		end
	end
	if
		not state.id
		and data.Furniture[state.kind].GiftOnly
		and not table.find(kinds, state.kind)
	then
		state.kind = "Chair"
	end
	local function name(k)
		return Text.text("PX.Home.Item." .. k)
	end
	local function target(n, label, parent, x, y, ww, hh, action, secondary)
		local button = B.create(
			parent,
			label,
			UDim2.fromOffset(x, y),
			UDim2.fromOffset(ww, hh),
			action,
			secondary
		)
		button.Name, button.TextSize = n, 14
		return button
	end
	local function fits(xx, zz)
		local width, depth = size(data.Furniture[state.kind], state.r)
		if xx + width > radius or zz + depth > radius or xx < -radius or zz < -radius then
			return false
		end
		if xx < 2 and xx + width > -2 and zz + depth > radius - 3 then
			return false
		end
		for _, v in data.Home.Items do
			if v.Id == state.id then
				continue
			end
			local ow, od = size(data.Furniture[v.Kind], v.R)
			if xx < v.X + ow and xx + width > v.X and zz < v.Z + od and zz + depth > v.Z then
				return false
			end
		end
		return true
	end
	local function suggest()
		if fits(state.x, state.z) then
			return
		end
		for zz = -radius, radius - 1 do
			for xx = -radius, radius - 1 do
				if fits(xx, zz) then
					state.x, state.z = xx, zz
					return
				end
			end
		end
	end
	if state.suggest then
		state.suggest = false
		suggest()
	end
	local chart = Instance.new("TextButton")
	chart.Name, chart.AutoButtonColor, chart.Text, chart.BorderSizePixel =
		"FurnitureFloor", false, "", 0
	chart.BackgroundColor3, chart.Size, chart.ClipsDescendants, chart.Parent =
		C.Canvas, UDim2.fromOffset(side, side), true, root
	local function block(n, xx, zz, width, depth, color)
		return E.frame(
			chart,
			n,
			UDim2.fromScale((xx + radius) / span, (zz + radius) / span),
			UDim2.fromScale(width / span, depth / span),
			color
		)
	end
	for i = 1, span - 1 do
		E.frame(chart, "GridColumn", UDim2.fromScale(i / span, 0), UDim2.new(0, 1, 1, 0), C.Border)
		E.frame(chart, "GridRow", UDim2.fromScale(0, i / span), UDim2.new(1, 0, 0, 1), C.Border)
	end
	block("Doorway", -2, radius - 3, 4, 3, C.WarningSoft)
	for _, v in data.Home.Items do
		local fw, fd = size(data.Furniture[v.Kind], v.R)
		local cell = block(
			"Item" .. v.Id,
			v.X,
			v.Z,
			fw,
			fd,
			if v.Id == state.id then C.SunEdge else C.HUDMuted
		)
		E.corner(cell, 2)
	end
	local fw, fd = size(data.Furniture[state.kind], state.r)
	local valid = fits(state.x, state.z)
	local mark = block("Placement", state.x, state.z, fw, fd, if valid then C.Accent else C.Danger)
	mark.BackgroundTransparency = 0.23
	E.stroke(mark, if valid then C.AccentEdge else C.Danger, 2)
	chart.Activated:Connect(function(input)
		if not input then
			return
		end
		local mx = input.Position.X - chart.AbsolutePosition.X
		local mz = input.Position.Y - chart.AbsolutePosition.Y
		local xx =
			math.clamp(math.floor(mx / chart.AbsoluteSize.X * span) - radius, -radius, radius - 1)
		local zz =
			math.clamp(math.floor(mz / chart.AbsoluteSize.Y * span) - radius, -radius, radius - 1)
		for _, v in data.Home.Items do
			local ow, od = size(data.Furniture[v.Kind], v.R)
			if xx >= v.X and xx < v.X + ow and zz >= v.Z and zz < v.Z + od then
				state.id, state.kind, state.x, state.z, state.r = v.Id, v.Kind, v.X, v.Z, v.R
				redraw()
				return
			end
		end
		state.x, state.z = xx, zz
		redraw()
	end)
	local info = E.label(
		root,
		Text.text("PX.Home.LayoutHelp"),
		1,
		side + 1,
		side - 2,
		math.max(28, contentH - side - 2),
		13,
		C.Ink,
		Theme.Fonts.Body
	)
	info.TextWrapped = true
	local tabW = rw / 2
	for i, key in { "Browse", "Finish" } do
		target(
			"Tab" .. key,
			Text.text("PX.Home." .. key),
			root,
			rx + (i - 1) * tabW,
			0,
			tabW - 2,
			48,
			function()
				state.tab = key
				state.scroll = 0
				redraw()
			end,
			state.tab ~= key
		)
	end
	local list = Instance.new("ScrollingFrame")
	list.Name = "FurnitureCatalog"
	list.Position, list.Size = UDim2.fromOffset(rx, 52), UDim2.fromOffset(rw, contentH - 54)
	list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = 1, 0, 4
	list.ScrollingDirection, list.Parent = Enum.ScrollingDirection.Y, root
	if state.tab == "Finish" then
		local i = 0
		for _, pair in
			{ { "Wall", { "Linen", "Sage", "Blue" } }, { "Floor", { "Oak", "Walnut", "Stone" } } }
		do
			local surface, choices = pair[1], pair[2]
			for _, finish in choices do
				local key = surface .. finish
				local selected = (data.Home[surface] or choices[1]) == finish
				local title = (if selected then "✓ " else "") .. Text.text("PX.Home." .. key)
				target(key, title, list, 0, i * 52, rw - 5, 48, function()
					request("Finish", { Surface = surface, Finish = finish })
				end, not selected)
				i += 1
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, i * 52)
	else
		local cols = if rw > 340 then 3 else 2
		local cw = math.floor((rw - 5) / cols)
		local picture = Gallery.new(list, rw - 5, math.ceil(#kinds / cols) * 91)
		for i, k in kinds do
			local tile = target(
				"Select" .. k,
				"",
				list,
				(i - 1) % cols * cw,
				math.floor((i - 1) / cols) * 91,
				cw - 3,
				88,
				function()
					state.kind, state.id, state.r, state.suggest = k, nil, 0, true
					redraw()
				end,
				true
			)
			tile.BackgroundColor3 = if k == state.kind and not state.id
				then C.AccentSoft
				else C.Canvas
			local model = Instance.new("Model")
			model.WorldPivot = CFrame.identity
			Art.draw(model, k, 0, false)
			picture(
				model,
				(i - 1) % cols * cw + (cw - 3) / 2,
				math.floor((i - 1) / cols) * 91 + 27,
				cw - 10,
				50,
				Vector3.new(0.65, 0.5, 1)
			)
			local caption = E.label(tile, name(k), 3, 53, cw - 9, 17, 13, C.Ink, Theme.Fonts.Strong)
			caption.TextXAlignment = Enum.TextXAlignment.Center
			local price = E.label(
				tile,
				if data.Home.Stored and data.Home.Stored[k]
					then Text.format("PostGift.Stored", { n = data.Home.Stored[k] })
					else Text.money(data.Furniture[k].Price),
				3,
				69,
				cw - 9,
				16,
				12,
				C.AccentEdge,
				Theme.Fonts.Body
			)
			price.TextXAlignment = Enum.TextXAlignment.Center
		end
		list.CanvasSize = UDim2.fromOffset(0, math.ceil(#kinds / cols) * 91)
	end
	list.CanvasPosition = Vector2.new(0, state.scroll)
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		state.scroll = list.CanvasPosition.Y
	end)
	local rotateW = math.floor(w * 0.19)
	local doneW = math.floor(w * 0.17)
	local removeW = if state.id then math.floor(w * 0.17) else 0
	local acceptW = w - rotateW - doneW - removeW
	target(
		"RotateFurniture",
		Text.text("PX.Home.Rotate"),
		root,
		0,
		contentH,
		rotateW - 3,
		48,
		function()
			state.r = (state.r + 1) % 4
			redraw()
		end,
		true
	)
	if state.id then
		target(
			"RemoveFurniture",
			Text.text("PX.Home.Remove"),
			root,
			rotateW,
			contentH,
			removeW - 3,
			48,
			function()
				remove(state.id)
			end,
			true
		)
	end
	local title = if state.id
		then Text.text("PX.Home.Move")
		else Text.format("PX.Home.Place", {
			price = Text.money(
				if data.Home.Stored and data.Home.Stored[state.kind]
					then 0
					else data.Furniture[state.kind].Price
			),
		})
	local apply = target(
		"ApplyFurniture",
		title,
		root,
		rotateW + removeW,
		contentH,
		acceptW - 3,
		48,
		function()
			if valid then
				request(
					if state.id then "Move" else "Place",
					{ Id = state.id, Kind = state.kind, X = state.x, Z = state.z, R = state.r }
				)
			end
		end,
		not valid
	)
	if not valid then
		apply.BackgroundColor3 = C.DangerSoft
	end
	target(
		"DoneFurniture",
		Text.text("PX.Home.DecorDone"),
		root,
		w - doneW,
		contentH,
		doneW,
		48,
		done,
		true
	)
end
return Planner
