--!strict

local DataStoreService = game:GetService("DataStoreService")
local Config = require(script.Parent.Parent.game.GameConfig)
local Adapter = {}

function Adapter.new(): any
	local store = DataStoreService:GetDataStore(Config.StoreName)
	return {
		mode = "DataStore",
		get = function(_self: any, key: string): any
			return store:GetAsync(key)
		end,
		update = function(_self: any, key: string, transform: (any) -> any): any
			return store:UpdateAsync(key, transform)
		end,
	}
end

return Adapter
