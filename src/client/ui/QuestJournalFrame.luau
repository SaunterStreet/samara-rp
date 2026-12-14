--!strict
local Input = game:GetService("UserInputService")
local E = require(script.Parent.Elements)
local Card = require(script.Parent.Card)

local Journal = {}
function Journal.create(viewport: Frame): (Frame, ScrollingFrame)
	local canvas = E.frame(viewport, "QuestCanvas", UDim2.new(), UDim2.fromScale(1, 1))
	local transform = Instance.new("UIScale")
	transform.Parent = canvas
	local card = Card.create(canvas, UDim2.fromScale(0.5, 0.5), UDim2.new())
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	local list = Instance.new("ScrollingFrame")
	list.Name, list.Position, list.Size =
		"Chapters", UDim2.fromOffset(20, 66), UDim2.new(1, -40, 1, -80)
	list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness = 1, 0, 4
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Parent = card

	-- CoreUISafeInsets are already excluded by the parent ScreenGui. Keep
	-- the same scrolling frame through rotations so Roblox retains its offset.
	local function resize()
		local size = viewport.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local scale = if Input.TouchEnabled
			then 1
			else math.clamp(math.min(size.X / 1280, size.Y / 720), 1, 2)
		transform.Scale = scale
		canvas.Size = UDim2.fromScale(1 / scale, 1 / scale)
		card.Size = UDim2.fromOffset(
			math.clamp((size.X - 24) / scale, 1, 490),
			math.clamp((size.Y - 24) / scale, 1, 500)
		)
	end
	viewport:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	return card, list
end
return table.freeze(Journal)
