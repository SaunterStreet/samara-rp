--!strict

-- Execute separately in Server and Client after Play. Bounded, read-only recorder.
-- The Edit-only decorator supplies exact action/send/receive/controller samples.
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local car = workspace:WaitForChild("PrototypeCar") :: Model
local root = car:WaitForChild("Chassis") :: BasePart
local name = if RunService:IsClient() then "SteeringTraceClient" else "SteeringTraceServer"
assert(not workspace:FindFirstChild(name), "Recorder already exists in this context")
local event = Instance.new("BindableEvent")
event.Name = name
-- Client-created and server-created events are local signals, never an RPC.
event.Parent = workspace
local result = Instance.new("StringValue")
result.Name = "SteeringTraceResult"
result.Parent = event
local events = {}
local frames = {}
local requested = car:GetAttribute("TraceDuration")
local duration = if typeof(requested) == "number" then math.clamp(requested, 3, 40) else 12
local start = os.clock()
local connection = event.Event:Connect(function(kind, time, data)
	table.insert(events, { kind, time, data })
end)
local function recordFrame(dt: number)
	local joint = (car:FindFirstChild("FrontLeftWheel") :: BasePart):FindFirstChild(
			"WheelVisual"
		) :: Motor6D
	local axis = joint.C0.RightVector
	local v = root.AssemblyLinearVelocity
	table.insert(frames, {
		workspace:GetServerTimeNow(),
		dt,
		root.Position.X,
		root.Position.Y,
		root.Position.Z,
		v.X,
		v.Y,
		v.Z,
		root.AssemblyAngularVelocity.Y,
		root.CFrame.UpVector.Y,
		math.deg(math.atan2(axis.Z, axis.X)),
		root.CFrame.LookVector.X,
		root.CFrame.LookVector.Z,
		math.deg(
			math.atan2(
				root.CFrame:VectorToObjectSpace((car.FrontLeftWheel :: BasePart).CFrame.RightVector).Z,
				root.CFrame:VectorToObjectSpace((car.FrontLeftWheel :: BasePart).CFrame.RightVector).X
			)
		),
		math.deg(
			math.atan2(
				root.CFrame:VectorToObjectSpace(
					(car.FrontRightWheel :: BasePart).CFrame.RightVector
				).Z,
				root.CFrame:VectorToObjectSpace(
					(car.FrontRightWheel :: BasePart).CFrame.RightVector
				).X
			)
		),
	})
end
local frameConnection: RBXScriptConnection? = nil
if RunService:IsClient() then
	RunService:BindToRenderStep(
		"SteeringTraceRecorder",
		Enum.RenderPriority.Last.Value,
		recordFrame
	)
else
	frameConnection = RunService.PostSimulation:Connect(recordFrame)
end
task.delay(duration, function()
	connection:Disconnect()
	if frameConnection then
		frameConnection:Disconnect()
	else
		RunService:UnbindFromRenderStep("SteeringTraceRecorder")
	end
	local encoded =
		HttpService:JSONEncode({ events = events, frames = frames, seconds = os.clock() - start })
	for offset = 1, #encoded, 60000 do
		local chunk = Instance.new("StringValue")
		chunk.Name = tostring(math.floor((offset - 1) / 60000) + 1)
		chunk.Value = string.sub(encoded, offset, offset + 59999)
		chunk.Parent = result
	end
	result:SetAttribute("Bytes", #encoded)
	event:SetAttribute("Complete", true)
end)
return "Recording local trace for " .. duration .. " seconds"
