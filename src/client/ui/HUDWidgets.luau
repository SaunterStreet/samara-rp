--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local E = require(script.Parent.Elements)
local Icons = require(script.Parent.HUDIcons)
local Theme = require(script.Parent.Theme)
local Motion = require(script.Parent.Motion)
local HUD = {}

local function card(
	parent: Instance,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number
): Frame
	local f =
		E.frame(parent, name, UDim2.fromOffset(x, y), UDim2.fromOffset(w, h), Theme.Colors.HUD)
	f.BackgroundTransparency = 0.08
	E.corner(f, 9)
	return f
end

function HUD.summary(
	parent: Instance,
	x: number,
	y: number,
	compact: boolean?,
	animate: boolean?
): Frame
	local f = card(parent, "MoneyLevel", x, y, if compact then 176 else 206, 34)
	Icons.create(f, "Wallet", 8, 9, 16, Theme.Colors.HUDAccessory)
	local balance =
		E.label(f, L10n.money(12450), 30, 0, 85, 34, 16, Theme.Colors.HUDText, Theme.Fonts.Numbers)
	E.label(
		f,
		L10n.text("Hud.Level") .. " 2",
		119,
		0,
		52,
		34,
		14,
		Theme.Colors.HUDAccessory,
		Theme.Fonts.Strong
	)
	if animate then
		Motion.count(balance, 11950, 12450, L10n.money)
	end
	return f
end

function HUD.quest(parent: Instance, x: number, y: number, w: number, _compact: boolean?): Frame
	local f = card(parent, "CurrentQuest", x, y, w, 44)
	Icons.create(f, "Flag", 9, 13, 18, Theme.Colors.HUDAccessory)
	local title = E.label(
		f,
		L10n.text("Text.687b7210111e"),
		34,
		0,
		w - 100,
		44,
		15,
		Theme.Colors.HUDText,
		Theme.Fonts.Strong
	)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	local d = E.label(
		f,
		L10n.distance(120),
		w - 64,
		0,
		54,
		44,
		14,
		Theme.Colors.HUDAccessory,
		Theme.Fonts.Strong
	)
	d.TextXAlignment = Enum.TextXAlignment.Right
	return f
end
return HUD
