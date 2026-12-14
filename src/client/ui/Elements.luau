--!strict
local Theme = require(script.Parent.Theme)
local E = {}
function E.frame(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	color: Color3?
): Frame
	local f = Instance.new("Frame")
	f.Name, f.Position, f.Size, f.BorderSizePixel = name, position, size, 0
	f.BackgroundColor3 = color or Theme.Colors.Surface
	f.BackgroundTransparency = if color then 0 else 1
	f.Parent = parent
	return f
end
function E.corner(object: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius, c.Parent = UDim.new(0, radius), object
end
function E.stroke(object: GuiObject, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color, s.Thickness, s.Parent = color or Theme.Colors.Border, thickness or 1, object
	return s
end
function E.label(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number?,
	color: Color3?,
	font: Font?
): TextLabel
	local t = Instance.new("TextLabel")
	t.Name, t.Text, t.BackgroundTransparency = "Label", value, 1
	t.Position, t.Size = UDim2.fromOffset(x, y), UDim2.fromOffset(w, h)
	t.FontFace, t.TextSize = font or Theme.Fonts.Body, math.max(14, size or Theme.Text.Body)
	t.TextColor3, t.TextXAlignment, t.TextYAlignment =
		(if color == Theme.Colors.Accent and (size or Theme.Text.Body) < 19
			then Theme.Colors.AccentEdge
			else color or Theme.Colors.Ink),
		Enum.TextXAlignment.Left,
		Enum.TextYAlignment.Center
	t.TextWrapped, t.Parent = true, parent
	return t
end
function E.pill(
	parent: Instance,
	value: string,
	x: number,
	y: number,
	w: number,
	color: Color3?,
	background: Color3?
): Frame
	local f = E.frame(
		parent,
		"Badge",
		UDim2.fromOffset(x, y),
		UDim2.fromOffset(w, 28),
		background or Theme.Colors.AccentSoft
	)
	E.corner(f, Theme.Radius.Small)
	local t =
		E.label(f, value, 8, 0, w - 16, 28, 14, color or Theme.Colors.Accent, Theme.Fonts.Strong)
	t.TextXAlignment = Enum.TextXAlignment.Center
	return f
end
function E.line(parent: Instance, a: Vector2, b: Vector2, color: Color3, width: number?): Frame
	local d = b - a
	local f = E.frame(
		parent,
		"Line",
		UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2),
		UDim2.fromOffset(d.Magnitude, width or 2),
		color
	)
	f.AnchorPoint, f.Rotation = Vector2.new(0.5, 0.5), math.deg(math.atan2(d.Y, d.X))
	E.corner(f, 2)
	return f
end
return E
