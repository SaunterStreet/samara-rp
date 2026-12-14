--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Audio = require(script.Parent.AudioController)
local Cues = require(script.Parent.WorkCues)

local WorkAudio = {}
function WorkAudio.start(): () -> ()
	local previous: any = nil
	local refuel = {}
	local remote = Replicated:WaitForChild("GameState") :: RemoteEvent
	local function receive(state: any)
		if type(state) ~= "table" then
			return
		end
		local character = Players.LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		Cues.compare(previous, state, function(key, at)
			if key == "Wage" or key == "TaxiAccept" then
				Audio.play(key)
			elseif typeof(at) == "Vector3" or root then
				Audio.play(key, if typeof(at) == "Vector3" then at else root)
			end
		end)
		if state.Ready and state.Refuel and not state.Refuel.Pending and root then
			Audio.loop(refuel, "Refuel", state.Refuel.Target or root, 0.85)
		else
			Audio.stop(refuel)
		end
		previous = state
	end
	local connection = remote.OnClientEvent:Connect(receive)
	return function()
		connection:Disconnect()
		Audio.stop(refuel)
	end
end
return WorkAudio
