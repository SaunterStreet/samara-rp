--!strict
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Actions = game:GetService("ContextActionService")
local Camera = {}
local keys = {
	[Enum.KeyCode.W] = Vector3.new(0, 0, -1),
	[Enum.KeyCode.S] = Vector3.zAxis,
	[Enum.KeyCode.A] = -Vector3.xAxis,
	[Enum.KeyCode.D] = Vector3.xAxis,
	[Enum.KeyCode.E] = Vector3.yAxis,
	[Enum.KeyCode.Q] = -Vector3.yAxis,
}
function Camera.open(canvas: Frame, exit: () -> ()): any?
	local player = Players.LocalPlayer
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local body = character and character:FindFirstChild("HumanoidRootPart")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if
		not cam
		or not body
		or not body:IsA("BasePart")
		or not head
		or not head:IsA("BasePart")
		or not human
		or human.Health <= 0
		or human.SeatPart
	then
		return nil
	end
	local old = { cam.CameraType, cam.CameraSubject, cam.FieldOfView, cam.CFrame, cam.Focus }
	local drag: InputObject? = nil
	local previous = Vector2.zero
	local offset = body.CFrame.LookVector * 9 + Vector3.yAxis * 0.55
	local desired = CFrame.lookAt(head.Position + offset, head.Position - Vector3.yAxis * 0.8)
	local pitch, yaw = desired:ToOrientation()
	local fov = 62
	local down: { [Enum.KeyCode]: boolean } = {}
	local contacts = {}
	local effect = Instance.new("ColorCorrectionEffect")
	effect.Name, effect.Parent = "LocalPhotoFilter", cam
	local ray = RaycastParams.new()
	ray.FilterDescendantsInstances = { character :: Model }
	ray.RespectCanCollide = true
	local function translate(direction: Vector3, amount: number)
		offset += CFrame.fromOrientation(0, yaw, 0):VectorToWorldSpace(direction) * amount
		if offset.Magnitude > 17.7 then
			offset = offset.Unit * 17.7
		end
	end
	local function update(dt)
		local velocity = Vector3.zero
		for key in down do
			velocity += keys[key]
		end
		if velocity.Magnitude > 0 then
			translate(velocity.Unit, math.min(0.1, dt) * 10)
		end
		local hit = if offset.Magnitude > 0.05
			then workspace:Raycast(head.Position, offset, ray)
			else nil
		if hit then
			offset = offset.Unit * math.max(0, hit.Distance - 0.38)
		end
		cam.CFrame = CFrame.new(head.Position + offset) * CFrame.fromOrientation(pitch, yaw, 0)
		cam.Focus = cam.CFrame * CFrame.new(0, 0, -11)
		cam.FieldOfView = fov
	end
	cam.CameraType = Enum.CameraType.Scriptable
	update(0)
	Run:BindToRenderStep("SamaraPhotoCamera", Enum.RenderPriority.Camera.Value + 2, update)
	Actions:BindActionAtPriority(
		"SamaraPhotoMove",
		function(_, s, input)
			if keys[input.KeyCode] then
				down[input.KeyCode] = if s == Enum.UserInputState.Begin then true else nil
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value + 1,
		Enum.KeyCode.W,
		Enum.KeyCode.S,
		Enum.KeyCode.A,
		Enum.KeyCode.D,
		Enum.KeyCode.E,
		Enum.KeyCode.Q,
		Enum.KeyCode.Space
	)
	table.insert(
		contacts,
		canvas.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				drag = input
				previous = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
	)
	table.insert(
		contacts,
		Input.InputChanged:Connect(function(input)
			if
				not drag
				or (
					input ~= drag
					and not (
						input.UserInputType == Enum.UserInputType.MouseMovement
						and drag.UserInputType == Enum.UserInputType.MouseButton1
					)
				)
			then
				return
			end
			local pos = Vector2.new(input.Position.X, input.Position.Y)
			local delta = pos - previous
			previous = pos
			yaw = (yaw - delta.X * 0.006 + math.pi) % (math.pi * 2) - math.pi
			pitch = math.clamp(pitch - delta.Y * 0.005, math.rad(-75), math.rad(75))
		end)
	)
	table.insert(
		contacts,
		Input.InputEnded:Connect(function(input)
			if input == drag then
				drag = nil
			end
		end)
	)
	table.insert(contacts, human.Died:Connect(exit))
	table.insert(
		contacts,
		human.Seated:Connect(function(active)
			if active then
				exit()
			end
		end)
	)
	table.insert(contacts, player.CharacterRemoving:Connect(exit))
	table.insert(contacts, player:GetAttributeChangedSignal("InteriorId"):Connect(exit))
	local closed = false
	return {
		move = function(v)
			translate(v, 2.1)
			update(0)
		end,
		zoom = function()
			fov = if fov <= 42 then 78 else math.max(42, fov - 10)
			update(0)
			return fov
		end,
		filter = function(index)
			effect.Saturation = if index == 3 then -1 elseif index == 4 then -0.16 else 0
			effect.TintColor = if index == 2
				then Color3.fromRGB(255, 239, 212)
				elseif index == 4 then Color3.fromRGB(214, 215, 255)
				else Color3.new(1, 1, 1)
		end,
		frame = function()
			return {
				math.round(offset.X * 10),
				math.round(offset.Y * 10),
				math.round(offset.Z * 10),
				math.round(math.deg(yaw)),
				math.round(math.deg(pitch)),
				fov,
			}
		end,
		close = function()
			if closed then
				return
			end
			closed = true
			Run:UnbindFromRenderStep("SamaraPhotoCamera")
			Actions:UnbindAction("SamaraPhotoMove")
			for _, c in contacts do
				c:Disconnect()
			end
			effect:Destroy()
			if cam.Parent and cam.CameraType == Enum.CameraType.Scriptable then
				cam.CameraType, cam.FieldOfView, cam.CFrame, cam.Focus =
					old[1], old[3], old[4], old[5]
				if old[2] and old[2].Parent then
					cam.CameraSubject = old[2]
				end
			end
		end,
	}
end
return Camera
