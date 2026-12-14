--!strict
-- Client-side readback at a real doorway after claiming or equipping an item.
local pl = game.Players.LocalPlayer
local button = pl.PlayerGui.InteractionPrompt.Interact
local hotbar = game:GetService("CoreGui").RobloxGui:FindFirstChild("Hotbar", true)
assert(hotbar, "The native Backpack hotbar is unavailable")
local function visible(v: Instance): boolean
	repeat
		if v:IsA("GuiObject") and not v.Visible or v:IsA("ScreenGui") and not v.Enabled then
			return false
		end
		v = v.Parent
	until not v
	return true
end
local overlaps = {}
local b = button.AbsolutePosition
local s = button.AbsoluteSize
for _, slot in hotbar:GetChildren() do
	if slot:IsA("GuiObject") and visible(slot) then
		local lo = b:Max(slot.AbsolutePosition)
		local hi = (b + s):Min(slot.AbsolutePosition + slot.AbsoluteSize)
		if hi.X > lo.X and hi.Y > lo.Y then
			table.insert(overlaps, { slot = slot.Name, area = (hi.X - lo.X) * (hi.Y - lo.Y) })
		end
	end
end
local bag = pl:FindFirstChildOfClass("Backpack")
local equipped = pl.Character and pl.Character:FindFirstChildWhichIsA("Tool")
return game:GetService("HttpService"):JSONEncode({
	tools = if bag then #bag:GetChildren() else 0,
	equipped = equipped and equipped.Name,
	promptVisible = visible(button),
	position = { b.X, b.Y },
	size = { s.X, s.Y },
	touch = game.UserInputService.TouchEnabled,
	room = pl:GetAttribute("InteriorId"),
	caption = button.Face.Caption.Text,
	intersections = overlaps,
})
