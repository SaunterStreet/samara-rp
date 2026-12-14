--!strict
-- Contract tests run on isolated modules/MemoryAdapter in Studio Play.
return function(): any
	local RS = game:GetService("ReplicatedStorage")
	local R = require(RS.Shared.world.CityRegistry)
	local r =
		R.fromCity(require(RS.CityV2Config), require(RS.CityV2Network), require(RS.CityV2Gameplay))
	local count = 0
	local function check(ok: boolean, why: string)
		assert(ok, why)
		count += 1
	end
	local dealer = r.Dealer
	local center = (dealer.Circuit[1] + dealer.Circuit[3]) / 2
	local radius = (dealer.Circuit[1] - center).Magnitude
	check(
		#dealer.Circuit == 4 and radius >= 20,
		"A complete beginner test circle fits the dealer parcel"
	)
	check(
		(dealer.TestSpawn.Position - dealer.Circuit[4]).Magnitude < 0.01
			and dealer.TestSpawn.LookVector:Dot(-Vector3.zAxis) > 0.999,
		"The test starts in the aisle, tangent to the circle, without reversing out of a bay"
	)
	local clear = true
	for degrees = 0, 355, 5 do
		local angle = math.rad(degrees)
		local radial = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		local frame = CFrame.lookAt(center + radial * radius, center + radial * radius + tangent)
		for _, x in { -5.1, 5.1 } do
			for _, z in { -6.6, 6.6 } do
				local p = frame:PointToWorldSpace(Vector3.new(x, 0, z))
				clear = clear
					and p.X >= dealer.TestMin.X + 4
					and p.X <= dealer.TestMax.X - 4
					and p.Z >= dealer.TestMin.Y + 4
					and p.Z <= dealer.TestMax.Y - 4
			end
		end
	end
	check(clear, "The complete car envelope stays four studs inside the lot throughout the circle")
	local training = r.SpawnFrames.Training[1]
	local first = Vector3.new(table.unpack(r.School.path[1]))
	check(
		(training.Position - Vector3.new(540, 3.3, 70)).Magnitude < 0.001,
		"Training starts in the authored School aisle"
	)
	check(
		training.LookVector:Dot((first - training.Position).Unit) > 0.999,
		"Training faces the access road, independently of the final parking bay"
	)
	for _, id in
		{
			"MopedCourier",
			"Factory",
			"Construction",
			"CarCourier",
			"Sanitation",
			"Taxi",
			"Bus",
			"Postal",
			"Mechanic",
			"Tram",
			"Trolley",
		}
	do
		check(r.resolve("Jobs", id) == id and r.JobHubs[id] ~= nil, "Preserve job " .. id)
	end
	for _, id in { "frunze18", "frunze24", "gorky16", "razina22", "leningrad34", "kuybyshev56" } do
		check(r.resolve("Addresses", id) == id, "Preserve address " .. id)
	end
	for _, address in r.Addresses do
		check(
			(address.Parking.Position - address.Position).Magnitude <= 42,
			"Courier bay within delivery range: " .. address.Id
		)
	end
	local stops = {}
	for _, stop in r.Transit.Stops do
		check(not stops[stop.Id], "Unique stop")
		if not stop.Temporary then
			local queue =
				stop.PlatformFrame:PointToObjectSpace(Vector3.new(table.unpack(stop.Position)))
			check(
				math.abs(queue.Z) <= stop.PlatformWidth / 2 - 1.5,
				"Queue stays inside its physical platform"
			)
		end
		stops[stop.Id] = true
	end
	for _, id in
		{
			"Bus_Station",
			"Bus_NewBank",
			"Bus_Taxi",
			"Bus_SouthEast",
			"Bus_Depot",
			"Bus_Industrial",
			"Bus_SouthCenter",
			"Bus_Construction",
			"Bus_Postal",
			"Trolley_Station",
			"Trolley_East",
			"Trolley_Square",
			"Trolley_Civic",
			"Trolley_West",
			"Tram_Civic",
			"Tram_Market",
			"Tram_NewBank",
			"Tram_Bus",
			"Tram_SouthEast",
			"Tram_SouthWest",
			"Tram_Depot",
			"Tram_Industrial",
		}
	do
		check(stops[id] and r.resolve("Stops", id) == id, "Preserve stop " .. id)
	end
	check(
		r.Transit.Fleet.Bus == 3 and r.Transit.Fleet.Trolley == 2 and r.Transit.Fleet.Tram == 3,
		"Fleet 3/2/3"
	)
	local moved = R.fromCity(
		require(RS.CityV2Config),
		require(RS.CityV2Network),
		require(RS.CityV2Gameplay),
		{ TODO_Bank_Entrance = { 50, 2, 60 }, TODO_School_Interact = { 100, 2, 200 } }
	)
	check(
		(moved.Sites.Bank.Entry - Vector3.new(50, 2, 60)).Magnitude < 0.001,
		"Manual bank entry overrides registry"
	)
	check(
		(moved.Places.School.Interact - Vector3.new(100, 2, 200)).Magnitude < 0.001,
		"Manual school interaction"
	)
	check(
		(moved.Sites.Passport.Entry - r.Sites.Passport.Entry).Magnitude < 0.001,
		"Unmarked site keeps fallback"
	)
	local path = require(RS.Shared.world.CityRoadPath)
	local pickup = require(game.ServerScriptService.Server.game.CourierAccess).pickup({
		locations = r.Locations,
	})
	check(
		(pickup - r.WorkParking.Position).Magnitude < 65
			and (pickup - r.Locations.Depot).Magnitude > 65,
		"V2 loading is beside the moped, separately from hiring"
	)
	for _, kind in { "CarCourier", "Sanitation" } do
		for _, address in r.ServiceAddresses[kind] do
			local leg, why = path.find(r.RoadGraph, r.WorkStations[kind].Depot, address.Parking)
			check(leg ~= nil and #leg <= 96, kind .. " address route: " .. why)
		end
	end
	local route, reason =
		path.find(r.RoadGraph, Vector3.new(-780, 3, -867), Vector3.new(540, 3, 70))
	check(route ~= nil and #route > 2, "Directed path connected: " .. reason)
	local Routes = require(RS.Shared.world.TransitRoutes)
	for kind, source in r.Transit.Routes do
		local compiled = Routes.compile(source.Points, true)
		local n = 0
		for _, stop in r.Transit.Stops do
			if stop.Route == kind then
				local p = Routes.project(compiled, Vector3.new(table.unpack(stop.RoutePosition)))
				check(p ~= nil and p.Distance < 0.1, "Stop on lane: " .. stop.Id)
				n += 1
			end
		end
		check(n == (if kind == "Minibus" then 5 else 11), "Expected stops: " .. kind)
	end
	local server = game.ServerScriptService.Server
	local exitPolicy = require(server.vehicle.VehicleExitPolicy)
	local exitState: any = {
		Kind = "Personal",
		Kernel = "ArcadeRaycastV1",
		PlayerId = 990091,
		OwnerId = 990091,
		SameCharacter = true,
		Alive = true,
		Unseated = true,
		SeatFree = true,
		SameTransition = true,
		RestAtExit = true,
		Reset = 0,
		ExitReset = 0,
		Speed = 0.2,
		Moved = 0.1,
		Upright = 1,
		Width = 10.12,
		Length = 13.15,
		LocalPosition = Vector3.new(-1, 2, 0),
	}
	check(
		exitPolicy.shouldSettle(exitState),
		"Late replicated seat pose can settle after owner's exit"
	)
	local studioOwner = table.clone(exitState)
	studioOwner.PlayerId, studioOwner.OwnerId = -1, -1
	check(exitPolicy.shouldSettle(studioOwner), "Studio test player can leave own car")
	for _, invalid in { 0, 1.5 } do
		local changed = table.clone(exitState)
		changed.PlayerId, changed.OwnerId = invalid, invalid
		check(not exitPolicy.shouldSettle(changed), "Owner id must be a nonzero integer")
	end
	for key, value in
		{
			Kind = "CarCourier",
			Kernel = "DeliveryBikeV1",
			OwnerId = 990092,
			SameCharacter = false,
			Alive = false,
			Unseated = false,
			SeatFree = false,
			SameTransition = false,
			RestAtExit = false,
			Reset = 1,
			Speed = 2.1,
			Moved = 1.6,
			Upright = 0.9,
			Width = 0,
			Length = 0 / 0,
			LocalPosition = Vector3.new(-8, 2, 0),
		}
	do
		local changed = table.clone(exitState)
		changed[key] = value
		check(not exitPolicy.shouldSettle(changed), "Exit settlement rejects " .. key)
	end
	local roof = table.clone(exitState)
	roof.LocalPosition = Vector3.new(0, 7, 0)
	check(not exitPolicy.shouldSettle(roof), "Do not interrupt a character jumping clear")
	local parked = table.clone(exitState)
	parked.LocalPosition = Vector3.new(-8, 2, 0)
	parked.ParkEligible, parked.ServerOwned, parked.Grounded = true, true, 4
	check(exitPolicy.shouldPark(parked), "Observed occupied rest permits empty parking")
	for key, value in
		{
			ParkEligible = false,
			ServerOwned = false,
			Grounded = 1,
			Moved = 0.26,
			Unseated = false,
			LocalPosition = Vector3.new(0, 2, 0),
		}
	do
		local changed = table.clone(parked)
		changed[key] = value
		check(not exitPolicy.shouldPark(changed), "Empty parking rejects " .. key)
	end
	local corrupt = table.clone(parked)
	corrupt.LocalPosition = Vector3.new(0 / 0, 0, 0)
	check(not exitPolicy.shouldPark(corrupt), "Invalid character pose cannot authorize parking")
	local sideFrame = CFrame.new(50, 3, 90) * CFrame.Angles(0, 0.7, 0)
	for _, width in { 10.12, 16 } do
		local point = sideFrame:PointToObjectSpace(exitPolicy.exitFrame(sideFrame, width).Position)
		check(
			point.X <= -width / 2 - 3 and math.abs(point.Y - 2) < 0.001,
			"Side exit clears visual body"
		)
	end
	local passenger = require(server.game.TransitPassengerService)
	for _, height in { 0, 0.8, 0.22 } do
		check(
			passenger.platformHeightMatches({ SurfaceHeight = height }, height),
			"Authored platform height"
		)
		check(
			not passenger.platformHeightMatches({ SurfaceHeight = height }, height + 0.01),
			"Wrong exit floor rejected"
		)
	end
	check(passenger.platformHeightMatches({}, 0.22), "Legacy platform context remains supported")
	check(
		not passenger.platformHeightMatches({ SurfaceHeight = 0 / 0 }, 0),
		"Invalid platform height rejected"
	)
	local schoolRules = require(server.game.DrivingSchoolRules)
	local geometry = r.School
	local approach = schoolRules.practice(training.Position, 0, 0)
	approach.stage = 4
	local approachDirection = (schoolRules.Path[1] - training.Position).Unit
	local approachSample: any = {
		Now = 2,
		Position = schoolRules.Path[1] - approachDirection * 13.5,
		Speed = 8,
		Forward = approachDirection,
		Seated = true,
		Belt = true,
		Lights = true,
		Signal = 1,
		Reset = 0,
	}
	schoolRules.observe(approach, approachSample)
	check(
		approach.point == 2 and approach.points == 0,
		"Exit waypoint advances within the corridor"
	)
	approachSample.Now, approachSample.Position = 2.2, schoolRules.Path[1] - approachDirection * 11
	schoolRules.observe(approach, approachSample)
	check(approach.points == 0, "Changing exit target does not issue a lane penalty")
	local normal = Vector3.new(table.unpack(geometry.normal))
	local line = Vector3.new(table.unpack(geometry.signalLine))
	local exit = Vector3.new(table.unpack(geometry.signalExit))
	local exam = schoolRules.practice(line - normal * 20, 0, 0)
	exam.stage, exam.point = 5, 4
	local sample: any = {
		Now = 1,
		Position = exit + normal,
		Speed = 8,
		Forward = normal,
		Seated = true,
		Belt = true,
		Lights = true,
		Signal = 1,
		SignalState = "Green",
		Reset = 0,
	}
	schoolRules.observe(exam, sample)
	check(exam.stage == 6 and exam.point == 4, "Green exit preserves the unvisited fourth waypoint")
	sample.Now, sample.Position = 1.2, exit + normal * 3
	schoolRules.observe(exam, sample)
	check(exam.points == 0, "Legal green exit does not incur a lane penalty")
	sample.Now, sample.Position = 2.2, schoolRules.Path[4] - normal * 2
	schoolRules.observe(exam, sample)
	check(exam.point == 5 and exam.points == 0, "Fourth waypoint advances normally")
	local indicated = schoolRules.practice(Vector3.zero, 0, 0)
	local turnSample: any = {
		Now = 1,
		Position = Vector3.zero,
		Speed = 8,
		Forward = Vector3.xAxis,
		Seated = true,
		Belt = true,
		Lights = true,
		Signal = 1,
		Reset = 0,
	}
	for i, degrees in { 0, 45, 70 } do
		local angle = math.rad(degrees)
		turnSample.Now = 1 + i * 0.2
		turnSample.Forward = Vector3.new(math.cos(angle), 0, math.sin(angle))
		schoolRules.observe(indicated, turnSample)
	end
	turnSample.Signal, turnSample.Now = 0, 6
	turnSample.Forward = Vector3.new(math.cos(math.rad(88)), 0, math.sin(math.rad(88)))
	schoolRules.observe(indicated, turnSample)
	check(indicated.points == 0, "Auto-cancelled indicated turn allows its final small correction")
	turnSample.Now, turnSample.Forward = 7, Vector3.xAxis
	schoolRules.observe(indicated, turnSample)
	check(indicated.points == 2, "A new large unannounced turn still incurs a penalty")
	local scene = require(server.world.DrivingSchoolScene)
	local sceneCity = Instance.new("Model")
	sceneCity.Parent = game.ServerStorage
	scene.create(sceneCity, geometry)
	local course: any = sceneCity:FindFirstChild("SchoolCourse")
	check(
		course.StopLine.Position.X == geometry.stopLine[1]
			and course.StopLine.Position.Z == geometry.stopLine[3],
		"Visible STOP line follows registry"
	)
	check(
		course.SignalHead.CFrame.LookVector:Dot(-normal) > 0.999,
		"Signal faces approaching driver"
	)
	check(
		scene.signal(sceneCity) == "Green" and course.Green.Material == Enum.Material.Neon,
		"Exam has a visible working green lamp"
	)
	check(
		course.Red.Material ~= Enum.Material.Neon and course.Yellow.Material ~= Enum.Material.Neon,
		"Only active signal lamp is lit"
	)
	sceneCity:Destroy()
	local Profiles, Memory = require(server.data.ProfileStore), require(server.data.MemoryAdapter)
	local profiles = Profiles.new(Memory.new())
	check(profiles:open(990091), "Memory migration fixture")
	check(
		profiles:apply(990091, "old:reward", function(data)
			data.Balance += 1234
			data.Owned.volna = true
			data.Owned.moped = true
			data.Garage.Cars.moped = { Color = 1, Fuel = 0, Burned = 0 }
			data.Career.XP = 1230
			data.Career.Operations.Courier = 10
			data.Civic = { Passport = true, Bank = true, Phone = true }
			data.Quests.CourierGoal = { Version = 1, Gifted = true, Seen = true }
			data.Garage.Cars.volna = {
				Color = 1,
				Fuel = 10000,
				Burned = 0,
				Impounded = true,
				TowSerial = 1,
				NeedsRecovery = false,
			}
			data.Quests.Story.Done.Passport = true
			data.Quests.Story.Skipped.Phone = true
			data.LicenseB = true
			data.TransitReceipts.stage_g_pending =
				{ Amount = 20, Kind = "Bus", State = "Pending", StopId = "Bus_Station" }
			return true, "OldReward"
		end),
		"Seed old owned progress"
	)
	local before = profiles:get(990091)
	local balance = before.Balance
	check(
		profiles:apply(990091, "old:reward", function(data)
			data.Balance += 1234
			return true, "OldReward"
		end),
		"Existing operation replay"
	)
	local migrated = require(server.data.ProfileSchema).migrate(profiles:get(990091))
	check(
		migrated
			and migrated.Balance == balance
			and migrated.LicenseB
			and migrated.Garage.Cars.volna.Impounded,
		"Migration keeps balance, licence and impounded property"
	)
	check(
		migrated.Quests.Story.Skipped.Phone
			and migrated.Quests.Story.Done.Passport
			and migrated.TransitReceipts.stage_g_pending.StopId == "Bus_Station",
		"Migration keeps skipped/done quests and pending legacy stop receipt"
	)
	check(
		migrated.Career.XP == 1230 and migrated.Career.Operations.Courier == 10,
		"Migration keeps XP and ten paid deliveries"
	)
	check(
		migrated.Owned.moped
			and migrated.Quests.CourierGoal.Gifted
			and migrated.Quests.CourierGoal.Seen,
		"Migration keeps received and seen courier gift"
	)
	check(
		migrated.Civic.Passport and migrated.Civic.Bank and migrated.Civic.Phone,
		"Migration keeps civic ownership flags"
	)
	check(
		profiles:get(990091).Balance == balance and profiles:get(990091).Owned.volna,
		"No duplicate reward or property loss"
	)
	profiles:close(990091)
	return { passed = count, failed = 0 }
end
