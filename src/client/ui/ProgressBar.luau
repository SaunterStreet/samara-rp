--!strict
local E = require(script.Parent.Elements)
local Theme = require(script.Parent.Theme)
local ProgressBar = {}
function ProgressBar.create(parent: Instance, position: UDim2, size: UDim2, ratio: number): Frame
	local track = E.frame(parent, "ProgressBar", position, size, Theme.Colors.Disabled)
	E.corner(track, 999)
	local fill = E.frame(
		track,
		"Fill",
		UDim2.fromOffset(0, 0),
		UDim2.fromScale(math.clamp(ratio, 0, 1), 1),
		Theme.Colors.Accent
	)
	E.corner(fill, 999)
	return track
end
return ProgressBar
