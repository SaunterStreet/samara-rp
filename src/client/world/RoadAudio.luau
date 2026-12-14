--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Run = game:GetService("RunService")
local Audio = require(script.Parent.Parent.audio.AudioController)
local Library = require(Replicated.Shared.audio.SoundLibrary)
local RoadAudio = { play = Audio.play }

function RoadAudio.start()
	local connections = {}
	local transition = 0
	local function cellDoor(at: Vector3)
		transition += 1
		local token = transition
		task.spawn(function()
			-- A remote can reach this client before the teleported character and camera.
			local deadline = os.clock() + 4
			while token == transition and os.clock() < deadline do
				local camera = workspace.CurrentCamera
				if
					camera
					and (camera.CFrame.Position - at).Magnitude <= Library.CellDoor.Radius
				then
					Audio.play("CellDoor", at)
					return
				end
				Run.Heartbeat:Wait()
			end
		end)
	end
	local notice = Replicated:WaitForChild("RoadOrderNotice", 60)
	if notice and notice:IsA("RemoteEvent") then
		table.insert(
			connections,
			notice.OnClientEvent:Connect(function(kind, data)
				if kind == "WorldWhistle" and typeof(data) == "Vector3" then
					Audio.play("Whistle", data)
				elseif kind == "Fine" then
					Audio.play("Fine", nil)
				elseif kind == "CellDoor" and data and typeof(data.at) == "Vector3" then
					cellDoor(data.at)
				end
			end)
		)
	end
	local ride = Replicated:WaitForChild("TimedRide", 60)
	if ride and ride:IsA("RemoteEvent") then
		table.insert(
			connections,
			ride.OnClientEvent:Connect(function(stage)
				if stage == "Fade" or stage == "Arrived" then
					Audio.play("Transit", nil)
				end
			end)
		)
	end
	return function()
		transition += 1
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end
return RoadAudio
