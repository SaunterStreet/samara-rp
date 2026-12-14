--!strict
local TweenService = game:GetService("TweenService")
local Theme = require(script.Parent.Theme)
local E = require(script.Parent.Elements)
local Motion = {}
function Motion.enter(panel: GuiObject, reduced: boolean?)
	if reduced then
		return
	end
	local scale = Instance.new("UIScale")
	scale.Scale, scale.Parent = 0.93, panel
	local tween = TweenService:Create(
		scale,
		TweenInfo.new(Theme.Motion.Enter, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	)
	panel.Destroying:Once(function()
		tween:Cancel()
	end)
	tween:Play()
end
function Motion.count(
	label: TextLabel,
	start: number,
	target: number,
	format: (number) -> string,
	reduced: boolean?
): () -> ()
	if reduced then
		label.Text = format(target)
		return function() end
	end
	local value = Instance.new("NumberValue")
	value.Value, value.Parent = start, label
	local tween = TweenService:Create(
		value,
		TweenInfo.new(Theme.Motion.Count, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Value = target }
	)
	local connection = value.Changed:Connect(function(n)
		label.Text = format(math.round(n))
	end)
	local completed: RBXScriptConnection? = nil
	local destroying: RBXScriptConnection? = nil
	local cleaned = false
	local function cancel()
		if cleaned then
			return
		end
		cleaned = true
		connection:Disconnect()
		if completed then
			completed:Disconnect()
		end
		if destroying then
			destroying:Disconnect()
		end
		tween:Cancel()
		value:Destroy()
	end
	destroying = label.Destroying:Once(cancel)
	completed = tween.Completed:Once(function()
		if label.Parent then
			label.Text = format(target)
		end
		cancel()
	end)
	label.Text = format(start)
	tween:Play()
	return cancel
end
function Motion.confetti(parent: GuiObject, frozen: boolean?): Frame
	local layer = E.frame(parent, "Confetti", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	local colors = {
		Theme.Colors.Accent,
		Theme.Colors.Sun,
		Theme.Categories.Transport,
		Theme.Categories.Shops,
		Theme.Colors.Coral,
	}
	local random = Random.new(27)
	local tweens: { Tween } = {}
	for i = 1, 28 do
		local x, y = random:NextNumber(0.05, 0.95), random:NextNumber(0.08, 0.8)
		local f = E.frame(
			layer,
			"ConfettiPiece",
			UDim2.fromScale(if frozen then x else 0.5, if frozen then y else 0.25),
			UDim2.fromOffset(random:NextInteger(7, 12), random:NextInteger(12, 20)),
			colors[(i - 1) % #colors + 1]
		)
		f.Rotation = random:NextInteger(-160, 160)
		E.corner(f, 3)
		if not frozen then
			local t = TweenService:Create(
				f,
				TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{
					Position = UDim2.fromScale(x, y + 0.15),
					Rotation = f.Rotation + 180,
					BackgroundTransparency = 1,
				}
			)
			table.insert(tweens, t)
			t:Play()
		end
	end
	layer.Destroying:Once(function()
		for _, t in tweens do
			t:Cancel()
		end
	end)
	if not frozen then
		task.delay(1.6, function()
			if layer.Parent then
				layer:Destroy()
			end
		end)
	end
	return layer
end
return Motion
