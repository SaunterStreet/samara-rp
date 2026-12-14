--!strict
-- No message body crosses this remote. TextChatService owns delivery and filtering.
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Chat = game:GetService("TextChatService")
local Direct = {}
function Direct.start()
	local request = Instance.new("RemoteFunction")
	request.Name = "RequestDirectChannel"
	local last: { [Player]: number } = {}
	local pending: { [string]: boolean } = {}
	local function key(a: number, b: number): string
		return "SamaraDM_" .. math.min(a, b) .. "_" .. math.max(a, b)
	end
	request.OnServerInvoke = function(player: Player, id: any): string?
		if typeof(id) ~= "number" or id ~= id or id % 1 ~= 0 or id == player.UserId then
			return nil
		end
		if os.clock() - (last[player] or -10) < 1 then
			return nil
		end
		last[player] = os.clock()
		local peer = Players:GetPlayerByUserId(id)
		if not peer then
			return nil
		end
		local name = key(player.UserId, id)
		if pending[name] then
			return nil
		end
		pending[name] = true
		local created: TextChannel? = nil
		local ok, result = pcall(function()
			if not table.find(Chat:CanUsersDirectChatAsync(player.UserId, { id }), id) then
				return nil
			end
			if not player.Parent or not peer.Parent then
				return nil
			end
			local channels = Chat:FindFirstChild("TextChannels")
			if not channels then
				return nil
			end
			if channels:FindFirstChild(name) then
				return name
			end
			local channel = Instance.new("TextChannel")
			created = channel
			channel.Name, channel.Parent = name, channels
			channel:SetDirectChatRequester(player)
			local source = channel:AddUserAsync(id)
			if not source or not peer.Parent or not player.Parent then
				return nil
			end
			return name
		end)
		pending[name] = nil
		if (not ok or not result) and created then
			created:Destroy()
		end
		return if ok then result else nil
	end
	request.Parent = Replicated
	Players.PlayerRemoving:Connect(function(leaving)
		last[leaving] = nil
		local channels = Chat:FindFirstChild("TextChannels")
		if not channels then
			return
		end
		for _, peer in Players:GetPlayers() do
			local channel = channels:FindFirstChild(key(peer.UserId, leaving.UserId))
			if channel then
				channel:Destroy()
			end
		end
	end)
end
return Direct
