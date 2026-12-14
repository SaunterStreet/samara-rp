--!strict
-- Line drawings use a common 24-unit grid so the details scale with both maps.
local E = require(script.Parent.Elements)
local symbols = {
	Construction = {
		{ 3, 16, 21, 16, 21, 18, 3, 18, 3, 16 },
		{ 5, 15, 6, 10, 9, 7 },
		{ 15, 7, 18, 10, 19, 15 },
		{ 10, 12, 10, 6, 14, 6, 14, 12 },
	},
	Mechanic = {
		{ 5, 17, 13, 9, 13, 6, 16, 3, 16, 7, 19, 8, 21, 6, 21, 10, 18, 13, 15, 13, 8, 20, 5, 17 },
	},
	Post = { { 3, 6, 21, 6, 21, 18, 3, 18, 3, 6, 12, 13, 21, 6 } },
	Sanitation = {
		{ 4, 7, 20, 7 },
		{ 9, 5, 15, 5 },
		{ 6, 8, 7, 20, 17, 20, 18, 8 },
		{ 10, 10, 10, 17 },
		{ 14, 10, 14, 17 },
	},
	CarCourier = {
		{ 3, 8, 15, 8, 15, 16, 3, 16, 3, 8 },
		{ 15, 10, 18, 10, 21, 13, 21, 16, 15, 16 },
		{ 6, 17, 8, 17 },
		{ 17, 17, 19, 17 },
	},
	Tram = {
		{ 5, 9, 19, 9, 19, 17, 5, 17, 5, 9 },
		{ 5, 14, 19, 14 },
		{ 7, 20, 10, 17 },
		{ 17, 20, 14, 17 },
		{ 9, 6, 12, 3, 15, 6, 12, 9, 9, 6 },
	},
	Trolley = {
		{ 4, 10, 20, 10, 20, 17, 4, 17, 4, 10 },
		{ 8, 10, 13, 4 },
		{ 13, 10, 18, 4 },
		{ 5, 14, 18, 14 },
		{ 7, 18, 9, 18 },
		{ 15, 18, 17, 18 },
	},
	-- Public places a child looks for on the map: each gets its own picture.
	Station = {
		{ 6, 4, 18, 4, 18, 17, 6, 17, 6, 4 },
		{ 6, 11, 18, 11 },
		{ 8, 20, 10, 17 },
		{ 16, 20, 14, 17 },
		{ 8, 14, 10, 14 },
		{ 14, 14, 16, 14 },
	},
	Clinic = {
		{ 10, 4, 14, 4, 14, 20, 10, 20, 10, 4 },
		{ 4, 10, 20, 10, 20, 14, 4, 14, 4, 10 },
	},
	Police = {
		{ 12, 3, 20, 6, 19, 13, 12, 21, 5, 13, 4, 6, 12, 3 },
		{ 9, 11, 11, 14, 15, 9 },
	},
	CityHall = {
		{ 3, 9, 12, 4, 21, 9, 3, 9 },
		{ 5, 10, 5, 18 },
		{ 9, 10, 9, 18 },
		{ 15, 10, 15, 18 },
		{ 19, 10, 19, 18 },
		{ 3, 19, 21, 19 },
	},
	Minibus = {
		{ 3, 10, 6, 7, 16, 7, 21, 12, 21, 16, 3, 16, 3, 10 },
		{ 6, 12, 18, 12 },
		{ 11, 8, 11, 12 },
		{ 6, 17, 8, 17 },
		{ 16, 17, 18, 17 },
	},
}
local Symbols = {}
function Symbols.draw(parent: Frame, name: string): boolean
	local lines = symbols[name]
	if not lines then
		return false
	end
	local tile = E.frame(
		parent,
		"Symbol",
		UDim2.fromScale(0.04, 0.04),
		UDim2.fromScale(0.92, 0.92),
		Color3.fromRGB(72, 48, 24)
	)
	E.corner(tile, 5)
	E.stroke(tile, Color3.fromRGB(251, 190, 94), 1)
	for _, path in lines do
		for i = 3, #path, 2 do
			local a = Vector2.new(path[i - 2], path[i - 1])
			local b = Vector2.new(path[i], path[i + 1])
			local mid = (a + b) / 48
			local stroke = E.frame(
				tile,
				"Stroke",
				UDim2.fromScale(mid.X, mid.Y),
				UDim2.fromScale((a - b).Magnitude / 24, 0.074),
				Color3.fromRGB(255, 218, 160)
			)
			stroke.AnchorPoint = Vector2.one * 0.5
			stroke.Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
		end
	end
	return true
end
return Symbols
