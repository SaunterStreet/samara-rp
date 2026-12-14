--!strict
-- Isolated StudioMemory adapter; never opens a real player or DataStore.
return function()
	local server = game:GetService("ServerScriptService").Server
	local mix = require(game:GetService("ReplicatedStorage").Shared.audio.MixSettings)
	local schema = require(server.data.ProfileSchema)
	local stores = require(server.data.ProfileStore)
	local adapter = require(server.data.MemoryAdapter).new()
	local id, key = 916012, "Player_916012"
	local legacy = schema.new()
	legacy.AudioMix, legacy.Balance = nil, 4321
	adapter.records[key] = legacy
	local store = stores.new(adapter)
	assert(store:open(id), "Legacy profile failed to open")
	local v = store:get(id).AudioMix
	assert(
		mix.equal(v, mix.new()) and store:get(id).Balance == 4321,
		"Legacy settings migration changed the wallet"
	)
	v.UI, v.Master, v.Muted = 17, 73, true
	assert(store:setAudioMix(id, v), "Cannot change mix")
	v.UI = 99
	assert(
		store:get(id).AudioMix.UI == 17 and adapter.records[key].AudioMix.UI == 100,
		"Input was retained by reference or allocated a write per gesture"
	)
	assert(not store:setAudioMix(id, { Master = 12 }), "Incomplete mix accepted")
	assert(store:apply(id, nil, nil), "Lease checkpoint failed")
	assert(adapter.records[key].AudioMix.UI == 17, "Lease checkpoint omitted the mix")
	v.Muted = false
	assert(store:setAudioMix(id, v) and store:close(id), "Close failed to flush settings")
	local again = stores.new(adapter)
	assert(again:open(id), "Profile failed to reopen")
	local restored = again:get(id)
	assert(
		mix.equal(restored.AudioMix, v) and restored.Balance == 4321,
		"Reconnect lost volume or changed balance"
	)
	assert(again:close(id), "Test profile failed to close")
	return true
end
