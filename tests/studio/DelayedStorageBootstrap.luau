--!strict

-- Test-only real server bootstrap for disconnect DURING a storage write.
-- In Edit disable the normal Server Script, insert this as another server Script, then start multiplayer.
-- Restore the normal Script and remove this fixture in Edit after EndTest. Never include in Rojo.
assert(game:GetService("RunService"):IsStudio() and game.GameId == 0, "Unpublished Studio only")
local root = game.ServerScriptService.Server
local adapter = require(root.data.MemoryAdapter).new()
local delay = Instance.new("NumberValue")
delay.Name, delay.Value, delay.Parent = "Goal3WriteDelay", 0, game.ServerStorage
local pending = Instance.new("BoolValue")
pending.Name, pending.Parent = "Goal3WritePending", game.ServerStorage
local target = Instance.new("NumberValue")
target.Name, target.Value, target.Parent = "Goal3WriteTarget", -2, game.ServerStorage
local update = adapter.update
adapter.update = function(self: any, key: string, transform: (any) -> any): any
	if key == "Player_" .. tostring(target.Value) and delay.Value > 0 then
		pending.Value = true
		task.wait(delay.Value)
	end
	local result = update(self, key, transform)
	pending.Value = false
	return result
end
require(root.vehicle.VehicleService).start()
local city = require(root.world.CityFactory).create(workspace)
require(root.game.GameService).start(city, adapter)
local leaving: { [number]: Player } = {}
local function proof(userId: number, player: Player)
	local data = adapter.records["Player_" .. userId]
	local result = {
		userId = userId,
		balance = data and data.Balance,
		owned = data and data.Owned,
		playerRemoved = player.Parent == nil,
		memoryOnly = true,
	}
	local json = game:GetService("HttpService"):JSONEncode(result)
	game.ServerStorage:SetAttribute("Goal3DisconnectProof", json)
	print("[Goal3DisconnectProof] " .. json)
end
game.Players.PlayerRemoving:Connect(function(player)
	leaving[player.UserId] = player
	task.delay(6, function()
		proof(player.UserId, player)
	end)
end)
game:BindToClose(function()
	local deadline = os.clock() + 8
	while pending.Value and os.clock() < deadline do
		task.wait(0.05)
	end
	for id, player in leaving do
		proof(id, player)
	end
end)
print("[Goal3Fixture] delayed server-memory adapter ready; no real DataStore")
