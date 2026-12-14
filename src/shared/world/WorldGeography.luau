--!strict
local registry = require(script.Parent.CityRegistry).active()
if registry and registry.Manual then
	return registry.World
end
return require(script.Parent.DistrictMap)
