--!strict
local Layout = {}
local measurements = setmetatable({}, { __mode = "k" })
function Layout.caption(label: TextLabel)
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position, label.Size = UDim2.new(0, 48, 0.5, 0), UDim2.new(1, -60, 1, 0)
	label.AutomaticSize, label.TextWrapped = Enum.AutomaticSize.None, true
	label.TextXAlignment = Enum.TextXAlignment.Left
end
function Layout.fit(button: TextButton, caption: TextLabel, viewport: Vector2, hasTools: boolean?)
	local w = math.min(if viewport.Y < 600 then 264 else 320, math.max(110, viewport.X - 24))
	local state = measurements[button]
	if
		not state
		or state.width ~= w
		or state.fontSize ~= caption.TextSize
		or state.text ~= caption.Text
	then
		state = { text = caption.Text, fontSize = caption.TextSize, width = w, height = 52 }
		measurements[button] = state
	elseif not caption.TextFits and caption.AbsoluteSize.X > 0 then
		-- TextBounds is clipped to the label. Add room for another line and retain
		-- that height until the selection, language or viewport changes.
		state.height = math.min(
			math.max(52, viewport.Y * 0.45),
			state.height + math.ceil(caption.TextSize * 1.5)
		)
	end
	button.AnchorPoint, button.Position, button.Size =
		Vector2.new(0.5, 1),
		UDim2.new(0.5, 0, 1, if hasTools then -88 else -20),
		UDim2.fromOffset(w, state.height)
end
-- Keep both station actions outside the mobile jump target.
function Layout.transit(button: TextButton, gui: ScreenGui, playerGui: PlayerGui, welcome: boolean)
	local right = gui.AbsoluteSize.X - 12
	if game:GetService("UserInputService").TouchEnabled then
		local controls = playerGui:FindFirstChild("TouchGui")
		local menu = controls and controls:FindFirstChild("TouchControlFrame")
		local jump = menu and menu:FindFirstChild("JumpButton")
		if jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
			right = math.min(right, jump.AbsolutePosition.X - gui.AbsolutePosition.X - 10)
		else
			right -= 86
		end
	end
	local width = math.min(184, math.max(92, right - 8))
	button.AnchorPoint = Vector2.one
	button.Position = UDim2.new(0, right, 1, if welcome then -64 else -10)
	button.Size = UDim2.fromOffset(width, 48)
end
return Layout
