--!strict
local keys = require("../../src/shared/localization/FactoryStationNames")
local russian = require("../../src/shared/localization/Sources")
local schema = require("../../src/shared/world/MarkerSchema")
local used: { [string]: boolean } = {}
for _, id in schema.RoomStations.Workshop.Ids do
	local name = russian[keys[id]]
	assert(name and name ~= id and not used[name], id)
	used[name] = true
end
assert(keys.SortA ~= keys.SortB and keys.Fold ~= keys.Seal)
print("PASS all six workshop stations have distinct player-facing names")
