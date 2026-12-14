--!strict
-- Keep Roblox's movement recordings and their driver, but let the game mixer mute them.
local Players = game:GetService("Players")

local builtIn = {
	Climbing = true,
	Died = true,
	FreeFalling = true,
	GettingUp = true,
	Jumping = true,
	Landing = true,
	Running = true,
	Splash = true,
	Swimming = true,
}

local function start(group: SoundGroup): () -> ()
	local players: { [Player]: () -> () } = {}
	local function watch(player: Player)
		local descendants: RBXScriptConnection? = nil
		local function detach()
			if descendants then
				descendants:Disconnect()
				descendants = nil
			end
		end
		local function attach(character: Model)
			detach()
			local function route(item: Instance)
				if
					item:IsA("Sound")
					and builtIn[item.Name]
					and item.Parent
					and item.Parent.Name == "HumanoidRootPart"
					and item.SoundGroup == nil
				then
					item.SoundGroup = group
				end
			end
			descendants = character.DescendantAdded:Connect(route)
			for _, item in character:GetDescendants() do
				route(item)
			end
		end
		local added = player.CharacterAdded:Connect(attach)
		local removed = player.CharacterRemoving:Connect(detach)
		if player.Character then
			attach(player.Character)
		end
		players[player] = function()
			detach()
			added:Disconnect()
			removed:Disconnect()
		end
	end
	local function forget(player: Player)
		if players[player] then
			players[player]()
			players[player] = nil
		end
	end
	local joined = Players.PlayerAdded:Connect(watch)
	local left = Players.PlayerRemoving:Connect(forget)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	return function()
		joined:Disconnect()
		left:Disconnect()
		for player in players do
			forget(player)
		end
	end
end

return { start = start }
