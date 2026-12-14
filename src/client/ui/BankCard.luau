--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local E = require(script.Parent.Elements)
local Theme = require(script.Parent.Theme)
local Designs = require(game.ReplicatedStorage.Shared.civic.BankDesigns)
local Art = {}
function Art.create(
	parent: Instance,
	x: number,
	y: number,
	w: number,
	h: number,
	variant: number,
	id: string?,
	holder: string?,
	version: number?
): Frame
	local design = Designs.displayId(variant, if id then version else Designs.Version)
	local small = w < 180
	local header = if small then 20 else 0
	local frame = E.frame(
		parent,
		"BankCard",
		UDim2.fromOffset(x, y),
		UDim2.fromOffset(w, h),
		Theme.Colors.Surface
	)
	E.corner(frame, if small then 10 else 20)
	local image = Instance.new("ImageLabel")
	image.Name, image.Image, image.BackgroundTransparency, image.Active =
		"DesignArtwork", Designs.Images[design], 1, false
	image.Position, image.Size, image.Parent =
		UDim2.fromOffset(0, header), UDim2.new(1, 0, 1, -header), frame
	E.corner(image, if small then 8 else 20)
	local bank = E.label(
		frame,
		L10n.text("Text.c6a66c7f5418"),
		if small then 4 else w * 0.07,
		if small then 0 else h * 0.08,
		w - 16,
		if small then 18 else 28,
		if small then 11 else 20,
		if small then Theme.Colors.Ink else Color3.new(1, 1, 1),
		Theme.Fonts.Strong
	)
	bank.Name, bank.TextWrapped = "BankName", false
	if not small then
		bank.TextStrokeColor3, bank.TextStrokeTransparency = Theme.Colors.Ink, 0.4
		local name = holder or L10n.text("Text.ffa6bb631054")
		local fontSize = math.clamp(w * 0.057, 14, 23)
		local owner = E.label(
			frame,
			name,
			w * 0.07,
			h * 0.77,
			w * 0.86,
			h * 0.16,
			fontSize,
			Color3.new(1, 1, 1),
			Theme.Fonts.Strong
		)
		if holder then
			owner:SetAttribute("LocalizationVerbatim", true)
		end
		owner.Name, owner.TextStrokeColor3, owner.TextStrokeTransparency =
			"CardHolder", Theme.Colors.Ink, 0.35
		owner.TextWrapped, owner.TextScaled = false, true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MinTextSize, limit.MaxTextSize, limit.Parent = 14, fontSize, owner
	end
	return frame
end
return Art
