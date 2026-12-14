--!strict
-- Server Play: follow the published vehicle graph from the authored courier bay.
local shared = game.ReplicatedStorage.Shared.world
local r = require(shared.CityRegistry).active()
assert(r and r.Manual and #r.SpawnFrames.Work > 0, "No courier bay in a hand-built city")
local search = require(shared.CityRoadPath)
local bay = r.SpawnFrames.Work[1].Position
local rows = {}
local function check(address: any, target: Vector3, introductory: boolean)
	local path, why = search.find(r.RoadGraph, bay, target)
	assert(path and #path >= 2, address.Id .. " " .. why)
	local length = 0
	for i = 2, #path do
		length += (path[i] - path[i - 1]).Magnitude
	end
	local arrival = path[#path]
	table.insert(rows, {
		address = address.Id,
		introductory = introductory,
		nodes = #path,
		roadLength = math.round(length),
		walkToDoor = math.round((address.Position - arrival).Magnitude),
	})
	task.wait()
end
for _, address in r.Addresses do
	check(address, address.Position, false)
end
for _, address in r.ServiceAddresses.DepotIntro or {} do
	check(address, address.Parking, true)
end
return game.HttpService:JSONEncode({
	routes = rows,
	graphNodes = #r.RoadGraph.nodes,
	graphEdges = #r.RoadGraph.edges,
	districts = #r.Map.Districts,
})
