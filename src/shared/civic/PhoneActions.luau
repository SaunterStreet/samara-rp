--!strict
-- Client-only navigation. The bus carries page names, never authoritative game actions.
local Pages = {}
-- Roblox clears loose objects under PlayerGui when the character respawns.
-- ModuleScripts are cached per client, so the same event outlives both avatars.
local signal = Instance.new("BindableEvent")
function Pages.open(_gui: PlayerGui, name: string)
	signal:Fire(name)
end
function Pages.connect(_gui: PlayerGui, callback: (string) -> ()): RBXScriptConnection
	return signal.Event:Connect(callback)
end
return table.freeze(Pages)
