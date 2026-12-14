--!strict
-- Pure transactions + isolated MemoryAdapter. No live profile is opened.
return function(root: any): number
	local Schema = require(root.data.ProfileSchema)
	local Store = require(root.data.ProfileStore)
	local Memory = require(root.data.MemoryAdapter)
	local Rules = require(root.game.PersonalTransportRules)
	local Guard = require(root.vehicle.MotionGuard)
	local n = 0
	local function check(ok: any, message: string)
		assert(ok, message)
		n += 1
	end
	local catalog = require(root.game.VehicleCatalog)
	local finishes = require(root.game.CarFinishRules)
	for _, entry in catalog.list() do
		local distinct = {}
		for _, color in entry.Colors do
			distinct[color:ToHex()] = true
		end
		local total = 0
		for _ in distinct do
			total += 1
		end
		check(total >= 16, "Sixteen unique colors per vehicle: " .. entry.Id)
	end
	local adapter = Memory.new()
	local store = Store.new(adapter)
	check(store:open(981001), "Isolated session")
	check(
		store:apply(981001, "setup", function(p)
			p.Balance = 10000
			p.Owned.volna = true
			p.Owned.moped = true
			require(root.data.GarageSchema).migrate(p)
			return true, "OK"
		end),
		"Owned vehicles fixture"
	)
	local before = store:get(981001)
	local migrated = Schema.migrate(before)
	check(
		migrated and migrated.Balance == 10000 and migrated.Owned.moped,
		"Additive migration preserves property"
	)
	check(Schema.valid(Schema.migrate(migrated)), "Repeated migration validates")
	check(
		store:apply(981001, "new-finish", function(data)
			local car = data.Garage.Cars.volna
			car.Looks = { Rim = 3, Tint = 2, Plate = 1 }
			return finishes.change(data, "volna", "Coat", 2, #catalog.get("volna").Colors)
		end),
		"Old bronze finish accepts metallic coat"
	)
	check(store:close(981001), "Close isolated garage profile")
	check(store:open(981001), "Reopen isolated garage profile")
	local saved = store:get(981001)
	check(
		saved.Garage.Cars.volna.Looks.Coat == 2
			and saved.Garage.Cars.volna.Looks.Rim == 3
			and saved.Balance == 10000
			and saved.Owned.moped,
		"Separate session retains garage and unrelated property"
	)
	adapter.failAfter = 1
	check(
		store:apply(981001, "tow:volna:1", function(p)
			return Rules.tow(p, "volna", 1)
		end),
		"Lost response resolves"
	)
	check(
		store:apply(981001, "tow:volna:1", function(p)
			return Rules.tow(p, "volna", 1)
		end),
		"Replay accepted"
	)
	local p = store:get(981001)
	check(p.Balance == 9500 and p.Garage.Cars.volna.Impounded, "Exactly one debit")
	check(Schema.valid(p), "Impounded profile valid")
	p.Garage.Cars.volna.NeedsRecovery = true
	check(Rules.collect(p, "volna", 1), "Collect paid vehicle")
	check(not p.Garage.Cars.volna.NeedsRecovery, "Collection clears the recovery marker")
	check(Rules.collect(p, "volna", 1), "Collect replay is harmless")
	p.Operations, p.Order = {}, {}
	check(
		Rules.tow(p, "volna", 1) and p.Balance == 9500,
		"Durable receipt survives journal eviction and collection"
	)
	check(not Rules.tow(p, "volna", 3), "Cannot skip quote serial")
	check(Rules.tow(p, "volna", 2) and p.Balance == 9000, "Next real recovery charges once")
	check(not Rules.collect(p, "volna", 1), "Old collection cannot release new impound")
	check(not Rules.tow(p, "yantar", 1), "Cannot tow unowned car")
	p.Balance = 499
	check(
		not Rules.tow(p, "moped", 1) and not p.Garage.Cars.moped.Impounded,
		"Insufficient funds is atomic"
	)
	local broken = Schema.migrate(p)
	broken.Garage.Cars.volna.TowSerial = "bad"
	check(not Schema.valid(broken), "Damaged transport state rejected")
	broken.Garage.Cars.volna.TowSerial = nil
	broken.Garage.Cars.volna.Impounded = true
	check(not Schema.valid(broken), "Impound without a paid serial is damaged data")
	local g = Guard.new(70)
	for _ = 1, 120 do
		check(Guard.step(g, 1 / 60, 70 / 60, 70, 3, true), "Normal speed permitted")
	end
	check(not Guard.step(g, 1 / 60, 500, 70, 3, true), "Teleport rejected")
	check(not Guard.step(Guard.new(70), 1 / 60, 0, 0 / 0, 3, true), "NaN rejected")
	local air = Guard.new(30)
	local valid = true
	for _ = 1, 240 do
		valid = Guard.step(air, 1 / 60, 0, 0, 10, false)
	end
	check(not valid, "Sustained flight rejected")
	-- Service routing with two owned vehicles; no world movement is substituted.
	local fakeRoot = Instance.new("Part")
	fakeRoot.Position = Vector3.new(195, 3, 75)
	local human = { Health = 100, SeatPart = nil }
	local character = {
		FindFirstChild = function()
			return fakeRoot
		end,
		FindFirstChildOfClass = function()
			return human
		end,
	}
	local player: any = { UserId = 981001, Character = character }
	check(
		store:apply(981001, "phone", function(data)
			data.Civic.Phone = true
			data.LicenseB = true
			data.Garage.Cars.volna.Impounded = false
			data.Garage.Cars.volna.NeedsRecovery = nil
			return true, "OK"
		end),
		"Phone prerequisite"
	)
	local live: { [string]: any } = {}
	local serial = 0
	local mocked = {
		get = function(_p: any, _kind: string, id: string?)
			return live[id or "volna"]
		end,
		remove = function(_p: any, _kind: string, id: string)
			live[id] = nil
			return true, "Removed"
		end,
		finish = function(_p: any, _kind: string, id: string)
			live[id] = nil
			return true, "Removed"
		end,
		findParking = function()
			return CFrame.new(175, 3.3, 75)
		end,
		spawn = function(_p: any, _kind: string, id: string)
			serial += 1
			live[id] = {
				car = {
					model = {
						Parent = true,
						GetAttribute = function()
							return id
						end,
					},
					chassis = { CFrame = CFrame.new(), Position = Vector3.zero },
					seat = { Occupant = nil },
				},
				serial = serial,
			}
			return true, "Spawned"
		end,
	}
	local service = require(root.game.PersonalTransportService).new({
		profiles = store,
		vehicles = mocked,
		dealer = {
			flush = function()
				return true, "OK"
			end,
			attach = function() end,
		},
	})
	local session: any = {}
	service.handle(player, session, "OpenMyTransport", nil)
	local function payload(id: string): string
		return id .. ":" .. session.vehicleQuotes[id].Token
	end
	service.handle(player, session, "CallPersonal", payload("volna"))
	local first = live.volna
	service.handle(player, session, "CallPersonal", payload("moped"))
	check(live.volna == first and live.moped ~= nil, "Calling moped keeps parked car")
	local bike = live.moped
	service.handle(player, session, "CallPersonal", payload("volna"))
	check(live.volna ~= first and live.moped == bike, "Call replaces only the same catalog car")
	live.volna.car.seat.Occupant = {}
	local occupied = live.volna
	check(
		service.handle(player, session, "CallPersonal", payload("volna")) == "ExitVehicleFirst"
			and live.volna == occupied,
		"Occupied copy cannot be replaced"
	)
	live.volna.car.seat.Occupant = nil
	local savedBalance = store:get(981001).Balance
	check(
		service.handle(player, session, "TowPersonal", payload("volna"))
				== "Целый транспорт можно бесплатно подогнать."
			and store:get(981001).Balance == savedBalance,
		"Healthy car is never charged towing"
	)
	check(
		service.handle(player, session, "CallPersonal", "volna:0000")
			== "Открой список транспорта заново.",
		"Forged quote rejected"
	)
	live.volna.car.chassis.CFrame = CFrame.Angles(0, 0, math.pi)
	service.handle(player, session, "TowPersonal", payload("volna"))
	check(
		store:get(981001).Balance == savedBalance - 500 and live.moped == bike,
		"Tow charges only the selected vehicle"
	)
	fakeRoot.Position = require(game.ReplicatedStorage.Shared.world.PersonalParking).Impound
	service.handle(player, session, "CollectPersonal", payload("volna"))
	live.volna.car.chassis.CFrame = CFrame.Angles(0, 0, math.pi)
	service.handle(player, session, "TowPersonal", payload("volna"))
	check(
		store:get(981001).Balance == savedBalance - 1000,
		"A new recovery after collection needs a new paid serial"
	)
	service.handle(player, session, "TowPersonal", payload("volna"))
	check(
		store:get(981001).Balance == savedBalance - 1000,
		"Repeating the paid recovery never charges twice"
	)
	fakeRoot:Destroy()
	store:close(981001)
	return n
end
