--!strict
local E = require(script.Parent.Elements)
local Icon = require(script.Parent.Icon)
local Theme = require(script.Parent.Theme)
local WorldMarker = {}
function WorldMarker.create(
	anchor: BasePart,
	kind: string,
	_title: string,
	distance: string,
	height: number?,
	compact: boolean?
): BillboardGui
	local width, extent = if compact then 72 else 88, if compact then 48 else 64
	local gui = Instance.new("BillboardGui")
	gui.Name, gui.Adornee, gui.Size = "WorldMarker", anchor, UDim2.fromOffset(width, extent + 28)
	gui.Active, gui.AlwaysOnTop, gui.LightInfluence = false, false, 0
	gui.MaxDistance, gui.StudsOffsetWorldSpace = 45, Vector3.new(0, height or 0, 0)
	local tile = E.frame(
		gui,
		"IconTile",
		UDim2.fromOffset((width - extent) / 2, 0),
		UDim2.fromOffset(extent, extent)
	)
	tile.Active = false
	Icon.create(tile, kind, 0, 0, extent)
	local caption =
		E.frame(gui, "Caption", UDim2.fromOffset(0, extent), UDim2.fromOffset(width, 26))
	caption.Active = false
	local label = E.label(
		caption,
		distance,
		0,
		0,
		width,
		26,
		if compact then 15 else 18,
		Color3.new(1, 1, 1),
		Theme.Fonts.Strong
	)
	label.TextXAlignment, label.TextStrokeColor3, label.TextStrokeTransparency =
		Enum.TextXAlignment.Center, Theme.Colors.Ink, 0.1
	gui.Parent = anchor
	return gui
end
-- The goal pin over the world: a round badge with the place's picture, a pointer to the
-- exact spot and the distance underneath. Shown at any distance, so a child can always
-- see where to go.
function WorldMarker.projected(parent: Instance, kind: string, compact: boolean): Frame
	local badge = if compact then 40 else 50
	local frame =
		E.frame(parent, "CurrentGoal", UDim2.new(), UDim2.fromOffset(badge + 40, badge + 34))
	frame.AnchorPoint, frame.Active = Vector2.new(0.5, 1), false
	local pointer = E.frame(
		frame,
		"Pointer",
		UDim2.fromOffset((badge + 40) / 2, badge + 2),
		UDim2.fromOffset(14, 14),
		Theme.Colors.HUDAccessory
	)
	pointer.AnchorPoint, pointer.Rotation = Vector2.one * 0.5, 45
	local ring = E.frame(
		frame,
		"Badge",
		UDim2.fromOffset(20, 0),
		UDim2.fromOffset(badge, badge),
		Theme.Colors.HUDAccessory
	)
	E.corner(ring, badge)
	local fill = E.frame(
		ring,
		"Fill",
		UDim2.fromOffset(3, 3),
		UDim2.fromOffset(badge - 6, badge - 6),
		Theme.Colors.HUD
	)
	E.corner(fill, badge)
	local inner = badge - 14
	Icon.create(fill, kind, (badge - 6 - inner) / 2, (badge - 6 - inner) / 2, inner)
	local pill = E.frame(
		frame,
		"DistancePill",
		UDim2.fromOffset(4, badge + 10),
		UDim2.fromOffset(badge + 32, 22),
		Theme.Colors.HUD
	)
	pill.BackgroundTransparency = 0.1
	E.corner(pill, 11)
	local label =
		E.label(pill, "", 0, 0, badge + 32, 22, 14, Theme.Colors.HUDText, Theme.Fonts.Numbers)
	label.Name, label.TextXAlignment = "Distance", Enum.TextXAlignment.Center
	return frame
end
return WorldMarker
