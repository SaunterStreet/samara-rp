--!strict
-- Run on the unpublished local Play server. The fixture uses detached models and no player data.
return function(): any
	assert(
		game:GetService("RunService"):IsStudio() and game.GameId == 0,
		"Local unpublished Studio Play only"
	)
	local modules = game:GetService("ServerScriptService").Server.game
	local plots = workspace.City.Markers.HomePlots
	local rules = require(modules.HousePlotRegistry)
	local sites = {}
	for _, marker in plots:GetChildren() do
		if marker:IsA("BasePart") and rules.availableAddress(marker.Name) then
			table.insert(sites, marker.Name)
		end
	end
	table.sort(sites)
	assert(#sites > 0, "No surveyed homes installed")
	local registry = rules.assignments(sites)
	local addresses, seen = {}, {}
	for uid = 1, #sites + 2 do
		local id = registry.claim(uid, sites[1])
		assert(id and not seen[id], "Two households received the same address")
		addresses[uid], seen[id] = id, true
	end
	local first, second = #sites + 1, #sites + 2
	assert(
		addresses[first] == "Rural001" and addresses[second] == "Rural002",
		"Overflow households must get consecutive rural addresses"
	)
	assert(
		registry.claim(first, sites[1]) == addresses[first],
		"A repeated claim must keep its address"
	)
	local root = Instance.new("Folder")
	local district = Instance.new("Folder")
	district.Name, district.Parent = "Private", root
	local buildings = Instance.new("Folder")
	buildings.Name, buildings.Parent = "CityV3", district
	local donor = workspace.City.Private.CityV3.Night_house_wood_porch_001:Clone()
	donor.Parent = buildings
	local streets = require(modules.RuralHouseStreet).new(root, plots)
	local a, one = streets.create(addresses[first])
	local b, two = streets.create(addresses[second])
	assert(a and b and one and two, "Both overflow addresses must have physical houses")
	local terrain = RaycastParams.new()
	terrain.FilterType = Enum.RaycastFilterType.Include
	terrain.FilterDescendantsInstances = { workspace.Terrain }
	local ground = workspace:Raycast(a.Position + Vector3.yAxis * 12, -Vector3.yAxis * 50, terrain)
	local outward = (a.VehicleBay.WorldPosition - a.Garage.WorldPosition).Unit
	local report = {
		surveyed = #sites,
		allocated = #addresses,
		houses = { addresses[first], addresses[second] },
		houseSource = one.House:GetAttribute("PaletteSource"),
		doorDistance = (a.Position - b.Position).Magnitude,
		garageFacing = a.VehicleBay.WorldCFrame.LookVector:Dot(outward),
		streetSegments = #root.VillageHomeStreet:GetChildren(),
		ground = ground and ground.Material.Name or nil,
	}
	assert(
		report.doorDistance > 40 and report.garageFacing > 0.95 and ground,
		"Rural entrances, garage exits, or terrain failed the survey"
	)
	one:Destroy()
	streets.release(addresses[first])
	registry.release(first)
	assert(
		two.Parent and registry.claim(#sites + 3, sites[1]) == "Rural001",
		"Releasing an empty plot must keep the adjacent occupied plot"
	)
	two:Destroy()
	streets.release(addresses[second])
	assert(
		not root:FindFirstChild("VillageHomeStreet"),
		"The last departure must unload the rural street"
	)
	root:Destroy()
	return report
end
