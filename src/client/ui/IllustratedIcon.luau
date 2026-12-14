--!strict
-- Original PNG sprites. Passive wrappers retain existing UI call sites.
local E = require(script.Parent.Elements)
local Theme = require(script.Parent.Theme)
local Assets = require(script.Parent.VisualAssets)
local Symbols = require(script.Parent.JobMapSymbols)
local Icon = {}
local names = {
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
local aliases = {
	Wallet = "Money",
	Star = "Level",
	Book = "Passport",
	Briefcase = "Work",
	Trophy = "Level",
	Pin = "Quest",
	Arrow = "Player",
	Person = "Player",
	Speed = "Car",
	Seat = "Player",
	Bolt = "Reset",
	Clock = "Reset",
}
local extras = { Pedal = 1, Brake = 2, City = 3, Car = 4 }
function Icon.category(kind: string): Color3
	if kind == "Briefcase" or kind == "Work" or kind == "Courier" or kind == "Factory" then
		return Theme.Categories.Work
	end
	if
		kind == "Car"
		or kind == "Speed"
		or kind == "Fuel"
		or kind == "Dealer"
		or kind == "Impound"
		or kind == "Bus"
		or kind == "Taxi"
	then
		return Theme.Categories.Transport
	end
	if kind == "Phone" or kind == "Shop" then
		return Theme.Categories.Shops
	end
	if kind == "Wallet" or kind == "Money" or kind == "Star" or kind == "Trophy" then
		return Theme.Categories.Money
	end
	return Theme.Categories.Documents
end
function Icon.create(
	parent: Instance,
	kind: string,
	x: number,
	y: number,
	size: number?,
	_color: Color3?
): Frame
	local extent = size or 32
	local frame =
		E.frame(parent, "Icon_" .. kind, UDim2.fromOffset(x, y), UDim2.fromOffset(extent, extent))
	frame.Active = false
	if Symbols.draw(frame, kind) then
		return frame
	end
	if kind == "Close" or kind == "Check" or kind == "Horn" then
		local label = E.label(
			frame,
			if kind == "Close" then "×" elseif kind == "Horn" then "📣" else "✓",
			0,
			0,
			extent,
			extent,
			extent * 0.9,
			_color or Theme.Colors.Ink,
			Theme.Fonts.Strong
		)
		label.TextXAlignment, label.Active = Enum.TextXAlignment.Center, false
		return frame
	end
	local resolved = aliases[kind] or kind
	if kind == "Left" or kind == "Right" then
		resolved = "Player"
	end
	local image = Instance.new("ImageLabel")
	image.Name, image.BackgroundTransparency, image.Active = "Drawing", 1, false
	image.Size, image.Parent = UDim2.fromScale(1, 1), frame
	local extra = extras[resolved]
	if extra then
		image.Image = Assets.Controls
		image.ImageRectOffset =
			Vector2.new((extra - 1) % 2 * 512, math.floor((extra - 1) / 2) * 512)
		image.ImageRectSize = Vector2.one * 512
	else
		local index = table.find(names, resolved) or 17
		local row = math.floor((index - 1) / 6) + 1
		image.Image = Assets.Icons
		image.ImageRectOffset = Vector2.new((index - 1) % 6 * 256, ({ 0, 275, 520, 768 })[row])
			* (2 / 3)
		image.ImageRectSize = Vector2.new(256, ({ 275, 245, 248, 256 })[row]) * (2 / 3)
	end
	if kind == "Left" then
		image.Rotation = -90
	elseif kind == "Right" then
		image.Rotation = 90
	end
	return frame
end
return Icon
