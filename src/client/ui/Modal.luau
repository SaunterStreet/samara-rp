--!strict
local E = require(script.Parent.Elements)
local Card = require(script.Parent.Card)
local Button = require(script.Parent.Button)
local Theme = require(script.Parent.Theme)
local Motion = require(script.Parent.Motion)
local Modal = {}
function Modal.create(parent: Instance, size: Vector2, onClose: (() -> ())?): (Frame, Frame)
	local overlay = E.frame(
		parent,
		"ModalOverlay",
		UDim2.fromScale(0, 0),
		UDim2.fromScale(1, 1),
		Theme.Colors.Scrim
	)
	overlay.BackgroundTransparency, overlay.Active = Theme.Glass.Scrim, true
	local panel = Card.create(
		overlay,
		UDim2.new(0.5, -size.X / 2, 0.5, -size.Y / 2),
		UDim2.fromOffset(size.X, size.Y)
	)
	local close = Button.create(
		panel,
		"×",
		UDim2.new(1, -64, 0, 16),
		UDim2.fromOffset(48, 48),
		function()
			overlay:Destroy()
			if onClose then
				onClose()
			end
		end,
		true
	)
	close.Name = "CloseModal"
	close.TextSize = 28
	Motion.enter(panel)
	return panel, overlay
end
return Modal
