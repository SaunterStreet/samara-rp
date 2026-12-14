--!strict
-- Read-only probe for the client command bar in a running Studio Play session.
local player = assert(game:GetService("Players").LocalPlayer, "Use the Play client")
local gui = player.PlayerGui
local inset, lowerInset = game:GetService("GuiService"):GetGuiInset()
local viewport = assert(workspace.CurrentCamera).ViewportSize
local tracked = {
	MoneyLevel = true,
	CityClock = true,
	CurrentQuest = true,
	Minimap = true,
	Phone = true,
	Menu = true,
	Speedometer = true,
	RoadWarning = true,
	MoreControls = true,
	PrototypeExit = true,
	PrototypeLeft = true,
	PrototypeRight = true,
	PrototypeBrake = true,
	PrototypeAccelerate = true,
	TramDoors = true,
	MenuActions = true,
	VehicleMenu = true,
	Timetable = true,
	Interact = true,
}
local function visible(object: Instance): boolean
	local child: Instance? = object
	while child and child ~= gui do
		if
			child:IsA("ScreenGui") and not child.Enabled
			or child:IsA("GuiObject") and not child.Visible
		then
			return false
		end
		child = child.Parent
	end
	return true
end
local function category(object: GuiObject): string?
	local name = object.Name
	if
		(name == "NextStop" or name == "WindowView" or name == "PassengerExit")
		and object:FindFirstAncestor("PassengerView")
	then
		return "hud"
	end
	if name == "CivicWindow" then
		return "modal"
	end
	if
		(name == "JumpButton" or name == "ThumbstickStart")
		and (object:IsA("ImageButton") or object:IsA("ImageLabel"))
		and object.ImageTransparency < 0.95
	then
		return "roblox"
	end
	if name == "Toggle" and object.Parent and object.Parent.Name == "DevPanel" then
		return "hud"
	end
	if name == "Timetable" and not object:FindFirstAncestor("StationAnnouncement") then
		return nil
	end
	if name == "Phone" and not (object.Parent and object.Parent.Name == "HUDCanvas") then
		return nil
	end
	if name == "CityClock" and object.BackgroundTransparency == 1 then
		return nil
	end
	return if tracked[name] then "hud" else nil
end
local boxes = {}
for _, object in gui:GetDescendants() do
	if not object:IsA("GuiObject") then
		continue
	end
	local group = category(object)
	if not group or not visible(object) then
		continue
	end
	local screen = object:FindFirstAncestorWhichIsA("ScreenGui")
	local top = if screen and screen.ScreenInsets ~= Enum.ScreenInsets.None then inset.Y else 0
	local at, size = object.AbsolutePosition, object.AbsoluteSize
	if size.X >= 1 and size.Y >= 1 then
		table.insert(boxes, {
			name = object.Name,
			group = group,
			x = math.round(at.X),
			y = math.round(at.Y + top),
			w = math.round(size.X),
			h = math.round(size.Y),
			path = object:GetFullName(),
		})
	end
end
local canvas = (gui :: any).SamaraHUD.HUDCanvas
local strokes = 0
for _, feature in canvas.Minimap:GetDescendants() do
	if feature:IsA("Frame") and feature.Name == "RoadGraphStroke" and feature.Visible then
		strokes += 1
	end
end
local title = canvas.CurrentQuest.QuestTitle
local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
local seat = human and human.SeatPart
return game:GetService("HttpService"):JSONEncode({
	boxes = boxes,
	visibleRoadStrokes = strokes,
	balance = canvas.MoneyLevel.Balance.Text,
	clock = canvas.MoneyLevel.CityClock.Text,
	locale = player:GetAttribute("InterfaceLocale"),
	device = game:GetService("StudioDeviceSimulatorService"):GetDeviceAsync(),
	touch = game:GetService("UserInputService").TouchEnabled,
	viewport = { viewport.X, viewport.Y },
	insets = { inset.X, inset.Y, lowerInset.X, lowerInset.Y },
	seat = seat and seat.Parent and seat.Parent.Name or "",
	caption = title.Text,
	distance = canvas.CurrentQuest.Distance.Text,
	drive = gui:GetAttribute("DrivingActive"),
	phone = gui:GetAttribute("CivicOverlay") == true,
	goalClips = title.TextBounds.X > title.AbsoluteSize.X + 1,
})
