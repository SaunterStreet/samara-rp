--!strict
-- Safety net: several scripted views (arrival flight, welcome shuttle, home arrival,
-- passenger window, photo mode) switch the camera to Scriptable. If any of them is
-- interrupted, the player is left with a frozen camera. When no scripted view is
-- active for a while, hand the camera back to the character.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")

local Guard = {}

local GRACE = 2.5

function Guard.start(): () -> ()
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local stuckFor = 0
	local conn = Run.Heartbeat:Connect(function(dt)
		local cam = workspace.CurrentCamera
		local char = player.Character
		local human = char and char:FindFirstChildOfClass("Humanoid")
		if not cam or not human or human.Health <= 0 then
			stuckFor = 0
			return
		end
		local scripted = cam.CameraType == Enum.CameraType.Scriptable
		local busy = human.SeatPart ~= nil
			or pg:GetAttribute("ArrivalActive") == true
			or pg:GetAttribute("WelcomeTourActive") == true
			or pg:GetAttribute("HouseholdOverlay") == true
			or pg:GetAttribute("PhotoModeActive") == true
			or cam:FindFirstChild("LocalPhotoFilter") ~= nil
		if not scripted or busy then
			stuckFor = 0
			return
		end
		stuckFor += dt
		if stuckFor >= GRACE then
			stuckFor = 0
			cam.CameraSubject = human
			cam.CameraType = Enum.CameraType.Custom
		end
	end)
	return function()
		conn:Disconnect()
	end
end

return Guard
