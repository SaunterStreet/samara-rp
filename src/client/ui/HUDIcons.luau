--!strict
-- Strokes share a 24 px grid at every density, with no uploaded textures.
local E = require(script.Parent.Elements)
local Theme = require(script.Parent.Theme)
local Icons = {}
local shapes: { [string]: { { number } } } = {
	Emotes = {
		{ 3, 9, 6, 4, 12, 2, 18, 4, 21, 9, 21, 15, 18, 20, 12, 22, 6, 20, 3, 15, 3, 9 },
		{ 7, 10, 9, 10 },
		{ 15, 10, 17, 10 },
		{ 7, 14, 10, 17, 14, 17, 17, 14 },
	},
	Wallet = {
		{ 3, 7, 18, 7, 18, 19, 3, 19, 3, 7, 15, 3, 15, 7 },
		{ 19, 11, 14, 11, 14, 15, 19, 15, 19, 11 },
	},
	Phone = { { 7, 2, 17, 2, 18, 3, 18, 21, 17, 22, 7, 22, 6, 21, 6, 3, 7, 2 }, { 10, 18, 14, 18 } },
	Menu = { { 3, 6, 21, 6 }, { 3, 12, 21, 12 }, { 3, 18, 21, 18 } },
	TurnRight = { { 7, 21, 7, 11, 11, 7, 19, 7 }, { 15, 3, 19, 7, 15, 11 } },
	TurnLeft = { { 17, 21, 17, 11, 13, 7, 5, 7 }, { 9, 3, 5, 7, 9, 11 } },
	Straight = { { 12, 21, 12, 4 }, { 7, 9, 12, 4, 17, 9 } },
	More = { { 4, 12, 5, 12 }, { 11, 12, 12, 12 }, { 18, 12, 19, 12 } },
	Flag = { { 5, 21, 5, 3, 20, 4, 16, 8, 20, 12, 5, 11 } },
	Left = { { 15, 4, 7, 12, 15, 20 } },
	Right = { { 8, 4, 16, 12, 8, 20 } },
	Brake = {
		{ 3, 7, 21, 7, 21, 17, 3, 17, 3, 7 },
		{ 7, 10, 7, 14 },
		{ 12, 10, 12, 14 },
		{
			17,
			10,
			17,
			14,
		},
	},
	Pedal = { { 8, 2, 16, 2, 16, 21, 8, 21, 8, 2 }, { 12, 6, 12, 17 } },
	Exit = { { 11, 3, 4, 3, 4, 21, 11, 21 }, { 9, 12, 22, 12 }, { 17, 7, 22, 12, 17, 17 } },
	Horn = { { 3, 10, 8, 10, 17, 5, 17, 19, 8, 14, 3, 14, 3, 10 }, { 20, 9, 22, 12, 20, 15 } },
	Lights = {
		{ 4, 7, 9, 7, 12, 10, 12, 14, 9, 17, 4, 17, 4, 7 },
		{ 15, 7, 21, 7 },
		{ 15, 12, 21, 12 },
		{
			15,
			17,
			21,
			17,
		},
	},
	Belt = { { 5, 19, 16, 5 }, { 11, 20, 19, 12 }, { 13, 15, 15, 17, 18, 14, 16, 12, 13, 15 } },
	Reset = { { 6, 8, 10, 4, 17, 5, 21, 10, 20, 16, 15, 20, 9, 19 }, { 4, 4, 4, 10, 10, 10 } },
	Map = {
		{ 3, 6, 9, 3, 16, 7, 21, 4, 21, 18, 16, 21, 9, 17, 3, 20, 3, 6 },
		{ 9, 3, 9, 17 },
		{
			16,
			7,
			16,
			21,
		},
	},
}
function Icons.create(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	extent: number,
	color: Color3?
): Frame
	local f = E.frame(parent, "Icon", UDim2.fromOffset(x, y), UDim2.fromOffset(extent, extent))
	local scale = extent / 24
	for _, path in shapes[name] or shapes.Flag do
		for i = 3, #path, 2 do
			E.line(
				f,
				Vector2.new(path[i - 2], path[i - 1]) * scale,
				Vector2.new(path[i], path[i + 1]) * scale,
				color or Theme.Colors.HUDText,
				math.max(1.7, 2 * scale)
			)
		end
	end
	return f
end
return Icons
