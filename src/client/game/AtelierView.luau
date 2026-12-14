--!strict
local Shared = game.ReplicatedStorage.Shared
local Catalog = require(Shared.civic.LifestyleCatalog)
local Art = require(Shared.civic.LifestyleArt)
local Text = require(Shared.localization.Text)
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local Gallery = require(UI.CatalogueViewport)
local C = Theme.Colors
local V = Vector3.new
local Atelier = {}
local limbs = {
	{ "Head", 0, 4.9, 0, 1.6, 1, 1.1 },
	{ "UpperTorso", 0, 3.75, 0, 1.86, 1.3, 0.94 },
	{ "LowerTorso", 0, 2.8, 0, 1.62, 0.65, 0.87 },
}
for _, side in { "Left", "Right" } do
	local m = if side == "Left" then -1 else 1
	for _, row in
		{
			{ "UpperArm", 1.32, 3.68, 0, 0.7, 1.15, 0.75 },
			{ "UpperLeg", 0.45, 2.02, 0, 0.78, 1.05, 0.82 },
			{ "LowerLeg", 0.45, 0.98, 0, 0.73, 1.04, 0.73 },
			{ "Foot", 0.45, 0.28, -0.12, 0.77, 0.46, 1.05 },
		}
	do
		table.insert(limbs, { side .. row[1], m * row[2], row[3], row[4], row[5], row[6], row[7] })
	end
end
local function garment(category: string, style: string, look: any): Model
	local rig = Instance.new("Model")
	for _, row in limbs do
		local p = Instance.new("Part")
		p.Name, p.Position, p.Size, p.Anchored =
			row[1], V(row[2], row[3], row[4]), V(row[5], row[6], row[7]), true
		p.Parent = rig
	end
	local shown = { [category] = style }
	shown[category .. "Tint"] = look[category .. "Tint"]
	Art.dress(rig, shown)
	local clothes = rig:FindFirstChild("CityOutfit") :: Model
	clothes.Parent = nil
	rig:Destroy()
	return clothes
