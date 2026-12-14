--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Endpoint = {}
function Endpoint.start(view: (Player, string, string) -> any)
	local budgets: { [Player]: { time: number, tokens: number, running: number } } = {}
	local remote = Instance.new("RemoteFunction")
	remote.Name = "ReadWeeklyRanks"
	remote.OnServerInvoke = function(player: Player, scope: any, category: any): any
		if scope ~= "Server" and scope ~= "Global" then
			return nil
		end
		if category ~= "Drivers" and category ~= "Couriers" and category ~= "Taxi" then
			return nil
		end
		local now = os.clock()
		local b = budgets[player] or { time = now, tokens = 9, running = 0 }
		budgets[player] = b
		b.tokens = math.min(9, b.tokens + (now - b.time) * 0.8)
		b.time = now
		if b.tokens < 1 or b.running >= 4 then
			return nil
		end
		b.tokens -= 1
		b.running += 1
		local ok, result = pcall(view, player, scope, category)
		b.running -= 1
		if ok then
			return result
		end
		warn("[WeeklyRanks] " .. tostring(result))
		return nil
	end
	remote.Parent = Replicated
	Players.PlayerRemoving:Connect(function(player)
		budgets[player] = nil
	end)
end
return table.freeze(Endpoint)
