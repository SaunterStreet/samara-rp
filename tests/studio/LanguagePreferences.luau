--!strict
-- Isolated in-memory store, including a v3 record created before language settings.
return function()
	local server = game.ServerScriptService.Server
	local schema = require(server.data.ProfileSchema)
	local adapter = require(server.data.MemoryAdapter).new()
	local profiles = require(server.data.ProfileStore).new(adapter)
	local id = 9092281
	local key = "Player_" .. id
	local prior = schema.new()
	prior.Language = nil
	prior.Balance = 8877
	adapter.records[key] = prior
	assert(profiles:open(id), "Legacy profile failed to open")
	assert(profiles:get(id).Language == "auto", "Missing preference must follow the account")
	assert(
		not profiles:setLanguage(id, "ua") and not profiles:setLanguage(id, { Language = "en" }),
		"Unvalidated client value"
	)
	assert(
		profiles:setLanguage(id, "en") and profiles:get(id).Language == "en",
		"Session did not reflect the choice"
	)
	assert(
		profiles:apply(id, nil, nil) and adapter.records[key].Language == "en",
		"Preference omitted from checkpoint"
	)
	assert(profiles:setLanguage(id, "ru") and profiles:close(id), "Logout failed")
	assert(profiles:open(id), "Cannot rejoin")
	local restored = profiles:get(id)
	assert(
		restored.Language == "ru" and restored.Balance == 8877,
		"Restored preference or balance changed"
	)
	assert(profiles:close(id), "Close failed")
	return true
end
