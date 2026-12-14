--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Http = game:GetService("HttpService")
local Catalog = require(script.Parent.VehicleCatalog)
local Rules = require(script.Parent.DealerRules)
local Config = require(script.Parent.DealerConfig)
local Economy = require(script.Parent.EconomyConfig)
local Career = require(script.Parent.CareerRules)
local Service = {}
function Service.new(context: any): any
	local profiles, city, notify = context.profiles, context.city, context.notify
	local clock = context.clock or os.clock
	local vehicles = context.vehicles or require(script.Parent.Parent.vehicle.VehicleService)
	local tracks: { [number]: { [string]: any } } = {}
	local function currentTrack(player: Player): any
		local record = vehicles.get(player, "Personal")
		local id = record and record.car.model:GetAttribute("CatalogId")
		return tracks[player.UserId] and tracks[player.UserId][id]
	end
	local pumpUser: number? = nil
	local api = {}
	local function garageNear(player: Player): boolean
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
			return false
		end
		if city.manual then
			return context.near(player, city.locations.Garage, 18)
		end
		return Rules.inside(
			root.Position,
			Config.GarageMin or Vector2.new(140, 92),
			Config.GarageMax or Vector2.new(246, 192)
		)
	end
	local function showroomNear(player: Player): boolean
		if not city.manual then
			return garageNear(player)
		end
		if context.near(player, city.locations.Dealer, 16) then
			return true
		end
		for _, position in (city.dealer and city.dealer.Displays) or {} do
			if context.near(player, position, 12) then
				return true
			end
		end
		return false
	end
	local function setFuel(t: any)
		local m = t.Record.car.model
		m:SetAttribute("FuelMilli", t.Fuel)
		m:SetAttribute("TankLitres", Catalog.get(t.Id).TankLitres)
		m:SetAttribute("FuelEmpty", t.Fuel <= 0)
	end
	local function flushOne(player: Player, t: any): (boolean, string)
		if not t then
			return true, "NoFuelRecord"
		end
		if t.Burned <= t.Confirmed then
			return true, "FuelUnchanged"
		end
		if t.Busy then
			return false, "ProfileBusy"
		end
		t.Busy = true
		local target = t.Burned
		local ok, reason = profiles:apply(
			player.UserId,
			"fuel:" .. t.Token .. ":" .. target,
			function(data)
				return Rules.burn(data, t.Id, target)
			end
		)
		t.Busy = false
		if ok then
			t.Confirmed = math.max(t.Confirmed, target)
		end
		t.FlushAt = clock() + (if ok then 30 else 2)
		return ok, reason
	end
	local function flush(player: Player): (boolean, string)
		for _, t in tracks[player.UserId] or {} do
			local ok, reason = flushOne(player, t)
			if not ok then
				return ok, reason
			end
		end
		return true, "FuelSaved"
	end
	api.flush = flush
	function api.attach(player: Player, record: any, data: any)
		local id = record.car.model:GetAttribute("CatalogId")
		local car = data.Garage.Cars[id]
		require(script.Parent.Parent.vehicle.PersonalFinish).apply(
			record,
			Catalog.get(id),
			player.UserId,
			car
		)
		tracks[player.UserId] = tracks[player.UserId] or {}
		if Catalog.get(id).Electric then
			tracks[player.UserId][id] = nil
			record.car.model:SetAttribute("FuelEmpty", false)
			return
		end
		tracks[player.UserId][id] = {
			Id = id,
			Record = record,
			Fuel = car.Fuel,
			Burned = car.Burned,
			Confirmed = car.Burned,
			Fraction = 0,
			Token = Http:GenerateGUID(false),
			Last = record.car.chassis.Position,
			At = clock(),
			FlushAt = clock() + 30,
		}
		setFuel(tracks[player.UserId][id])
	end
	local function teleportBack(player: Player, destination: CFrame)
		local character = player.Character
		local human = character and character:FindFirstChildOfClass("Humanoid")
		if character and human and human.Health > 0 then
			human.Sit = false
			character:PivotTo(destination)
			-- Let the destroyed SeatWeld replicate before the final character teleport.
			-- Otherwise the client's last seated frame can put it back on the test lot.
			task.delay(0.25, function()
				if player.Parent and player.Character == character and human.Health > 0 then
					local root = character:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						root.AssemblyLinearVelocity = Vector3.zero
						root.AssemblyAngularVelocity = Vector3.zero
					end
					character:PivotTo(destination)
				end
			end)
		end
	end
	local function endTest(player: Player, session: any, back: boolean)
		local destination = session.testDrive and session.testDrive.Return or Config.Return
		session.testDrive = nil
		vehicles.finish(player, "TestDrive")
		if back and destination then
			teleportBack(player, destination)
		end
	end
	local function clearHose(session: any)
		local f = session.refuel
		if f and f.Hose then
			f.Hose:Destroy()
		end
		if pumpUser == session.userId then
			pumpUser = nil
		end
		session.refuel = nil
	end
	local function fuelReady(player: Player): (any, string?)
		local t = currentTrack(player)
		local record = vehicles.get(player, "Personal")
		if not t or not record or t.Record ~= record then
			return nil, L10n.source("Text.9ab863615649")
		end
		local human = record.car.seat.Occupant
		if human and human.Parent ~= player.Character then
			return nil, L10n.source("Text.c5964f3ed9b4")
		end
		if
			(record.car.chassis.Position - Config.FuelPump).Magnitude > 22
			or not context.near(player, Config.FuelPump, 24)
		then
			return nil, L10n.source("Text.3792d0173e02")
		end
		if record.car.chassis.AssemblyLinearVelocity.Magnitude >= 0.8 then
			return nil, L10n.source("Text.e37c3d23541f")
		end
		return t, nil
	end
	local function hasActivity(session: any): boolean
		return session.job
			or session.factoryJob
			or session.occupation
			or session.transportJob
			or session.taxiShift
			or session.taxiRequestId
			or session.transitRide
			or (
				session.exam ~= nil
				and (session.exam.phase == "Practice" or session.exam.phase == "Award")
			)
	end
	function api.snapshot(player: Player, session: any, data: any): any
		if not data then
			return {}
		end
		local id = session.previewCar or data.SelectedCar
		local row = nil
		for _, entry in Catalog.snapshot(data.Owned) do
			if entry.Id == id then
				row = entry
				break
			end
		end
		local result: any = {
			DealerCard = row,
			CarColor = session.previewColor
				or (data.Garage.Cars[id] and data.Garage.Cars[id].Color)
				or 1,
			FuelPrice = Economy.FuelPricePerLitre,
			ResidentPending = data.Quests.Story.Done.Fuel == true
				and data.Quests.Story.Done.Bought == true
				and not data.Garage.ResidentSeen,
			PurchaseConfirm = session.purchaseQuote,
		}
		local t = currentTrack(player)
		if t then
			result.FuelOffer = {
				Id = t.Id,
				Name = Catalog.get(t.Id).Name,
				Fuel = t.Fuel / 1000,
				Capacity = Catalog.get(t.Id).TankLitres,
				Coupon = not data.Garage.FuelCouponUsed,
			}
		end
		if session.testDrive then
			local test = session.testDrive
			local points = {}
			for offset = 0, #Config.Circuit - 1 do
				table.insert(
					points,
					Config.Circuit[(test.Index - 1 + offset) % #Config.Circuit + 1]
				)
			end
			result.TestDrive = {
				Title = L10n.source("Text.d00829acab15") .. tostring((test.Laps or 0) + 1),
				Laps = test.Laps or 0,
				EndsAt = workspace:GetServerTimeNow() + math.max(0, test.End - clock()),
				Target = points[1],
				Route = points,
			}
		end
		if session.refuel then
			local f = session.refuel
			result.Refuel = {
				Title = L10n.source("Text.b614ba4663dd"),
				Progress = math.clamp((clock() - f.Start) / f.Duration, 0, 1),
				Amount = f.Quote.Amount / 1000,
				Price = f.Quote.Price,
				Pending = f.Finalized == true,
				Target = Config.FuelPump,
			}
		end
		if
			result.Quest == nil
			and data.Quests.Story.Done.Bought
			and data.LicenseB
			and not data.Quests.Story.Done.Fuel
		then
			result.FuelRoute = Config.FuelApproach
		end
		local rewards = {}
		for carId, owned in data.Garage.Cars do
			if owned.PurchaseSeen == false then
				table.insert(rewards, {
					Id = "CarBought:" .. carId,
					Title = Catalog.get(carId).Name,
					RewardText = L10n.source("Text.1af62bb50d91"),
					Money = 0,
					LevelBefore = Career.level(data.Career.XP),
					LevelAfter = Career.level(data.Career.XP),
				})
			end
		end
		result.CarRewards = rewards
		return result
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		session.userId = player.UserId
		if
			action == "AckQuestReward"
			and type(payload) == "string"
			and payload:match("^CarBought:")
		then
			local id = payload:sub(11)
			local _, reason = profiles:apply(player.UserId, "car-seen:" .. id, function(data)
				local car = data.Garage.Cars[id]
				if not car then
					return false, "NotOwned"
				end
				car.PurchaseSeen = true
				return true, "Seen"
			end)
			return reason
		elseif action == "AckResident" then
			local ok, reason = profiles:apply(player.UserId, "resident-seen:v1", function(data)
				if not data.Quests.Story.Done.Fuel then
					return false, "NotCompleted"
				end
				data.Garage.ResidentSeen = true
				return true, "Seen"
			end)
			return if ok then L10n.source("Text.376479fdbc42") else reason
		elseif action == "TestDriveStop" then
			if not session.testDrive then
				return L10n.source("Text.1553b09c7595")
			end
			endTest(player, session, true)
			return L10n.source("Text.0038e19a0c64")
		elseif action == "RefuelCancel" then
			if session.refuel and session.refuel.Finalized then
				return L10n.source("Text.9506fd3ef7f7")
			end
			clearHose(session)
			return L10n.source("Text.750e0c45d5a3")
		elseif action == "OpenFuel" then
			if session.refuel then
				return L10n.source("Text.30dec991f915")
			end
			local t, reason = fuelReady(player)
			if not t then
				return reason
			end
			notify(player, nil, "Fuel")
			return L10n.source("Text.0f43aa51dc3c")
		end
		if
			session.testDrive
			and (
				action == "BuyCar"
				or action == "QuotePurchase"
				or action == "ConfirmPurchase"
				or action == "SpawnPersonal"
			)
		then
			return L10n.source("Text.cb866bbe9f4d")
		end
		if action == "InspectCar" then
			if not showroomNear(player) then
				return L10n.source("Text.c3b9fa7f6c39")
			end
			if not Catalog.get(payload) or Catalog.get(payload).RewardOnly then
				return "InvalidRequest"
			end
			session.previewCar, session.previewColor, session.purchaseQuote = payload, nil, nil
			notify(player, nil, "Dealer")
			return L10n.source("Text.2fda8a16acc5")
		elseif action == "SelectCarColor" then
			local entry = Catalog.get(session.previewCar or profiles:get(player.UserId).SelectedCar)
			if
				not showroomNear(player)
				or not entry
				or not Rules.color(entry, tonumber(payload))
			then
				return "InvalidRequest"
			end
			session.previewColor, session.purchaseQuote = tonumber(payload), nil
			return L10n.source("Text.16feb9deb0b1")
		elseif action == "QuotePurchase" then
			if not showroomNear(player) then
				return L10n.source("Text.d343bc68b1ca")
			end
			local data = profiles:get(player.UserId)
			local entry = Catalog.get(session.previewCar or data.SelectedCar)
			if data.Owned[entry.Id] then
				return "AlreadyOwned"
			end
			session.purchaseQuote = {
				Token = Http:GenerateGUID(false),
				Id = entry.Id,
				Color = session.previewColor or 1,
				Price = entry.Price,
				Name = entry.Name,
			}
			return L10n.source("Text.0cc76ba620e4")
		elseif action == "BuyCar" then
			return L10n.source("Text.5c80763616fe")
		elseif action == "ConfirmPurchase" then
			local q = session.purchaseQuote
			if not q or payload ~= q.Token then
				return "InvalidRequest"
			end
			if not showroomNear(player) then
				return L10n.source("Text.d343bc68b1ca")
			end
			local ready, reason = vehicles.prepareCatalog(q.Id)
			if not ready then
				return reason
			end
			local ok, message = profiles:apply(player.UserId, "purchase:" .. q.Id, function(data)
				return Rules.buy(data, q.Id, q.Color)
			end)
			if not ok then
				return message
			end
			session.purchaseQuote = nil
			local data = profiles:get(player.UserId)
			if data.LicenseB and not vehicles.get(player, "Personal") then
				local spawned = vehicles.spawn(player, "Personal", q.Id, { Color = q.Color })
				if spawned then
					api.attach(player, vehicles.get(player, "Personal", q.Id), data)
				end
			end
			return if data.LicenseB
				then L10n.source("Text.866c1a6eee66")
				else L10n.source("Text.a1f026ac1908")
		elseif action == "SpawnPersonal" or action == "DespawnPersonal" then
			if not garageNear(player) and not context.near(player, city.locations.Garage, 18) then
				return "TooFar"
			end
			if session.refuel then
				return L10n.source("Text.16ddfb2c6f3f")
			end
			if action == "DespawnPersonal" then
				local record = vehicles.get(player, "Personal")
				if record and record.car.seat.Occupant then
					return "ExitVehicleFirst"
				end
				local ok, reason = flush(player)
				if not ok then
					return reason
				end
				local removed, message = vehicles.remove(player, "Personal")
				if removed then
					if tracks[player.UserId] and record then
						tracks[player.UserId][record.car.model:GetAttribute("CatalogId")] = nil
					end
				end
				return message
			end
			local data = profiles:get(player.UserId)
			local entry = Catalog.get(payload or session.previewCar or data.SelectedCar)
			if not entry or not data.Owned[entry.Id] then
				return "NotOwned"
			end
			if data.Garage.Cars[entry.Id].Impounded or data.Garage.Cars[entry.Id].NeedsRecovery then
				return L10n.source("Text.d306ca6f4863")
			end
			if not data.LicenseB and entry.Id ~= "moped" then
				return L10n.source("Text.a81162fd9bef")
			end
			local ok, reason = vehicles.spawn(
				player,
				"Personal",
				entry.Id,
				{ Color = data.Garage.Cars[entry.Id].Color }
			)
			if ok then
				api.attach(player, vehicles.get(player, "Personal", entry.Id), data)
			end
			return reason
		elseif action == "TestDriveStart" then
			if not showroomNear(player) then
				return L10n.source("Text.d343bc68b1ca")
			end
			if session.testDrive then
				return L10n.source("Text.e52747efd9d6")
			end
			if hasActivity(session) or session.refuel then
				return L10n.source("Text.215e26245601")
			end
			local data = profiles:get(player.UserId)
			if not data.LicenseB then
				return L10n.source("Text.a35d41dac92a")
			end
			local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if not human or human.Health <= 0 or human.SeatPart then
				return L10n.source("Text.2f3d110701d1")
			end
			local id = session.previewCar or data.SelectedCar
			local ok, reason = vehicles.spawn(player, "TestDrive", id, {
				Color = session.previewColor
					or (data.Garage.Cars[id] and data.Garage.Cars[id].Color)
					or 1,
			})
			if not ok then
				return reason
			end
			session.testDrive =
				{ End = clock() + Config.TestSeconds, Index = 1, Started = clock(), Laps = 0 }
			local record = vehicles.get(player, "TestDrive")
			player.Character:PivotTo(record.car.seat.CFrame * CFrame.new(0, 2, 0))
			record.car.seat:Sit(human)
			if city.leaveForDrive then
				local outside = city.leaveForDrive(player)
				if outside then
					session.testDrive.Return = outside + outside.LookVector * 4 + Vector3.yAxis
				end
			end
			return L10n.source("Text.8f4340deb603")
		elseif action == "RefuelStart" then
			if session.refuel or pumpUser then
				return L10n.source("Text.238980c86379")
			end
			local t, reason = fuelReady(player)
			if not t then
				return reason
			end
			local ok, message = flush(player)
			if not ok then
				return message
			end
			-- flush may yield; another driver can reserve the one pump meanwhile.
			if pumpUser then
				return L10n.source("Text.238980c86379")
			end
			local quote = Rules.quote(
				profiles:get(player.UserId),
				t.Id,
				if payload == "Full" then "Full" else tonumber(payload)
			)
			if not quote then
				return L10n.source("Text.7bb639736e6b")
			end
			if quote.Amount == 0 and not quote.Coupon then
				return L10n.source("Text.21dbb17ea6c6")
			end
			if profiles:get(player.UserId).Balance < quote.Price then
				return "NotEnoughMoney"
			end
			local hose = Instance.new("Model")
			hose.Name, hose.Parent = "RefuelHose", city.dealer.Model
			local finish = Instance.new("Attachment")
			finish.Name, finish.Position, finish.Parent =
				"FuelNozzleAttachment", Vector3.new(3, 0.5, 2), t.Record.car.chassis
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = city.dealer.HoseSocket, finish
			beam.Width0, beam.Width1, beam.CurveSize0, beam.CurveSize1, beam.Segments =
				0.16, 0.16, 3, -2, 14
			beam.Color, beam.Parent = ColorSequence.new(Color3.fromRGB(30, 45, 60)), hose
			hose.Destroying:Once(function()
				finish:Destroy()
			end)
			session.refuel = {
				Id = Http:GenerateGUID(false),
				Quote = quote,
				Start = clock(),
				Duration = 1.5 + quote.Amount / 8000,
				Hose = hose,
				Car = t.Record,
			}
			pumpUser = player.UserId
			return L10n.source("Text.30dec991f915")
		end
		return nil
	end
	function api.tick(player: Player, session: any, _dt: number)
		local now = clock()
		local test = session.testDrive
		if test then
			local record = vehicles.get(player, "TestDrive")
			local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if
				not record
				or not human
				or human.Health <= 0
				or now >= test.End
				or not Rules.inside(record.car.chassis.Position, Config.TestMin, Config.TestMax)
			then
				endTest(player, session, true)
				notify(player, L10n.source("Text.0038e19a0c64"))
			else
				if (record.car.chassis.Position - Config.Circuit[test.Index]).Magnitude < 16 then
					if test.Index == #Config.Circuit then
						test.Laps = (test.Laps or 0) + 1
					end
					test.Index = test.Index % #Config.Circuit + 1
					notify(player)
				end
			end
		end
		for _, t in tracks[player.UserId] or {} do
			local record = vehicles.get(player, "Personal", t.Id)
			if record == t.Record and record.car.model.Parent then
				local position = record.car.chassis.Position
				local dt = now - t.At
				local distance = (position - t.Last).Magnitude
				local driver = record.car.seat.Occupant
				if
					not session.refuel
					and driver
					and driver.Parent == player.Character
					and dt > 0
					and dt <= 1
					and distance > 0.1
					and distance < 110 * dt + 2
					and t.Fuel > 0
				then
					local amount = t.Fraction
						+ distance * 0.28 * Catalog.get(t.Id).LitresPer100Km / 100
					local whole = math.min(t.Fuel, math.floor(amount))
					t.Fraction = amount - math.floor(amount)
					t.Fuel -= whole
					t.Burned += whole
					if whole > 0 then
						if t.Fuel == 0 then
							t.FlushAt = math.min(t.FlushAt, now)
						end
						setFuel(t)
					end
				end
				t.Last, t.At = position, now
			end
			if not t.Busy and t.Burned > t.Confirmed and now >= t.FlushAt then
				t.FlushAt = now + 30
				task.spawn(function()
					flushOne(player, t)
				end)
			end
		end
		local t = currentTrack(player)
		local f = session.refuel
		if f then
			if not f.Finalized then
				local ready = fuelReady(player)
				if not ready then
					clearHose(session)
					notify(player, L10n.source("Text.a33fa097ab6c"))
					return
				end
			end
			if
				now - f.Start >= f.Duration
				and not f.Paying
				and not session.busy
				and now >= (f.RetryAt or 0)
			then
				f.Finalized, f.Paying = true, true
				task.spawn(function()
					local ok, reason = profiles:apply(
						player.UserId,
						"refuel:" .. f.Id,
						function(data)
							return Rules.refuel(data, f.Quote)
						end
					)
					f.Paying = false
					f.RetryAt = clock() + 2
					if ok then
						local data = profiles:get(player.UserId)
						if t and data then
							t.Fuel = data.Garage.Cars[t.Id].Fuel
							setFuel(t)
						end
						clearHose(session)
						notify(
							player,
							if f.Quote.Coupon
								then L10n.source("Text.893aff3508b6")
								else L10n.source("Text.b8802bd44447")
						)
					elseif reason ~= "ProfileBusy" and not f.Warned then
						f.Warned = true
						notify(player, L10n.source("Text.dff65ef4d7d4"))
					end
				end)
			end
			if now >= (f.ViewAt or 0) then
				f.ViewAt = now + 0.5
				notify(player)
			end
		end
	end
	function api.canDrive(_player: Player, kind: string, session: any): boolean?
		if kind == "TestDrive" then
			return session.testDrive ~= nil and clock() < session.testDrive.End
		end
		if kind == "Personal" and session.refuel then
			return false
		end
		return nil
	end
	function api.cleanup(player: Player, session: any)
		endTest(player, session, false)
		clearHose(session)
		local untilAt = os.clock() + 8
		local function busy(): boolean
			for _, t in tracks[player.UserId] or {} do
				if t.Busy then
					return true
				end
			end
			return false
		end
		while busy() and os.clock() < untilAt do
			task.wait(0.05)
		end
		repeat
			local ok, reason = flush(player)
			if ok or reason ~= "ProfileBusy" or not profiles:get(player.UserId) then
				break
			end
			task.wait(0.15)
		until os.clock() >= untilAt
		tracks[player.UserId] = nil
	end
	if city.dealer then
		for id, prompt in city.dealer.Prompts do
			prompt.Triggered:Connect(function(player)
				context.handle(player, "InspectCar", id)
			end)
		end
		if city.dealer.FuelPrompt then
			city.dealer.FuelPrompt.Triggered:Connect(function(player)
				context.handle(player, "OpenFuel", nil)
			end)
		end
	end
	return api
end
return Service
