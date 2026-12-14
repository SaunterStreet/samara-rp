--!strict
-- Studio server Play only. Recreate the order in which an independent server script
-- required TransitRoutes before the game bootstrap announced the authored city.
return function(sources: Instance?)
	local rs = game:GetService("ReplicatedStorage")
	local world = sources or rs.Shared.world
	assert(
		game:GetService("RunService"):IsServer() and workspace:FindFirstChild("City"),
		"Use authored server Play"
	)
	local fixture = Instance.new("Folder")
	fixture.Name, fixture.Parent = "ColdCityRegistryTest", game:GetService("ServerStorage")
	local shared = Instance.new("Folder")
	shared.Name, shared.Parent = "Shared", fixture
	local modules = Instance.new("Folder")
	modules.Name, modules.Parent = "world", shared
	local function test()
		for _, name in
			{
				"CityRegistry",
				"PublishedHandBuiltRegistry",
				"HandBuiltRegistry",
				"TransitLineRegistry",
				"TransitRoutes",
				"WorldGeography",
				"ProductionLayout",
				"PersonalParking",
			}
		do
			local m = (world:FindFirstChild(name) :: ModuleScript):Clone()
			-- Isolate only the publication directory; the actual loader, graph and VMs are native.
			if name == "CityRegistry" then
				m.Source = m.Source:gsub(
					'local rs = game:GetService%("ReplicatedStorage"%)',
					"local rs = script.Parent.Parent.Parent"
				)
			elseif name == "PublishedHandBuiltRegistry" then
				m.Source = m.Source:gsub(
					'game:GetService%("ReplicatedStorage"%)',
					"script.Parent.Parent.Parent"
				)
			end
			m.Parent = modules
		end
		local dealer = game.ServerScriptService.Server.game.DealerConfig:Clone()
		dealer.Source = dealer.Source:gsub(
			'game:GetService%("ReplicatedStorage"%)[.]Shared[.]world[.]CityRegistry',
			"script.Parent.CityRegistry"
		)
		dealer.Parent = modules
		local decoy = Instance.new("Folder")
		decoy.Name, decoy.Parent = "CityV2Gameplay", fixture
		local results, failures, started = {}, {}, 0
		for i, name in
			{
				"TransitRoutes",
				"CityRegistry",
				"PersonalParking",
				"CityRegistry",
				"WorldGeography",
				"ProductionLayout",
				"DealerConfig",
			}
		do
			task.spawn(function()
				started += 1
				local ok, result = pcall(function()
					local dependency = require(modules[name])
					return if name == "CityRegistry" then dependency.active() else dependency
				end)
				if ok then
					results[i] = result
				else
					table.insert(failures, tostring(result))
				end
			end)
		end
		task.wait(0.1)
		assert(
			started == 7 and not next(results) and not next(failures),
			"A cold consumer selected legacy data before publication"
		)
		fixture:SetAttribute("HandBuiltMode", true)
		local source =
			assert(rs:FindFirstChild("HandBuiltSnapshot"), "Live authored snapshot is required")
		source:Clone().Parent = fixture
		local deadline = os.clock() + 8
		repeat
			task.wait()
		until #results == 7 or next(failures) or os.clock() >= deadline
		assert(
			#results == 7 and not next(failures),
			"Cold consumers did not finish: " .. table.concat(failures, "; ")
		)
		local r = results[2]
		assert(
			r == results[4] and r.Manual and r.BoardingSupports,
			"Registry identity or authored supports lost"
		)
		assert(
			results[3] == r.PersonalParking
				and results[5] == r.World
				and results[6] == r.ProductionLayout,
			"A module local captured legacy geography"
		)
		assert(
			results[7].TestSpawn == r.Dealer.TestSpawn and results[7].Return == r.Dealer.Return,
			"DealerConfig captured stale parking coordinates"
		)
		local bay = r.PersonalParking.Bays[1]
		local graph = results[1].roadGraph()
		assert(
			#graph.Nodes == #r.RoadGraph.nodes and #graph.Edges == #r.RoadGraph.edges,
			"TransitRoutes captured a different road graph"
		)
		assert(
			#r.Transit.Stops > 0 and #graph.Nodes > 0,
			"The fixture needs actual transit and roads"
		)
		return {
			readers = started,
			firstPersonalBay = if bay then { bay.X, bay.Z } else nil,
			stops = #r.Transit.Stops,
			nodes = #graph.Nodes,
			edges = #graph.Edges,
			manual = r.Manual,
		}
	end
	local ok, result = pcall(test)
	fixture:Destroy()
	assert(ok, tostring(result))
	return result
end
