--!strict
local Text = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local UI = script.Parent.Parent.ui
local Button, E = require(UI.Button), require(UI.Elements)
local Wheel = {}
-- Native Animate commands plus Roblox-authored zero-price catalogue emotes.
local choices = {
	{ "Wave", "wave" },
	{ "Point", "point" },
	{ "Cheer", "cheer" },
	{ "Laugh", "laugh" },
	{ "Dance", "dance" },
	{ "Dance2", "dance2" },
	{ "Dance3", "dance3" },
	{ "Sit", "sit" },
	{ "Clap", "Applaud", 10713966026 },
	{ "Bye", "Hello", 10714359093 },
	{ "Salute", "Salute", 10714389988 },
	{ "Shrug", "Shrug", 10714374484 },
	{ "Tilt", "Tilt", 10714338461 },
	{ "Stadium", "Stadium", 10714356920 },
}
local function play(row: any)
	local character = game:GetService("Players").LocalPlayer.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not human or human.Health <= 0 or human.SeatPart then
		return
	end
	if row[2] == "sit" then
		human.Sit = true
		return
	end
	local animate = character:FindFirstChild("Animate")
	local command = animate and animate:FindFirstChild("PlayEmote")
	if not command or not command:IsA("BindableFunction") then
		return
	end
	if row[3] then
		-- The catalogue lists an emote wrapper. Animate needs the AnimationId inside it.
		local name = "CityEmote_" .. row[2]
		local clip = animate:FindFirstChild(name)
		if not clip then
			local animation = Instance.new("Animation")
			animation.Name, animation.AnimationId = name, "rbxassetid://" .. row[3]
			animation.Parent = animate
			clip = animation
		end
		command:Invoke(clip)
	else
		command:Invoke(row[2])
	end
end
-- Pose silhouettes use the same shoulder and hip anchors; hands and knees distinguish gestures.
local poses = {
	Wave = { 4, 14, 18, 2, 6, 23, 18, 23 },
	Point = { 5, 15, 23, 8, 7, 23, 18, 23 },
	Cheer = { 2, 2, 22, 2, 5, 22, 20, 22 },
	Laugh = { 9, 13, 17, 5, 8, 23, 16, 23 },
	Dance = { 2, 6, 21, 10, 3, 20, 17, 23 },
	Dance2 = { 6, 1, 21, 13, 9, 23, 21, 17 },
	Dance3 = { 2, 12, 21, 3, 3, 16, 19, 23 },
	Sit = { 6, 13, 18, 13, 3, 20, 21, 20 },
	Clap = { 16, 8, 18, 7, 7, 23, 17, 23 },
	Bye = { 5, 15, 22, 4, 7, 23, 18, 23 },
	Salute = { 6, 16, 14, 3, 9, 23, 15, 23 },
	Shrug = { 2, 8, 22, 8, 7, 23, 17, 23 },
	Tilt = { 2, 14, 18, 10, 3, 23, 16, 23 },
	Stadium = { 1, 3, 22, 2, 3, 19, 18, 23 },
}
local Theme = require(UI.Theme)
local function icon(face: Frame, name: string, width: number)
	local glyph =
		E.frame(face, "Pose", UDim2.fromOffset((width - 24) / 2, 2), UDim2.fromOffset(24, 24))
	local ink = Theme.Colors.AccentEdge
	local body = poses[name]
	local shoulder = Vector2.new(12, 9)
	local hip = Vector2.new(12, if name == "Sit" then 17 else 15)
	local head = E.frame(
		glyph,
		"Head",
		UDim2.fromOffset(if name == "Tilt" then 6 else 9, 1),
		UDim2.fromOffset(6, 6),
		ink
	)
	E.corner(head, 3)
	E.line(glyph, shoulder, hip, ink, 2.5)
	for n = 1, 7, 2 do
		local side = if n % 4 == 1 then -1 else 1
		local leg = n > 4
		local start = if leg then hip else shoulder
		local tip = Vector2.new(body[n], body[n + 1])
		local joint = if leg and name == "Sit"
			then Vector2.new(tip.X, start.Y)
			else start:Lerp(tip, 0.52) + Vector2.new(side * 1.5, if leg then -0.8 else 2)
		E.line(glyph, start, joint, ink, 2.2)
		E.line(glyph, joint, tip, ink, 2.2)
	end
end
function Wheel.render(gui: ScreenGui, close: () -> ()): Frame
	local page = 1
	local size = gui.AbsoluteSize
	local extent = math.min(258, size.X - 12, size.Y - 12)
	local group =
		E.frame(gui, "EmoteWheel", UDim2.new(1, -8, 0.5, 0), UDim2.fromOffset(extent, extent))
	group.AnchorPoint = Vector2.new(1, 0.5)
	if size.X < size.Y then
		group.AnchorPoint, group.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -8)
	end
	local diameter = math.max(48, math.min(62, math.floor(extent * 0.24)))
	local center = extent / 2
	local radius = center - diameter * 0.52
	local function draw()
		group:ClearAllChildren()
		for i = 1, 8 do
			local row = choices[(page - 1) * 7 + i]
			local angle = (i - 1) * math.pi / 4 - math.pi / 2
			local cancel = i == 8
			local label = if cancel then "×" else Text.text("PX." .. row[1])
			local b = Button.create(
				group,
				label,
				UDim2.fromOffset(
					center + radius * math.cos(angle),
					center + radius * math.sin(angle)
				),
				UDim2.fromOffset(diameter, diameter),
				function()
					close()
					if not cancel then
						play(row)
					end
				end,
				true
			)
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Name = if cancel then "CloseEmotes" else "Emote_" .. row[2]
			b.BackgroundColor3 = Theme.Colors.Surface
			local face = b.Face
			face.UICorner.CornerRadius = UDim.new(0.5, 0)
			if not cancel then
				icon(face, row[1], diameter)
				local caption = face.Caption
				caption.Position, caption.Size = UDim2.fromOffset(3, 27), UDim2.new(1, -6, 1, -32)
				caption.TextScaled = true
				local limits = Instance.new("UITextSizeConstraint")
				limits.MinTextSize, limits.MaxTextSize, limits.Parent = 9, 14, caption
			end
		end
		local nextPage = Button.create(
			group,
			tostring(page) .. " / 2  ›",
			UDim2.fromOffset(center, center),
			UDim2.fromOffset(diameter, 48),
			function()
				page = 3 - page
				draw()
			end
		)
		nextPage.Name, nextPage.AnchorPoint, nextPage.TextSize =
			"NextEmotes", Vector2.new(0.5, 0.5), 14
	end
	draw()
	return group
end
return Wheel
