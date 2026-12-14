--!strict
local E = require(script.Parent.Elements)
local Theme = require(script.Parent.Theme)
local Card = {}
function Card.create(parent: Instance, position: UDim2, size: UDim2, color: Color3?): Frame
	local f = E.frame(parent, "Card", position, size, color or Theme.Colors.Surface)
	E.corner(f, Theme.Radius.Card)
	local edge = E.stroke(f, Color3.new(1, 1, 1), 1)
	edge.Transparency = 0.9
	return f
end
return Card
