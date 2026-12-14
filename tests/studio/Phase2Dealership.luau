--!strict
-- Isolated MemoryAdapter and fake clock/vehicle records. Never opens a game DataStore.
return function(serverRoot: any): any
	local root = serverRoot or game.ServerScriptService.Server
	local Schema = require(root.data.ProfileSchema)
	local Memory = require(root.data.MemoryAdapter)
	local Store = require(root.data.ProfileStore)
	local Rules = require(root.game.DealerRules)
	local Catalog = require(root.game.VehicleCatalog)
	local Dealer = require(root.game.DealerService)
	local Config = require(root.game.DealerConfig)
	local passed = 0
	local function check(value: boolean, message: string)
		assert(value, message)
		passed += 1
	end
	local old = Schema.new()
	for _, entry in Catalog.list() do
		check(
			entry.Seats >= 2 and entry.Seats <= 7,
			"Body capacity differs from prototype driver seat"
		)
		check(
			entry.TopSpeedKmh >= 140 and entry.Accel0to100 > 0,
			"Display specifications populated"
		)
		check(
			entry.AccelTargetKmh == 60 and entry.AccelSeconds > 0,
			"Unreachable 100 uses numeric 0-60 estimate"
		)
	end
	check(
		Catalog.get("strizh").TopSpeedKmh > Catalog.get("volna").TopSpeedKmh
			and Catalog.get("strizh").Accel0to100 < Catalog.get("volna").Accel0to100,
		"Sport specification exceeds starter"
	)
	old.Garage = nil
	old.Balance, old.Owned.volna, old.LicenseB = 54321, true, true
	local migrated = Schema.migrate(old)
	check(migrated and Schema.valid(migrated), "Legacy v4 accepts additive garage migration")
	check(
		migrated.Balance == 54321 and migrated.Owned.volna and migrated.LicenseB,
		"Property preserved"
	)
	check(
		old.Garage == nil and migrated.Garage.Cars.volna.Fuel == 45000,
		"Legacy cars start full; input untouched"
	)
	migrated.Garage.Cars.volna.Color = 3
	migrated.Garage.Cars.volna.Fuel = 12345
	local again = Schema.migrate(migrated)
	check(
		again.Garage.Cars.volna.Color == 3 and again.Garage.Cars.volna.Fuel == 12345,
		"Repeat migration preserves paint/fuel"
	)
	local bad = Schema.copy(migrated)
	bad.Garage.Cars.volna.Fuel = -1
	check(
		Schema.migrate(bad) == nil and bad.Garage.Cars.volna.Fuel == -1,
		"Corrupt fuel rejected without replacement"
	)
	bad.Garage.Cars.volna = "broken"
	check(not Schema.valid(bad), "Malformed garage entry rejected without throwing")
	local memory = Memory.new()
	memory.records.Player_811 = bad
	local rejected = Store.new(memory)
	check(
		not rejected:open(811) and memory.records.Player_811.Garage.Cars.volna == "broken",
		"Corrupt stored profile never overwritten"
	)
	local store = Store.new(memory)
	check(store:open(812), "Memory profile opens")
	check(
		store:apply(812, "fixture", function(data)
			data.Balance = 200000
			data.Quests.Story.Skipped.LicenseB = true
			return true, "Fixture"
		end),
		"Fixture initialized"
	)
	memory.failAfter = 1
	check(
		store:apply(812, "purchase:volna", function(data)
			return Rules.buy(data, "volna", 3)
		end),
		"Unknown purchase outcome retried idempotently"
	)
	local bought = store:get(812)
	local balance = 200000 - Catalog.get("volna").Price
	check(
		bought.Balance == balance and bought.Owned.volna and not bought.LicenseB,
		"Unlicensed purchase permitted once"
	)
	check(
		bought.Garage.Cars.volna.Color == 3 and bought.Garage.Cars.volna.Fuel == 11250,
		"Paint and quarter tank stored"
	)
	check(not bought.Quests.Story.Skipped.LicenseB, "Unlicensed buyer guided back to school")
	check(store:apply(812, "purchase:volna", function(data)
		return Rules.buy(data, "volna", 6)
	end) and store:get(812).Balance == balance, "Repeated confirmation never debits again")
	check(
		not Rules.buy(Schema.copy(bought), "volna", 1),
		"Ownership guards beyond bounded operation journal"
	)
	for _, invalid in { 0, 7, 1.5, -2 } do
		check(not Rules.buy(Schema.copy(bought), "yantar", invalid), "Color allowlist")
	end
	check(
		store:apply(812, "burn:1000", function(data)
			return Rules.burn(data, "volna", 1000)
		end),
		"Fuel checkpoint"
	)
	local first = Rules.quote(store:get(812), "volna", "Full")
	check(
		first.Coupon and first.Price == 0 and first.Amount == 34750,
		"First full tank coupon is server-calculated"
	)
	memory.failAfter = 1
	check(
		store:apply(812, "refuel:coupon", function(data)
			return Rules.refuel(data, first)
		end),
		"Coupon survives unknown committed response"
	)
	local full = store:get(812)
	check(
		full.Garage.FuelCouponUsed
			and full.Garage.Cars.volna.Fuel == 45000
			and full.Balance == balance,
		"Coupon consumed once without debit"
	)
	check(full.Quests.Completed.Refueled == true, "Full tank proves fuel quest")
	check(
		store:apply(812, "refuel:coupon", function(data)
			return Rules.refuel(data, first)
		end) and store:get(812).Garage.Cars.volna.Fuel == 45000,
		"Refuel receipt replay cannot exceed capacity"
	)
	check(
		store:apply(812, "old-burn-new-journal-id", function(data)
			return Rules.burn(data, "volna", 1000)
		end) and store:get(812).Garage.Cars.volna.Fuel == 45000,
		"Cumulative burn protects replay after refill and journal eviction"
	)
	check(
		store:apply(812, "next-burn", function(data)
			return Rules.burn(data, "volna", 1123)
		end),
		"Next movement checkpoint"
	)
	local partial = Rules.quote(store:get(812), "volna", 5)
	check(
		not partial.Coupon and partial.Amount == 123 and partial.Price == 7,
		"Capped fractional litre charged correctly at 50 rub/l"
	)
	check(store:apply(812, "refuel:paid", function(data)
		return Rules.refuel(data, partial)
	end) and store:get(812).Balance == balance - 7, "Paid refill debits once")
	local fresh = Schema.new()
	fresh.Balance = 200000
	Rules.buy(fresh, "volna", 1)
	Rules.refuel(fresh, Rules.quote(fresh, "volna", 5))
	check(
		not fresh.Garage.FuelCouponUsed and not fresh.Quests.Completed.Refueled,
		"Partial refill neither spends coupon nor proves full tank"
	)
	check(
		not Rules.quote(fresh, "volna", 0) and not Rules.quote(fresh, "volna", math.huge),
		"Invalid fuel amounts rejected"
	)
	check(not Rules.refuel(fresh, first), "Stale quote rejected")
	check(
		store:apply(812, "license-fixture", function(data)
			data.LicenseB = true
			return true, "Fixture"
		end),
		"Licensed fixture"
	)
	local now, finishes, spawns, returns = 0, 0, 0, 0
	local human: any = { Health = 100 }
	local anchor: any = { Position = Vector3.new(195, 4, 104) }
	function anchor:IsA(class: string): boolean
		return class == "BasePart"
	end
	local character: any = {}
	function character:FindFirstChild(_name: string): any
		return anchor
	end
	function character:FindFirstChildOfClass(_name: string): any
		return human
	end
	function character:PivotTo(pose: CFrame)
		anchor.Position = pose.Position
		returns += 1
	end
	human.Parent = character
	local player: any = { UserId = 812, Character = character }
	local records: any = {}
	local owned = Instance.new("Folder")
	local vehicles: any = {}
	function vehicles.get(_player: any, kind: string): any
		return records[kind]
	end
	function vehicles.spawn(
		_player: any,
		kind: string,
		_id: string,
		_options: any
	): (boolean, string)
		if records[kind] then
			return false, "AlreadySpawned"
		end
		spawns += 1
		local model = Instance.new("Model")
		model:SetAttribute("CatalogId", "volna")
		model.Parent = owned
		local seat: any = { CFrame = Config.TestSpawn }
		function seat:Sit(h: any)
			self.Occupant = h
		end
		records[kind] = {
			car = {
				model = model,
				seat = seat,
				chassis = {
					Position = Config.TestSpawn.Position,
					AssemblyLinearVelocity = Vector3.zero,
				},
			},
		}
		return true, "Spawned"
	end
	function vehicles.finish(_player: any, kind: string)
		if records[kind] then
			records[kind].car.model:Destroy()
			records[kind] = nil
			finishes += 1
		end
	end
	local openedPanels = 0
	local dealer = Dealer.new({
		profiles = store,
		vehicles = vehicles,
		city = { locations = { Garage = anchor.Position } },
		clock = function()
			return now
		end,
		near = function()
			return true
		end,
		notify = function(_player: any, _notice: any, panel: any)
			if panel then
				openedPanels += 1
			end
		end,
	})
	local session: any = { previewCar = "volna" }
	dealer.handle(player, session, "InspectCar", "strizh")
	check(session.previewCar == "strizh", "Inspect preserves string catalog ID")
	session.previewCar = "volna"
	openedPanels = 0
	check(
		dealer.handle(player, session, "TestDriveStart", nil) ~= nil and session.testDrive ~= nil,
		"Test starts with licensed nearby player"
	)
	dealer.handle(player, session, "TestDriveStart", nil)
	check(spawns == 1, "One test car per player")
	now = 119
	dealer.tick(player, session, 0.2)
	check(records.TestDrive ~= nil, "Test remains before two minute deadline")
	now = 120
	dealer.tick(player, session, 0.2)
	check(
		records.TestDrive == nil and session.testDrive == nil and finishes == 1 and returns == 2,
		"Deadline removes car and returns player"
	)
	dealer.handle(player, session, "TestDriveStart", nil)
	records.TestDrive.car.chassis.Position = Vector3.new(300, 3, 150)
	dealer.tick(player, session, 0.2)
	check(records.TestDrive == nil and finishes == 2, "Leaving bounds ends test immediately")
	local beforeReturns = returns
	dealer.handle(player, session, "TestDriveStop", nil)
	check(returns == beforeReturns, "Stop remote cannot teleport without active test")
	dealer.handle(player, session, "TestDriveStart", nil)
	dealer.cleanup(player, session)
	check(records.TestDrive == nil and finishes == 3, "Disconnect removes test car")
	vehicles.spawn(player, "Personal", "volna", {})
	local personal = records.Personal
	personal.car.seat.Occupant = human
	personal.car.chassis.Position = Config.FuelBay.Position
	dealer.attach(player, personal, store:get(812))
	local refuelMarker = {}
	session.refuel = refuelMarker
	dealer.handle(player, session, "OpenFuel", nil)
	check(
		openedPanels == 0 and session.refuel == refuelMarker,
		"Repeated pump interaction cannot open a second panel during refueling"
	)
	session.refuel = nil
	local initial = personal.car.model:GetAttribute("FuelMilli")
	now += 0.2
	dealer.tick(player, session, 0.2)
	check(
		personal.car.model:GetAttribute("FuelMilli") == initial,
		"No consumption while stationary"
	)
	for _ = 1, 5 do
		personal.car.chassis.Position += Vector3.new(10, 0, 0)
		now += 0.2
		dealer.tick(player, session, 0.2)
	end
	check(
		personal.car.model:GetAttribute("FuelMilli") < initial,
		"Movement consumes catalogue fuel"
	)
	dealer.cleanup(player, session)
	check(store:get(812).Garage.Cars.volna.Fuel < initial, "Exit checkpoints fuel to profile")
	owned:Destroy()
	store:close(812)
	return { Passed = passed, Storage = "Memory only", PhysicsChanged = false }
end
