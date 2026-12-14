--!strict

-- Avatar idle bundles can outrank Roblox's Core sit animation. Elevate that existing
-- sit track only on the delivery bike, restoring its priority after dismount.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Pose = {}
function Pose.start()
	local changed: { [AnimationTrack]: Enum.AnimationPriority } = {}
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.2 then
			return
		end
		elapsed = 0
		local char = Players.LocalPlayer.Character
		local human = if char then char:FindFirstChildOfClass("Humanoid") else nil
		local seat = if human then human.SeatPart else nil
		local model = if seat then seat:FindFirstAncestorOfClass("Model") else nil
		if not model or model:GetAttribute("VehicleKernel") ~= "DeliveryBikeV1" then
			for track, priority in changed do
				track.Priority = priority
			end
			table.clear(changed)
			return
		end
		local animate = if char then char:FindFirstChild("Animate") else nil
		local sit = if animate then animate:FindFirstChild("sit") else nil
		local ids: { [string]: boolean } = {}
		if sit then
			for _, a in sit:GetChildren() do
				if a:IsA("Animation") then
					ids[a.AnimationId:match("%d+") or ""] = true
				end
			end
		end
		local animator = human and human:FindFirstChildOfClass("Animator")
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				if ids[track.Animation.AnimationId:match("%d+") or ""] and not changed[track] then
					changed[track], track.Priority = track.Priority, Enum.AnimationPriority.Action
				end
			end
		end
	end)
end
return Pose
