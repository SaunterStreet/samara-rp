--!strict
-- Isolated service contract: fake fleet/seats/profile, no live player or fare.
return function(): any
	local Service = require(game.ServerScriptService.Server.game.TransitPassengerService)
	local fixture = Instance.new("Folder")
	fixture.Name, fixture.Parent = "TransitSelectionTest", game.ServerStorage
	local passed = 0
	local function check(ok: boolean, why: string)
		assert(ok, why)
		passed += 1
	end
	local ok, problem = pcall(function()
		local passenger, car = Instance.new("Model"), Instance.new("Model")
		passenger.Parent, car.Parent = fixture, fixture
		local npc = Instance.new("Model")
		local body = Instance.new("Part")
		body.Size, body.Position = Vector3.new(2, 5, 2), Vector3.zero
		body.CanCollide, body.CanQuery, body.Parent = false, false, npc
		local humanoid = Instance.new("Humanoid")
		humanoid.Parent = npc
		npc.Parent = fixture
		local clear, disconnect = Service.trackPeople(fixture)
		check(
			not clear(Vector3.zero, passenger, car),
			"Existing non-query rig occupies the landing"
		)
		check(
			clear(Vector3.new(10, 0, 0), passenger, car),
			"Nearby free landing remains accessible"
		)
		check(
			clear(Vector3.zero, npc, car),
			"The alighting passenger does not block their own landing"
		)
		npc.Parent = nil
		check(clear(Vector3.zero, passenger, car), "A removed rig immediately frees its landing")
		task.wait()
		npc.Parent = fixture
		task.wait()
		check(not clear(Vector3.zero, passenger, car), "The registry tracks a newly added NPC")
		npc:Destroy()
		task.wait()
		check(clear(Vector3.zero, passenger, car), "A destroyed rig leaves the registry")
		disconnect()
		local Factory = require(game.ServerScriptService.Server.vehicle.ServiceVehicleFactory)
		local stop = { RoutePosition = { 0, 0, 0 }, Direction = Vector3.xAxis, PlatformLength = 80 }
		check(
			Factory.withinPlatformStop(Vector3.new(18, 2.65, 9), stop, true, 37),
			"A real driver may stop along the authored platform without a pinpoint target"
		)
		check(
			not Factory.withinPlatformStop(Vector3.new(18, 2.65, 9), stop, false, 37),
			"NPC stop tolerance is unchanged"
		)
		check(
			Factory.withinPlatformStop(Vector3.new(8, 2.65, 0), stop, false, 37),
			"NPC radial boundary remains usable"
		)
		check(
			not Factory.withinPlatformStop(Vector3.new(0, 2.65, 10.001), stop, true, 37),
			"A real bus in the neighboring lane cannot grant platform access"
		)
		check(
			not Factory.withinPlatformStop(Vector3.new(21.501, 2.65, 0), stop, true, 37),
			"The complete service envelope must fit along the platform"
		)
		check(
			not Factory.withinPlatformStop(Vector3.new(0, 8.001, 0), stop, true, 37),
			"A vehicle above the platform cannot board"
		)
		check(
			not Factory.withinPlatformStop(Vector3.new(0 / 0, 2.65, 0), stop, true, 37),
			"Invalid position cannot authorize boarding"
		)
		check(
			not Factory.withinPlatformStop(Vector3.zero, stop, true, 0),
			"Missing vehicle length fails closed"
		)
		local line = {
			Lines = { Tram1 = true },
			RoutePosition = { 2015, 1.2, -691 },
			Direction = -Vector3.xAxis,
			PlatformLength = 54,
			BoardingLength = 54,
		}
		check(
			Factory.withinPlatformStop(Vector3.new(2029.55, 3, -691), line, true, 35),
			"Working tram doors and rider boarding must agree at an offset stop"
		)
		check(
			not Factory.withinPlatformStop(Vector3.new(2029.55, 3, -679), line, true, 35),
			"The other track cannot collect passengers from this edge"
		)
		check(
			not Factory.withinPlatformStop(Vector3.new(2043, 3, -691), line, true, 35),
			"A tram beyond the end of the marked platform cannot board"
		)
		for _, wanted in
			{ "Bus", "Bus:2", "Bus:3", "Trolley", "Trolley:2", "Tram", "Tram:2", "Tram:3" }
		do
			local character = Instance.new("Model")
			character.Parent = fixture
			local root, human = Instance.new("Part"), Instance.new("Humanoid")
			root.Name, root.Anchored, root.Parent = "HumanoidRootPart", true, character
			human.Parent = character
			local player: any = { UserId = -90001, Character = character }
			local session, records, fleetList = {}, {}, {}
			for _, key in
				{ "Bus", "Bus:2", "Bus:3", "Trolley", "Trolley:2", "Tram", "Tram:2", "Tram:3" }
			do
				local kind = key:match("^(%a+)")
				local chassis = Instance.new("Part")
				chassis.Anchored, chassis.Parent = true, fixture
				local record: any = {
					Id = "NPC" .. key,
					kind = kind,
					NPC = true,
					-- The original one-vehicle fleet had no FleetKey.
					FleetKey = if key == kind then nil else key,
					status = "Dwell",
					currentStop = "Origin",
					stopSequence = 1,
					car = { model = fixture, chassis = chassis },
					passengerSeats = { { Position = root.Position } },
				}
				records[key] = record
				table.insert(fleetList, record)
			end
			local selected, calls = nil, 0
			local fleet = {
				get = function(key: string): any
					return records[key]
				end,
				vehicles = function(): any
					return fleetList
				end,
				canBoardPassenger = function(record: any): boolean
					return record == records[wanted]
				end,
				boardPassenger = function(key: string, occupant: Humanoid, index: number): boolean
					selected, calls = key, calls + 1
					records[key].passengerSeats[index].Occupant = occupant
					return true
				end,
			}
			local profile: any = { Balance = 1000 }
			local profiles = {
				get = function(): any
					return profile
				end,
				apply = function(_self: any, _user: number, _id: string, mutate: any): any
					return mutate(profile)
				end,
			}
			local api = Service.new({
				fleet = fleet,
				profiles = profiles,
				sessionFor = function(): any
					return session
				end,
				near = function(): boolean
					return true
				end,
			})
			local result = api.handle(player, session, "TransitBoard", "NPC" .. wanted)
			check(result == "PassengerBoarded", "Selected fleet vehicle boards: " .. wanted)
			check(selected == wanted and calls == 1, "No substitution with first vehicle of kind")
			check(profile.Balance == 960, "Exactly one fare held")
			local receipts = 0
			for _, receipt in profile.TransitReceipts do
				check(receipt.State == "Boarded", "Fare attached to confirmed seat")
				receipts += 1
			end
			check(receipts == 1, "Exactly one confirmed receipt")
			for key, record in records do
				check(
					(record.passengerSeats[1].Occupant == human) == (key == wanted),
					"Only selected seat occupied"
				)
			end
			character:Destroy()
		end
	end)
	fixture:Destroy()
	assert(ok, problem)
	return { passed = passed, failed = 0 }
end
