--!strict
-- MOCKUPS ONLY. This file is absent from the live game's Rojo tree.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local ContentProvider = game:GetService("ContentProvider")
local UIS = game:GetService("UserInputService")
local Art = require(script.Parent.Art)
local Map = require(script.Parent.MapView)
local Gallery = require(script.Parent.Gallery)
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local host = script.Parent
local connections = {}
host:SetAttribute("Screen", "hud-walk")
host:SetAttribute("CardDesign", 1)
host:SetAttribute("TheoryIndex", 1)
local gui = Instance.new("ScreenGui")
gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn = "SamaraUIV2Mockups", true, false
gui.DisplayOrder, gui.ZIndexBehavior, gui.Parent = 120, Enum.ZIndexBehavior.Sibling, playerGui
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
end)
task.spawn(function()
	local images = { Art.Images.Icons, Art.Images.Map }
	for _, id in Art.Images.Cards do
		table.insert(images, id)
	end
	for _, id in Art.Images.Theory do
		table.insert(images, id)
	end
	ContentProvider:PreloadAsync(images)
end)
local function hideTouch(object: Instance)
	if object.Name == "TouchGui" and object:IsA("ScreenGui") then
		object.Enabled = false
		table.insert(
			connections,
			object:GetPropertyChangedSignal("Enabled"):Connect(function()
				if object.Enabled then
					object.Enabled = false
				end
			end)
		)
	end
end
for _, child in playerGui:GetChildren() do
	hideTouch(child)
end
table.insert(connections, playerGui.ChildAdded:Connect(hideTouch))
local E = require(host.UI.Elements)
local Theme = require(host.UI.Theme)
local marker: Frame? = nil
local markerPosition = Vector3.new(-3, 11, 356)
local camera = workspace.CurrentCamera
local function setCamera()
	local s = host:GetAttribute("Screen")
	local position, target = Vector3.new(-47, 11, 300), Vector3.new(-8, 6, 355)
	if s == "hud-drive" or s == "car" then
		position, target = Vector3.new(163, 8, 91), Vector3.new(175, 4, 75)
	elseif s == "markers" then
		position, target = Vector3.new(-19, 6.5, 331), Vector3.new(-3, 7, 356)
	end
	camera.CameraType, camera.CFrame = Enum.CameraType.Scriptable, CFrame.lookAt(position, target)
end
local function redraw()
	setCamera()
	gui:ClearAllChildren()
	Gallery.render(gui, host:GetAttribute("Screen") or "hud-walk", host)
	local s = host:GetAttribute("Screen")
	if s == "markers" or s == "hud-walk" then
		local small = camera.ViewportSize.Y < 650
		local width, height, iconSize =
			if small then 56 else 72, if small then 70 else 94, if small then 48 else 64
		marker = E.frame(gui, "WorldGoalProjection", UDim2.new(), UDim2.fromOffset(width, height))
		marker.AnchorPoint, marker.Active = Vector2.new(0.5, 1), false
		Art.icon(marker, "Passport", 4, 0, iconSize)
		local distance = E.label(
			marker,
			tostring(math.round((Map.Goal - Map.Player).Magnitude)) .. " м",
			0,
			iconSize,
			width,
			if small then 22 else 26,
			if small then 14 else 18,
			Color3.new(1, 1, 1),
			Theme.Fonts.Strong
		)
		distance.TextXAlignment, distance.TextStrokeTransparency = Enum.TextXAlignment.Center, 0.2
	else
		marker = nil
	end
end
for _, key in { "Screen", "CardDesign", "TheoryIndex", "Answer" } do
	table.insert(connections, host:GetAttributeChangedSignal(key):Connect(redraw))
end
table.insert(
	connections,
	UIS.InputBegan:Connect(function(input, processed)
		if processed or UIS:GetFocusedTextBox() then
			return
		end
		if input.KeyCode == Enum.KeyCode.M then
			host:SetAttribute(
				"Screen",
				if host:GetAttribute("Screen") == "map" then "hud-walk" else "map"
			)
		elseif input.KeyCode == Enum.KeyCode.F6 or input.KeyCode == Enum.KeyCode.F7 then
			local screens = {
				"hud-walk",
				"hud-drive",
				"map",
				"markers",
				"bank",
				"theory",
				"transport",
				"phone",
				"passport",
				"job",
				"car",
				"reward",
				"icons",
			}
			local index = table.find(screens, host:GetAttribute("Screen")) or 1
			local step = if input.KeyCode == Enum.KeyCode.F6 then 1 else -1
			host:SetAttribute("Screen", screens[(index - 1 + step) % #screens + 1])
		end
	end)
)
camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, 65
table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(redraw))
RunService:BindToRenderStep("SamaraUIV2Camera", Enum.RenderPriority.Camera.Value + 20, function()
	setCamera()
	if marker and marker.Parent then
		local point, onScreen = camera:WorldToViewportPoint(markerPosition)
		marker.Visible = onScreen and (camera.CFrame.Position - markerPosition).Magnitude <= 40
		marker.Position = UDim2.fromOffset(point.X, point.Y)
	end
	local character = player.Character
	if character then
		for _, p in character:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = 1
			end
		end
	end
end)
gui.Destroying:Connect(function()
	RunService:UnbindFromRenderStep("SamaraUIV2Camera")
	for _, c in connections do
		c:Disconnect()
	end
	if marker then
		marker:Destroy()
	end
end)
redraw()
