--!strict
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Replicated = game:GetService("ReplicatedStorage")
local Transition = {}
function Transition.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn =
		"InteriorFade", 3000, true, false
	gui.Parent = player:WaitForChild("PlayerGui")
	local overlay = Instance.new("Frame")
	overlay.Size, overlay.BackgroundColor3, overlay.BackgroundTransparency, overlay.BorderSizePixel =
		UDim2.fromScale(1, 1), Color3.new(), 1, 0
	overlay.Parent = gui
	local token = 0
	local animation: Tween? = nil
	local function fade(alpha: number): Tween
		if animation then
			animation:Cancel()
		end
		local tween = TweenService:Create(
			overlay,
			TweenInfo.new(0.3, Enum.EasingStyle.Linear),
			{ BackgroundTransparency = alpha }
		)
		animation = tween
		tween:Play()
		return tween
	end
	task.spawn(function()
		local event = Replicated:WaitForChild("InteriorTransition") :: RemoteEvent
		event.OnClientEvent:Connect(
			function(stage: string, id: number, arrived: CFrame?, _exitFocus: Vector3?)
				if stage == "Fade" and id > token then
					token = id
					local tween = fade(0)
					task.spawn(function()
						if
							tween.Completed:Wait() == Enum.PlaybackState.Completed
							and token == id
						then
							event:FireServer(id)
						end
					end)
					task.delay(10, function()
						if token == id then
							fade(1)
						end
					end)
				elseif stage == "Reveal" and id == token then
					local char = player.Character
					local human = char and char:FindFirstChildOfClass("Humanoid")
					local root = char and char:FindFirstChild("HumanoidRootPart")
					local cam = workspace.CurrentCamera
					if human and root and root:IsA("BasePart") and cam and arrived then
						-- The server pose arrives with the reveal. Character replication and
						-- the default camera controller may settle a frame later than the event.
						local focus = arrived.Position + Vector3.yAxis * 1.3
						local distance =
							math.clamp((cam.Focus.Position - cam.CFrame.Position).Magnitude, 3.5, 8)
						local side = 0
						local eye = focus
							- arrived.LookVector * distance
							+ arrived.RightVector * side
							+ Vector3.yAxis * 1.1
						local aim = focus + arrived.LookVector * 3
						cam.CameraSubject = human
						cam.CameraType = Enum.CameraType.Custom
						cam.Focus = CFrame.new(focus)
						cam.CFrame = CFrame.lookAt(eye, aim)
					end
					fade(1)
				end
			end
		)
	end)
	player.CharacterRemoving:Connect(function()
		fade(1)
	end)
end
return Transition
