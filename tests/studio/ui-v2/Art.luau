--!strict
-- Stage A only. Not referenced by default.project.json or game bootstraps.
local Art = {}
Art.Images = require(script.Parent.AssetIds)
Art.Names = {
	"Money",
	"Level",
	"Phone",
	"Passport",
	"Bank",
	"Work",
	"Courier",
	"Factory",
	"Taxi",
	"Bus",
	"School",
	"Dealer",
	"Fuel",
	"Impound",
	"Shop",
	"Home",
	"Quest",
	"Player",
	"Exit",
	"Reset",
	"Lights",
	"Indicators",
	"Belt",
	"Map",
}
Art.Cards = {
	"Волга",
	"Ночная Самара",
	"Неон",
	"Космос",
	"Классика",
	"Мрамор",
	"Спорт",
	"Лето",
	"Север",
	"Сад",
}
function Art.sprite(
	parent: Instance,
	image: string,
	index: number,
	columns: number,
	cell: Vector2,
	x: number,
	y: number,
	w: number,
	h: number
): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name, label.BackgroundTransparency, label.Active = "Artwork", 1, false
	label.Position, label.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	label.Image = image
	-- Roblox stores these atlas uploads at a maximum width of 1024px.
	local ratio = 1024 / (columns * cell.X)
	cell *= ratio
	label.ImageRectOffset =
		Vector2.new((index - 1) % columns * cell.X, math.floor((index - 1) / columns) * cell.Y)
	label.ImageRectSize = cell
	label.Parent = parent
	return label
end
function Art.icon(parent: Instance, name: string, x: number, y: number, size: number): ImageLabel
	local index = table.find(Art.Names, name)
	assert(index, "Unknown V2 icon: " .. name)
	local label =
		Art.sprite(parent, Art.Images.Icons, index, 6, Vector2.new(256, 256), x, y, size, size)
	label.Name = name .. "Icon"
	local row = math.floor((index - 1) / 6) + 1
	local top = { 0, 275, 520, 768 }
	local height = { 275, 245, 248, 256 }
	label.ImageRectOffset = Vector2.new((index - 1) % 6 * 256, top[row]) * (2 / 3)
	label.ImageRectSize = Vector2.new(256, height[row]) * (2 / 3)
	return label
end
function Art.card(
	parent: Instance,
	index: number,
	x: number,
	y: number,
	w: number,
	h: number
): ImageLabel
	local label =
		Art.sprite(parent, Art.Images.Cards[index], 1, 1, Vector2.new(512, 320), x, y, w, h)
	label.ImageRectOffset, label.ImageRectSize = Vector2.zero, Vector2.zero
	return label
end
function Art.theory(
	parent: Instance,
	index: number,
	x: number,
	y: number,
	w: number,
	h: number
): ImageLabel
	local label =
		Art.sprite(parent, Art.Images.Theory[index], 1, 1, Vector2.new(512, 320), x, y, w, h)
	label.ImageRectOffset, label.ImageRectSize = Vector2.zero, Vector2.zero
	return label
end
return Art
