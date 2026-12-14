--!strict
local Card = require(script.Parent.Card)
local E = require(script.Parent.Elements)
local Icon = require(script.Parent.Icon)
local Theme = require(script.Parent.Theme)
local Motion = require(script.Parent.Motion)
local Toast = {}
function Toast.create(parent: Instance, value: string, duration: number?): Frame
	local card = Card.create(parent, UDim2.new(0.5, 0, 1, -86), UDim2.new(1, -24, 0, 52))
	card.AnchorPoint, card.AutomaticSize = Vector2.new(0.5, 1), Enum.AutomaticSize.Y
	local max = Instance.new("UISizeConstraint")
	max.MaxSize, max.Parent = Vector2.new(440, 10000), card
	Icon.create(card, "Check", 16, 16, 24, Theme.Colors.Success)
	local label = E.label(card, value, 52, 8, 1, 38, 16, Theme.Colors.Ink, Theme.Fonts.Strong)
	label.Size, label.AutomaticSize = UDim2.new(1, -64, 0, 38), Enum.AutomaticSize.Y
	Motion.enter(card)
	if duration then
		task.delay(duration, function()
			if card.Parent then
				card:Destroy()
			end
		end)
	end
	return card
end
return Toast
