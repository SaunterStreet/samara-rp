--!strict

local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Marker = require(script.Parent.Parent.ui.WorldMarker)
local ModalState = require(script.Parent.Parent.ui.ModalState)
local Icon = require(script.Parent.Parent.ui.Icon)
local L10n = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local Controller = {}
function Controller.start(): () -> ()
	local player = Players.LocalPlayer
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.DisplayOrder, screen.ResetOnSpawn = "WorldQuestMarker", 1, false
	screen.ScreenInsets, screen.ZIndexBehavior = Enum.ScreenInsets.None, Enum.ZIndexBehavior.Sibling
	screen.Parent = player:WaitForChild("PlayerGui")
	local edge = Icon.create(screen, "Player", 0, 0, 24)
	edge.Name, edge.Visible, edge.AnchorPoint = "OffscreenObjective", false, Vector2.one * 0.5
	local frame: Frame? = nil
	local kind, compact = "", false
	local binding = "SamaraQuestMarkerV2"
	Run:BindToRenderStep(binding, Enum.RenderPriority.Camera.Value + 2, function()
		local pg, camera = player.PlayerGui, workspace.CurrentCamera
		edge.Visible = false
		local pin = pg:GetAttribute("NavigationPin")
		local target = pin or pg:GetAttribute("QuestMarkerPosition")
		local root = player.Character
			and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if
			typeof(target) ~= "Vector3"
			or not root
			or not camera
			or ModalState.blocked(pg)
			or pg:GetAttribute("HudMenuOpen")
			or pg:GetAttribute("VehicleMenuOpen")
			or (
				player:GetAttribute("InteriorId")
				and (pin or not pg:GetAttribute("QuestMarkerInside"))
			)
		then
			if frame then
				frame.Visible = false
			end
			return
		end
		local k = if pin then "Map" else tostring(pg:GetAttribute("QuestMarkerIcon") or "Book")
		local small = game.UserInputService.TouchEnabled or camera.ViewportSize.Y < 600
		if not frame or k ~= kind or small ~= compact then
			if frame then
				frame:Destroy()
			end
			kind, compact = k, small
			frame = Marker.projected(screen, k, small)
		end
		local offset = if pg:GetAttribute("QuestMarkerInside")
			then Vector3.new(0, 6, 0)
			elseif k == "Book" then Vector3.new(8, 8, 0)
			elseif k == "Bank" then Vector3.new(0, 8, -7)
			else Vector3.new(0, 8, 0)
		local point, visible = camera:WorldToViewportPoint(target + offset)
		local distance = (root.Position - target).Magnitude * 0.28
		local insets = game:GetService("GuiService"):GetGuiInset()
		local view = camera.ViewportSize
		local top = insets.Y + (if view.X < 540 then 114 else 66)
		local nearMap = point.X < insets.X + 125 and point.Y < top + 112
		local inBottomHud = point.Y > view.Y - 130 and (point.X < 130 or point.X > view.X - 270)
		local pill = frame:FindFirstChild("DistancePill")
		local text = pill and pill:FindFirstChild("Distance")
		if text and text:IsA("TextLabel") then
			text.Text = L10n.distance(distance)
		end
		frame.Visible = visible
			and point.Z > 0
			and distance > 3
			and point.Y > top + frame.AbsoluteSize.Y
			and not nearMap
			and not inBottomHud
			and not pg:GetAttribute("HudMenuOpen")
			and not pg:GetAttribute("VehicleMenuOpen")
		frame.Position = UDim2.fromOffset(point.X, point.Y)
		if not visible or point.Z <= 0 then
			-- Project the direction in camera space. Mirrored pixels from a target
			-- behind the lens would otherwise point to the wrong side of the screen.
			local localPoint = camera.CFrame:PointToObjectSpace(target)
			local v = Vector2.new(localPoint.X, -localPoint.Y)
			if localPoint.Z > 0 then
				v = Vector2.new(
					localPoint.X,
					math.max(view.Y * 0.10, math.abs(localPoint.Z) * 0.6 - localPoint.Y)
				)
			end
			if v.Magnitude < 0.001 then
				v = Vector2.new(0, 1)
			end
			local left, right = insets.X + 24, view.X - 24
			local upper, lower =
				math.min(top + 24, view.Y * 0.42), view.Y - (if small then 106 else 88)
			local middle = Vector2.new((left + right) / 2, (upper + lower) / 2)
			local half = Vector2.new((right - left) / 2, math.max(10, (lower - upper) / 2))
			local factor = math.min(
				half.X / math.max(math.abs(v.X), 0.001),
				half.Y / math.max(math.abs(v.Y), 0.001)
			)
			local at = middle + v * factor
			if at.X < 138 and at.Y < top + 112 then
				at = Vector2.new(138, at.Y)
			end
			edge.Position = UDim2.fromOffset(at.X, at.Y)
			edge.Rotation = math.deg(math.atan2(v.X, -v.Y))
			edge.Visible = true
		end
	end)
	local closed = false
	local function stop()
		if closed then
			return
		end
		closed = true
		Run:UnbindFromRenderStep(binding)
		screen:Destroy()
	end
	screen.Destroying:Once(stop)
	return stop
end
return Controller
