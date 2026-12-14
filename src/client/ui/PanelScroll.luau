--!strict
-- Keep text and controls at physical size when a form is taller than the screen.
local PanelScroll = {}
function PanelScroll.body(
	parent: Instance,
	y: number,
	width: number,
	visibleHeight: number,
	contentHeight: number
): Frame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name, scroll.BorderSizePixel, scroll.BackgroundTransparency = "PanelScroll", 0, 1
	scroll.Position, scroll.Size = UDim2.fromOffset(0, y), UDim2.fromOffset(width, visibleHeight)
	scroll.CanvasSize, scroll.ScrollBarThickness = UDim2.fromOffset(0, contentHeight), 4
	scroll.ScrollingDirection, scroll.Parent = Enum.ScrollingDirection.Y, parent
	local content = Instance.new("Frame")
	content.Name, content.BackgroundTransparency = "Content", 1
	content.Size, content.Parent = UDim2.fromOffset(width - 5, contentHeight), scroll
	return content
end
return table.freeze(PanelScroll)
