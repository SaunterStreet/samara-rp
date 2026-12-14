--!strict
local Run = game:GetService("RunService")
local Audio = require(script.Parent.Parent.audio.AudioController)
local UI = script.Parent.Parent.ui
local Theme = require(UI.Theme)
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local View = {}

function View.start(event: RemoteEvent, gui: ScreenGui, player: Player)
	local display = Instance.new("TextLabel")
	display.Name = "StopAnnouncement"
	display.AnchorPoint, display.Position = Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -14)
	display.Size, display.TextWrapped = UDim2.new(0.66, 0, 0, 48), true
	display.BackgroundColor3, display.BackgroundTransparency = Theme.Colors.HUD, 0.08
	display.TextColor3, display.TextSize, display.FontFace =
		Color3.new(1, 1, 1), 17, Theme.Fonts.Strong
	display.Visible, display.Parent = false, gui
	require(UI.Elements).corner(display, 12)
	local bound = Instance.new("UISizeConstraint")
	bound.MaxSize, bound.Parent = Vector2.new(430, 48), display
	local journey: any
	local oldFov: number?
	local wasJumping: boolean?
	local audioOwner = {}
	local lastCue = 0
	local hidden: { [BasePart]: number } = {}
	local function release()
		Run:UnbindFromRenderStep("SamaraWelcomeLanding")
		Run:UnbindFromRenderStep("SamaraWelcomeWindow")
		Audio.stop(audioOwner)
		for part, prior in hidden do
			if part.Parent then
				part.LocalTransparencyModifier = prior
			end
		end
		table.clear(hidden)
		display.Visible = false
		local camera = workspace.CurrentCamera
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if camera and journey then
			if oldFov then
				camera.FieldOfView = oldFov
			end
			camera.CameraType = Enum.CameraType.Custom
			if human then
				camera.CameraSubject = human
			end
		end
		if human and wasJumping ~= nil then
			human:SetStateEnabled(Enum.HumanoidStateType.Jumping, wasJumping)
		end
		journey, oldFov, wasJumping = nil, nil, nil
		gui.Parent:SetAttribute("WelcomeTourActive", false)
	end
	local conn = event.OnClientEvent:Connect(function(stage, data)
		if stage == "Tour" then
			release()
			journey = data
			lastCue = 0
			if player.Character then
				for _, part in player.Character:GetDescendants() do
					if
						part:IsA("BasePart")
						and (part.Name == "Head" or part:FindFirstAncestorWhichIsA("Accessory"))
					then
						hidden[part] = part.LocalTransparencyModifier
						part.LocalTransparencyModifier = 1
					end
				end
			end
			gui.Parent:SetAttribute("WelcomeTourActive", true)
			Audio.play("AirDoorClose")
			local previous: CFrame?
			local nextAudio = 0
			Run:BindToRenderStep(
				"SamaraWelcomeWindow",
				Enum.RenderPriority.Camera.Value + 1,
				function(dt)
					local human = player.Character
						and player.Character:FindFirstChildOfClass("Humanoid")
					local camera = workspace.CurrentCamera
					if journey ~= data or not human or human.Health <= 0 or not camera then
						return
					end
					local t = workspace:GetServerTimeNow() - data.Start
					if t > data.Seconds + 7 then
						release()
						return
					end
					local seat = human.SeatPart
					if not seat or seat.Name ~= "TourPassenger" then
						return
					end
					if not oldFov then
						oldFov, wasJumping =
							camera.FieldOfView,
							human:GetStateEnabled(Enum.HumanoidStateType.Jumping)
						human:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
						camera.FieldOfView = 73
					end
					local cf = seat.CFrame
					local eye = cf:PointToWorldSpace(Vector3.new(1.35, 2.75, -0.95))
					local dir = cf.RightVector * 0.83 + cf.LookVector * 0.66
					local target = CFrame.lookAt(eye, eye + dir)
					previous = if previous
						then previous:Lerp(target, 1 - math.exp(-24 * dt))
						else target
					camera.CameraType, camera.CFrame = Enum.CameraType.Scriptable, previous
					camera.Focus = CFrame.new(eye + dir * 32)
					if t >= nextAudio then
						nextAudio = t + 1
						Audio.loop(
							audioOwner,
							"EngineBus",
							seat,
							0.72,
							if t < 2 or t > data.Seconds - 2 then 0.88 else 0.97
						)
					end
					local phase = if t >= data.Seconds - 5 then 2 else 1
					if phase ~= lastCue then
						lastCue = phase
						Audio.play("StopChime", seat)
						local place =
							Text.text(if data.Leg == 1 then "PX.Waterfront" else "PX.StationSquare")
						display.Text = if phase == 2
							then Text.text("Text.1d0c5beaccd9") .. place
							else Text.format("Text.b9205bac5e6d", { stop = place })
					end
					display.Visible = t < 6 or phase == 2
				end
			)
		elseif stage == "TourArrived" then
			if journey and data.Leg ~= journey.Leg then
				return
			end
			release()
			Audio.play("AirDoorOpen")
			local char = player.Character
			local at = data.Position + Vector3.yAxis * 3.1
			local eye = at - data.Direction * 8 + Vector3.yAxis * 3
			local facing = CFrame.lookAt(eye, at + data.Direction * 43)
			local deadline = os.clock() + 0.8
			-- Seat removal, streaming and the camera module finish on separate frames.
			-- Keep the arriving view for one handoff only; ordinary orbit is free on every frame.
			local function handBack(first: boolean)
				local camera = workspace.CurrentCamera
				local human = char and char:FindFirstChildOfClass("Humanoid")
				if
					os.clock() > deadline
					or journey
					or not gui.Parent
					or player.Character ~= char
					or not human
					or human.Health <= 0
					or player:GetAttribute("InteriorId")
					or player:GetAttribute("HomeOwnerId")
					or gui.Parent:GetAttribute("ArrivalActive")
					or (human.SeatPart and human.SeatPart.Name ~= "TourPassenger")
				then
					Run:UnbindFromRenderStep("SamaraWelcomeLanding")
					return
				end
				if not camera then
					return
				end
				if
					first
					or camera.CameraType ~= Enum.CameraType.Custom
					or camera.CameraSubject ~= human
				then
					camera.CameraSubject = human
					camera.CameraType = Enum.CameraType.Custom
					if first or (camera.CFrame.Position - at).Magnitude > 35 then
						camera.CFrame = facing
						camera.Focus = CFrame.new(at)
					end
				end
			end
			handBack(true)
			Run:BindToRenderStep(
				"SamaraWelcomeLanding",
				Enum.RenderPriority.Camera.Value + 2,
				function()
					handBack(false)
				end
			)
		elseif (stage == "Cancelled" or stage == "Unavailable") and journey then
			release()
		end
	end)
	local respawn = player.CharacterRemoving:Connect(release)
	gui.Destroying:Once(function()
		conn:Disconnect()
		respawn:Disconnect()
		release()
	end)
end
return View
