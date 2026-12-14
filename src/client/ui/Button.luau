--!strict
local TweenService = game:GetService("TweenService")
local Theme = require(script.Parent.Theme)
local E = require(script.Parent.Elements)
local Feedback = require(script.Parent.SoundFeedback)
local Button = {}
function Button.create(
	parent: Instance,
	label: string,
	position: UDim2,
	size: UDim2,
	action: (() -> ())?,
	secondary: boolean?
): TextButton
	assert(
		size.Y.Scale > 0 or size.Y.Offset >= Theme.Touch.Minimum,
		"Touch target must be at least 48px high"
	)
	local b = Instance.new("TextButton")
	b:SetAttribute("ThemedSound", true)
	b.Name, b.Text, b.Position, b.Size = "Button", label, position, size
	b.FontFace, b.TextSize = Theme.Fonts.Strong, 18
	local base = if secondary then Theme.Colors.AccentSoft else Theme.Colors.ButtonAccent
	b.BackgroundColor3, b.TextColor3 =
		base, if secondary then Theme.Colors.Ink else Theme.Colors.OnAccent
	b.BackgroundTransparency, b.TextTransparency = 1, 1
	b.AutoButtonColor, b.BorderSizePixel, b.Parent = false, 0, parent
	-- Older customizers also address the optional lower layer by name.
	local depth = E.frame(b, "Depth", UDim2.new(), UDim2.fromScale(1, 1))
	depth.Visible = false
	local face = E.frame(b, "Face", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), base)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	E.corner(face, Theme.Radius.Button)
	local stroke = E.stroke(face, Theme.Colors.Border, 1)
	-- A faint top sheen gives flat dark buttons a pressable edge.
	local sheen = Instance.new("UIGradient")
	sheen.Rotation = 90
	sheen.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(214, 222, 226))
	sheen.Parent = face
	local caption = E.label(face, label, 8, 0, 1, 1, 18, b.TextColor3, b.FontFace)
	caption.Name, caption.Size, caption.TextXAlignment =
		"Caption", UDim2.new(1, -16, 1, 0), Enum.TextXAlignment.Center
	-- Close buttons get a drawn cross: the × glyph renders tiny in Montserrat.
	local cross = E.frame(face, "CloseGlyph", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(16, 16))
	cross.AnchorPoint, cross.Visible = Vector2.new(0.5, 0.5), false
	for _, angle in { 45, -45 } do
		local bar = E.frame(
			cross,
			"Bar",
			UDim2.fromScale(0.5, 0.5),
			UDim2.new(1, 4, 0, 2),
			Theme.Colors.Ink
		)
		bar.AnchorPoint, bar.Rotation = Vector2.new(0.5, 0.5), angle
		E.corner(bar, 1)
	end
	local scale = Instance.new("UIScale")
	scale.Parent = face
	local function sync()
		local color = b.BackgroundColor3
		face.BackgroundColor3 = color
		stroke.Color = color:Lerp(Color3.new(1, 1, 1), 0.12)
		stroke.Transparency = 0.35
		caption.Text, caption.TextSize, caption.TextColor3, caption.FontFace =
			b.Text, b.TextSize, b.TextColor3, b.FontFace
		local closing = b.Text == "×"
		cross.Visible, caption.Visible = closing, not closing
		for _, bar in cross:GetChildren() do
			if bar:IsA("Frame") then
				bar.BackgroundColor3 = b.TextColor3
			end
		end
	end
	for _, property in { "Text", "TextSize", "TextColor3", "FontFace", "BackgroundColor3" } do
		b:GetPropertyChangedSignal(property):Connect(sync)
	end
	sync()
	local active: { Tween } = {}
	local function press(down: boolean)
		for _, t in active do
			t:Cancel()
		end
		table.clear(active)
		local reduced = b:GetAttribute("ReducedMotion") == true
		if reduced then
			return
		end
		local t = TweenService:Create(
			scale,
			TweenInfo.new(Theme.Motion.Press),
			{ Scale = if down then 0.96 else 1 }
		)
		local move = TweenService:Create(
			face,
			TweenInfo.new(Theme.Motion.Press),
			{ Position = UDim2.new(0.5, 0, 0.5, if down then 1 else 0) }
		)
		table.insert(active, t)
		table.insert(active, move)
		t:Play()
		move:Play()
	end
	b.MouseEnter:Connect(function()
		face.BackgroundColor3 = b.BackgroundColor3:Lerp(Color3.new(1, 1, 1), 0.08)
	end)
	b.MouseLeave:Connect(function()
		face.BackgroundColor3 = b.BackgroundColor3
		press(false)
	end)
	b.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			press(true)
		end
	end)
	b.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			press(false)
		end
	end)
	b.Activated:Connect(function()
		Feedback.tap(b)
		if action then
			action()
		end
	end)
	b.Destroying:Connect(function()
		for _, t in active do
			t:Cancel()
		end
	end)
	return b
end
return Button