end
function Atelier.draw(
	shell: Frame,
	w: number,
	h: number,
	data: any,
	state: any,
	look: any,
	status: string?,
	preview: any,
	draw: () -> (),
	chooseSlot: (number) -> (),
	save: () -> ()
)
	local portraitW = math.max(90, math.floor(w * 0.31))
	local panelX = portraitW + 16
	local rw = w - panelX - 9
	local footer = h - 54
	local mirror = E.frame(
		shell,
		"Mirror",
		UDim2.fromOffset(8, 54),
		UDim2.fromOffset(portraitW, math.max(40, footer - 102))
	)
	preview(mirror, state)
	-- The hint sits under the mirror so it never covers the avatar's feet.
	local hint = E.label(
		shell,
		Text.text("PX.Atelier.Turn"),
		3,
		0,
		portraitW - 6,
		19,
		11,
		C.Ink,
		Theme.Fonts.Body
	)
	hint.Position = UDim2.fromOffset(11, 54 + math.max(40, footer - 102))
	hint.TextXAlignment = Enum.TextXAlignment.Center
	local msg = if status and table.find({ "Saved", "Funds", "Full" }, status)
		then Text.text("PX.Status." .. status)
		else Text.money(data.cash)
	E.label(shell, msg, 9, footer - 30, portraitW, 26, 14, C.AccentEdge, Theme.Fonts.Strong)
	for i = 1, 3 do
		local b = Button.create(
			shell,
			tostring(i),
			UDim2.fromOffset(8 + (i - 1) * portraitW / 3, footer),
			UDim2.fromOffset(portraitW / 3 - 2, 48),
			function()
				chooseSlot(i)
			end,
			i ~= state.slot
		)
		b.Name = "Look" .. i
	end
	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "Categories"
	tabs.Position, tabs.Size = UDim2.fromOffset(panelX, 52), UDim2.fromOffset(rw, 51)
	tabs.BackgroundTransparency, tabs.BorderSizePixel, tabs.ScrollBarThickness = 1, 0, 2
	tabs.ScrollingDirection = Enum.ScrollingDirection.X
	local tabW = math.max(75, math.floor(rw / 5))
	tabs.CanvasSize, tabs.Parent = UDim2.fromOffset(tabW * 5, 0), shell
	local category = state.category
	for i, c in Catalog.Categories do
		local b = Button.create(
			tabs,
			Text.text("PX.Category." .. c),
			UDim2.fromOffset((i - 1) * tabW, 0),
			UDim2.fromOffset(tabW - 3, 48),
			function()
				state.category = c
				state.gridY = 0
				draw()
			end,
			c ~= category
		)
		b.Name, b.TextSize = "Style" .. c, 13
		if c == category then
			tabs.CanvasPosition = Vector2.new(
				math.clamp((i - 1) * tabW - rw / 2 + tabW / 2, 0, math.max(0, 5 * tabW - rw)),
				0
			)
		end
	end
	local grid = Instance.new("ScrollingFrame")
	grid.Name = "GarmentGrid"
	grid.Position, grid.Size =
		UDim2.fromOffset(panelX, 106), UDim2.fromOffset(rw, math.max(40, footer - 110))
	grid.BorderSizePixel, grid.BackgroundTransparency, grid.ScrollBarThickness = 0, 1, 4
	grid.ScrollingDirection, grid.Parent = Enum.ScrollingDirection.Y, shell
	local n = if rw >= 320 then 3 else 2
	local tileW = math.floor((rw - 5) / n)
	local stride = 94
	local hasTint = Catalog.TintCategories[category]
	local headerTints = h < 395 and panelX >= 180 and rw >= 280
	local start = if hasTint and not headerTints then 51 else 0
	if hasTint then
		for i, tint in Catalog.Tints do
			local cw = (if headerTints then rw - 56 else rw - 5) / #Catalog.Tints
			local b = Button.create(
				if headerTints then shell else grid,
				if (look[category .. "Tint"] or "Original") == tint
					then "✓"
					elseif tint == "Original" then "–"
					else "",
				UDim2.fromOffset(
					(if headerTints then panelX else 0) + (i - 1) * cw,
					if headerTints then 3 else 0
				),
				UDim2.fromOffset(cw - 3, 48),
				function()
					look[category .. "Tint"] = if tint == "Original" then nil else tint
					draw()
				end,
				true
			)
			b.Name = "Tint" .. tint
			local hex = Catalog.Pigments[tint]
			if hex then
				b.BackgroundColor3 = Color3.fromHex(hex)
				b.TextColor3 = if tint == "Cream" then C.Ink else Color3.new(1, 1, 1)
			end
		end
	end
	local options = Catalog.Styles[category]
	local picture = Gallery.new(grid, rw - 5, start + math.ceil(#options / n) * stride)
	for i, s in options do
		local b = Button.create(
			grid,
			"",
			UDim2.fromOffset((i - 1) % n * tileW, start + math.floor((i - 1) / n) * stride),
			UDim2.fromOffset(tileW - 4, stride - 4),
			function()
				look[category] = s
				draw()
			end,
			true
		)
		b.Name = "Choose" .. s
		b.BackgroundColor3 = if s == look[category] then C.AccentSoft else C.Canvas
		if s ~= "Original" then
			local angle = if s == "Backpack" then V(0.56, 0.22, 1) else V(0.40, 0.28, -1)
			picture(
				garment(category, s, look),
				(i - 1) % n * tileW + (tileW - 4) / 2,
				start + math.floor((i - 1) / n) * stride + 26,
				tileW - 12,
				48,
				angle
			)
		else
			E.label(b, "–", 7, 0, tileW - 18, 49, 32, C.HUDMuted, Theme.Fonts.Heading).TextXAlignment =
				Enum.TextXAlignment.Center
		end
		local title = E.label(
			b,
			Text.text("PX.Style." .. s),
			4,
			51,
			tileW - 12,
			19,
			13,
			C.Ink,
			Theme.Fonts.Strong
		)
		title.TextXAlignment = Enum.TextXAlignment.Center
		local cost = if data.owned[s] then 0 else data.garmentPrices[s] or 0
		local price = E.label(
			b,
			(if s == look[category] then "✓  " else "") .. Text.money(cost),
			4,
			69,
			tileW - 12,
			17,
			12,
			C.AccentEdge,
			Theme.Fonts.Body
		)
		price.TextXAlignment = Enum.TextXAlignment.Center
	end
	grid.CanvasSize = UDim2.fromOffset(0, start + math.ceil(#options / n) * stride)
	grid.CanvasPosition = Vector2.new(0, state.gridY)
	grid:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		state.gridY = grid.CanvasPosition.Y
	end)
	local total = 0
	for _, c in Catalog.Categories do
		local s = look[c]
		if not data.owned[s] then
			total += data.garmentPrices[s] or 0
		end
	end
	local b = Button.create(
		shell,
		Text.text("PX.SaveLook") .. " · " .. Text.money(total),
		UDim2.fromOffset(panelX, footer),
		UDim2.fromOffset(rw, 48),
		save
	)
	b.Name = "SaveLook"
end
return Atelier
