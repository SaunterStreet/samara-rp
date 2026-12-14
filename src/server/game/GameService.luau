--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Config = require(script.Parent.GameConfig)
local CourierAccess = require(script.Parent.CourierAccess)
local Stairwell = require(ReplicatedStorage.Shared.world.Stairwell)
local ProfileStore = require(script.Parent.Parent.data.ProfileStore)
local MemoryAdapter = require(script.Parent.Parent.data.MemoryAdapter)
local DataStoreAdapter = require(script.Parent.Parent.data.DataStoreAdapter)
local Vehicles = require(script.Parent.Parent.vehicle.VehicleService)
local Progression = require(script.Parent.Progression)
local Career = require(script.Parent.CareerRules)
local ActivityXP = require(script.Parent.ActivityXP)
local Gate = require(script.Parent.OperationGate)
local FactoryActivity = require(script.Parent.FactoryActivity)
local ActivityRules = require(script.Parent.ActivityRules)
local Civic = require(script.Parent.CivicProgression)
local QuestService = require(script.Parent.QuestService)
local CourierGoal = require(script.Parent.CourierQuest)
local story: any
local civicExperience: any
local daily: any
local postGift: any
local Postcards = require(script.Parent.PostcardRules)
local Today = require(script.Parent.TodayRules)
local CityExploration = require(script.Parent.CityExplorationService)
local Catalog = require(script.Parent.VehicleCatalog)
local DealerService = require(script.Parent.DealerService)
local Occupations = require(script.Parent.OccupationService)
local TaxiTrips = require(script.Parent.TaxiTripService)
local TaxiSettlement = require(script.Parent.TaxiSettlement)
local TaxiLoginRecovery = require(script.Parent.TaxiLoginRecovery)
local TransportWork = require(script.Parent.TransportWorkService)
local NPCTransit = require(script.Parent.NPCTransitService)
local TransitPassengers = require(script.Parent.TransitPassengerService)
local occupations: any
local taxi: any
local taxiSettlement: any
local timedRides: any
local fallbackTaxi: any
local social: any
local transport: any
local publicFleet: any
local passengers: any
local roadOrder: any
local personalTransport: any
local dealer: any
local progression: any
local exploration: any
local DevAccess = require(script.Parent.DevAccess)
local Service = {}
local sessions: { [Player]: any } = {}
local weekly: any
local profiles: any
local city: any
local stateRemote: RemoteEvent
local actionRemote: RemoteEvent
local shuttingDown = false

local messages = {
	RewardSeen = L10n.source("Text.b223f119d156"),
	AlreadyRewarded = L10n.source("Text.fd5d8731fa13"),
	QuestNotCompleted = L10n.source("Text.19ca56801b20"),
	PassengerBoarded = L10n.source("Text.f12707b8606c"),
	VehicleUnavailable = L10n.source("Text.4e61bae0bbec"),
	OccupantsMustExit = L10n.source("Text.3cc90f9f027d"),
	PassengerUnavailable = L10n.source("Text.56709ad3c22e"),
	PassengerTooFar = L10n.source("Text.aaa4ed57ae0c"),
	StopAndOpenDoors = L10n.source("Text.8d1302bea339"),
	ScheduledVehicleNotStopped = L10n.source("Text.32f8aedf0b34"),
	ServiceFleetFull = L10n.source("Text.b6994bae1a6f"),
	Ready = L10n.source("Text.80739340bd06"),
	JobStarted = L10n.source("Text.e6e5499e9502"),
	OrderTaken = L10n.source("Text.228b4ad99db7"),
	Delivered = L10n.source("Text.1352051fdbfb") .. Config.Salary .. L10n.source(
		"Text.731909b01ff4"
	),
	Cancelled = L10n.source("Text.b6f74ddc213b"),
	Bought = L10n.source("Text.92a28afb29da"),
	Spawned = L10n.source("Text.bbca85a6b885"),
	Removed = L10n.source("Text.6fe8bddc4dd3"),
	AlreadyRemoved = L10n.source("Text.f87b6d0a6f2b"),
	AlreadyOwned = L10n.source("Text.491b18dcb540"),
	-- One message for every purchase (car, fuel, phone): name what to do, not one car price.
	NotEnoughMoney = L10n.source("PX.NotEnoughMoney"),
	Unavailable = L10n.source("PX.Unavailable"),
	TooFar = L10n.source("Text.d01485d5f0f0"),
	NotHired = L10n.source("Text.97d52ad7dd9c"),
	ActiveOrder = L10n.source("Text.7e9cc7f1ca10"),
	NoOrder = L10n.source("Text.8ffcfeb3516c"),
	NeedVehicle = L10n.source("Text.976d93153f34"),
	NotArrived = L10n.source("Text.25a11fced816"),
	GoUpstairs = L10n.source("PX.GoUpstairs"),
	WrongDoor = L10n.source("PX.WrongDoor"),
	NobodyHome = L10n.source("PX.NobodyHome"),
	WrongOrder = L10n.source("Text.9fe24cf68f7e"),
	AlreadySpawned = L10n.source("Text.05c4ffa079cd"),
	ParkingFull = L10n.source("Text.121ec447b2ba"),
	ExitVehicleFirst = L10n.source("Text.aa7480b3012b"),
	ProfileBusy = L10n.source("Text.458a0e143788"),
	OutcomeUnknown = L10n.source("Text.a933a2dcf3a6"),
	SessionLost = L10n.source("Text.e3deecb415ca"),
	SessionLocked = L10n.source("Text.87f77fa44e81"),
	SessionExists = L10n.source("Text.7aff43dd4e67"),
	NotOwned = L10n.source("Text.a6d5d9ad5188"),
	InvalidRequest = L10n.source("Text.9bef9ca593d3"),
	RouteUnavailable = L10n.source("Text.1ae27469e54b"),
	DisconnectedRoadAccess = L10n.source("Text.1ae27469e54b"),
	WorkRouteUnavailable = L10n.source("Text.9926573eb072"),
	DailyTipLimit = L10n.source("Text.c7ad27ebb706"),
	TipInsufficientFunds = L10n.source("Text.1a092afa5995"),
	InvalidTip = L10n.source("Text.7c576a643348"),
	NoCompletedRide = L10n.source("Text.a949ad98d838"),
	SocialSettlementPending = L10n.source("Text.345a826d6d35"),
	FinishCurrentRide = L10n.source("Text.7207c6a7d117"),
	InvalidProfile = L10n.source("Text.aec90603f99d"),
	StorageUnavailable = L10n.source("Text.c0c4f63c7d8c"),
	StudioApiDisabled = L10n.source("Text.884dcd235dfa"),
	JobEnded = L10n.source("Text.ae6687744f57"),
	WorkReplaced = L10n.source("Text.fdfe739ff542"),
}

local function near(player: Player, position: Vector3, radius: number): boolean
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local human = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return typeof(position) == "Vector3"
		and root ~= nil
		and root:IsA("BasePart")
		and human ~= nil
		and human.Health > 0
		and (root.Position - position).Magnitude <= radius
end

function Service.state(player: Player): any
	local session = sessions[player]
	local data = profiles:get(player.UserId)
	local order = if session then session.order else nil
	local selected = Catalog.get((session and session.previewCar) or (data and data.SelectedCar))
		or Catalog.get(Config.CarId)
	local snapshot: any = {
		ProfileRevision = data and data.DevReplacements and data.DevReplacements.Revision or 0,
		Ready = data ~= nil,
		AudioMix = data and data.AudioMix,
		Language = data and (data.Language or "auto"),
		LanguageRevision = session and session.languageRevision or 0,
		StorageMode = profiles.mode,
		Balance = if data then data.Balance else nil,
		Salary = Career.quote(
			if data then data.Career.XP else 0,
			"Courier",
			0,
			data and data.Career.Operations
		),
		PayText = Career.payText(
			if data then data.Career.XP else 0,
			"Courier",
			data and data.Career.Operations
		),
		SortingSalary = Career.quote(
			if data then data.Career.XP else 0,
			"FactorySort",
			0,
			data and data.Career.Operations
		),
		PackingSalary = Career.quote(
			if data then data.Career.XP else 0,
			"FactoryPack",
			0,
			data and data.Career.Operations
		),
		Owned = if data then data.Owned[selected.Id] == true else false,
		Car = { Id = selected.Id, Name = selected.Name, Price = selected.Price },
		Catalog = Catalog.snapshot(if data then data.Owned else {}),
		Job = session ~= nil and session.job,
		Order = if order
			then {
				Id = order.id,
				Address = order.address.Id,
				Title = order.address.Title,
				Target = order.address.Position,
				Via = CourierAccess.via(order.address.Id),
				Apartment = if order.apartment then order.apartment.number else nil,
				Floor = if order.apartment then order.apartment.level + 1 else nil,
				Salary = Career.quote(
					if data then data.Career.XP else 0,
					"Courier",
					0,
					data and data.Career.Operations
				),
			}
			else nil,
		Depot = if session and session.job
			then CourierAccess.pickup(city)
			else city.locations.Depot,
		Dealer = city.locations.Dealer,
		Garage = city.locations.Garage,
		WorkSpawned = Vehicles.get(player, "Work") ~= nil,
		PersonalSpawned = Vehicles.get(player, "Personal") ~= nil,
		FactoryJob = session ~= nil and session.factoryJob == true,
		CourierReturn = if session and session.courierReturn
			then { Target = CourierAccess.pickup(city), Pending = true }
			else nil,
	}
	if daily then
		snapshot.DailyQuests = daily.snapshot(data)
		if Today.unlocked(data) and snapshot.DailyQuests then
			snapshot.PostGift =
				require(script.Parent.PostGiftRules).status(data.PostGift, os.time())
			snapshot.PostGiftDoor = city.entryFor and city.entryFor("PostOffice", player)
			snapshot.Postcards = Postcards.snapshot(data.Postcards)
			snapshot.DailyQuests.Revision ..= ":" .. snapshot.Postcards.Count .. ":" .. snapshot.PostGift.NextAt .. ":" .. tostring(
				snapshot.PostGift.Ready
			)
		end
	end
	if session and progression then
		for key, value in progression.snapshot(session, data) do
			snapshot[key] = value
		end
	end
	if session and occupations then
		for key, value in occupations.snapshot(session, data) do
			snapshot[key] = value
		end
		snapshot.OccupationTargets = {}
		for kind, stations in city.occupations or {} do
			snapshot.OccupationTargets[kind] = stations.Hub
		end
	end
	if data then
		Civic.reconcile(data)
		for key, value in Civic.snapshot(data, city, player.UserId) do
			snapshot[key] = value
		end
	end
	if session and taxi then
		for key, value in taxi.snapshot(session, data) do
			snapshot[key] = value
		end
		if fallbackTaxi then
			snapshot.Taxi.Trip = fallbackTaxi.snapshot(session) or snapshot.Taxi.Trip
		end
		snapshot.TaxiHub = city.taxi and city.taxi.Hub
		local recovery = session.taxiRecovery
		snapshot.TaxiRecovery = {
			IndexKnown = recovery ~= nil and recovery.IndexKnown == true,
			Pending = recovery == nil or recovery.Pending == true,
			RetryExhausted = recovery ~= nil and recovery.RetryExhausted == true,
		}
	end
	if session and transport then
		for key, value in transport.snapshot(session, data) do
			snapshot[key] = value
		end
		snapshot.TransportTargets = {}
		for kind, definition in city.transportWork or {} do
			snapshot.TransportTargets[kind] = definition.Hub
		end
		local work = session.transportWork
		local vehicle = work and Vehicles.get(player, work.kind)
		snapshot.TransportVehiclePosition = vehicle and vehicle.car.chassis.Position
	end
	if session and passengers then
		for key, value in passengers.snapshot(session, data) do
			snapshot[key] = value
		end
	end
	if session and exploration then
		for key, value in exploration.snapshot(session, data) do
			snapshot[key] = value
		end
	end
	if snapshot.Quest and snapshot.Quest.Id == "FirstJob" then
		local active = snapshot.Order or snapshot.FactoryTask
		if active then
			snapshot.Quest.Target = active.Target
			snapshot.Quest.Text = if snapshot.Order
				then L10n.source("Text.ee784b5c3654")
				else L10n.source("Text.e1cdeb2249ab")
		end
	end
	if data and session and civicExperience then
		for key, value in civicExperience.snapshot(player, session, data) do
			snapshot[key] = value
		end
		if snapshot.Quest and snapshot.Quest.Id == "Bank" and snapshot.CivicFlow.Ticket then
			snapshot.Quest.Target = snapshot.CivicFlow.BankOperator
		end
	end
	if dealer and session and data then
		local extra = dealer.snapshot(player, session, data)
		for key, value in extra do
			snapshot[key] = value
		end
		for _, reward in extra.CarRewards do
			table.insert(snapshot.QuestRewards, reward)
		end
		snapshot.ResidentPending = snapshot.ResidentPending and snapshot.Quest.PrimaryComplete
	end
	if data and session then
		CourierGoal.present(data, session, snapshot, city)
	end
	if data and personalTransport then
		for k, v in personalTransport.snapshot(player, session, data) do
			snapshot[k] = v
		end
	end
	if city.destinationFor then
		local function route(room: string, pos: Vector3?): Vector3?
			return city.destinationFor(player, room, pos)
		end
		snapshot.Passport = route("Station", snapshot.Passport)
		snapshot.Bank = route("Bank", snapshot.Bank)
		snapshot.PhoneShop = route("PhoneShop", snapshot.PhoneShop)
		if snapshot.CivicFlow then
			snapshot.CivicFlow.BankOperator = route("Bank", snapshot.CivicFlow.BankOperator)
		end
		-- Courier hiring and pickup are outdoors at the Dudo window now: only a target that
		-- really lies inside a room (far below the city) is led through that room's door.
		local depot = if session and session.job
			then CourierAccess.pickup(city)
			else city.locations.Depot
		snapshot.Depot = if depot and depot.Y < -150 then route("Pizzeria", depot) else depot
		snapshot.Factory = route("Workshop", city.locations.Factory)
		if city.manual then
			snapshot.School = route("DrivingSchool", city.locations.School)
			snapshot.Dealer = route("Dealer", city.locations.Dealer)
			for kind, room in { postal = "PostOffice", mechanic = "Mechanic" } do
				local group = city.occupations[kind]
				if group and snapshot.OccupationTargets then
					snapshot.OccupationTargets[kind] = route(room, group.Hub)
					local taskInfo = snapshot.OccupationTask
					if taskInfo and taskInfo.Kind == kind then
						-- Mailboxes remain outdoors; only workstations lead to the door.
						for _, station in group do
							if typeof(station) == "Vector3" and station == taskInfo.Target then
								taskInfo.Target = route(room, station)
								break
							end
						end
					end
				end
			end
		end
		if snapshot.CourierReturn then
			snapshot.CourierReturn.Target = snapshot.Depot
		end
		if snapshot.Quest then
			local rooms =
				{ Passport = "Station", Bank = "Bank", FirstJob = "Pizzeria", Phone = "PhoneShop" }
			if city.manual then
				rooms.LicenseB, rooms.Bought = "DrivingSchool", "Dealer"
			end
			-- A courier between orders is sent to the pickup counter inside the pizzeria:
			-- lead to its door instead of showing kilometres to the hidden room.
			local betweenOrders = snapshot.Quest.Id == "Shift"
				and session
				and session.job
				and not snapshot.Order
			local id = if snapshot.Quest.Id == "FirstJob" and snapshot.FactoryTask
				then "Workshop"
				elseif betweenOrders then "Pizzeria"
				else rooms[snapshot.Quest.Id]
			snapshot.Quest.WaypointRoom = player:GetAttribute("InteriorId")
			if
				id
				and snapshot.Quest.Target
				and snapshot.Quest.Target.Y < -150
				and not (snapshot.Quest.Id == "FirstJob" and snapshot.Order)
			then
				snapshot.Quest.Target = route(id, snapshot.Quest.Target)
			end
		end
		if snapshot.Tutorial and snapshot.Tutorial.Target then
			local rooms = { Depot = "Pizzeria", Factory = "Workshop" }
			if city.manual then
				rooms.Dealer, rooms.School = "Dealer", "DrivingSchool"
			end
			for action, id in rooms do
				if snapshot.Tutorial.Target == city.locations[action] then
					snapshot.Tutorial.Target = route(id, city.locations[action])
					break
				end
			end
		end
	end
	snapshot.RoadOrder = roadOrder and roadOrder.snapshot(player, data)
	snapshot.TransportTip = social and social.snapshot(data)
	return snapshot
end

local SnapshotText = require(ReplicatedStorage.Shared.localization.SnapshotText)
local function publish(player: Player, message: string?, panel: string?, transitRefresh: boolean?)
	if not player.Parent then
		return
	end
	local snapshot = Service.state(player)
	local session = sessions[player]
	if session and snapshot.Ready then
		if postGift then
			postGift.sync(player)
		end
		local count = if snapshot.Postcards then snapshot.Postcards.Count else -1
		if count ~= session.postcardCount or player.Character ~= session.postcardCharacter then
			session.postcardCount, session.postcardCharacter = count, player.Character
			require(script.Parent.PostcardRewards).sync(player, profiles:get(player.UserId))
		end
	end
	local apartment = session and session.order and session.order.apartment
	player:SetAttribute(
		"DeliveryApartment",
		if apartment
			then string.format(
				"%s:%d:%d:%d",
				apartment.porch,
				apartment.level,
				apartment.slot,
				apartment.number
			)
			else nil
	)
	if
		apartment
		and snapshot.Order
		and player:GetAttribute("InteriorId") == Stairwell.RoomId
		and player:GetAttribute("StairwellPorch") == apartment.porch
		and city.flatDoor
	then
		snapshot.Order.Target = city.flatDoor(apartment.level, apartment.slot)
			or snapshot.Order.Target
	end
	snapshot.NoticeCode = if message and messages[message] then message else nil
	snapshot.Notice = if message then messages[message] or message else nil
	snapshot.Panel = panel
	snapshot.TransitRefresh = transitRefresh == true
	stateRemote:FireClient(player, SnapshotText.pack(snapshot))
end

local function settleReturn(player: Player, session: any): (boolean, string)
	local leg = session.courierReturn
	if not leg then
		return true, "NoReturn"
	end
	local record = Vehicles.get(player, "Work")
	local curb = CourierAccess.curb(city, player)
	if record and record.lastReset ~= leg.resetVersion then
		session.courierReturn = nil -- recovery cancels the unfinished leg; never pays the teleport
		return true, "ReturnCancelledAfterRecovery"
	end
	if
		not record
		or not near(player, CourierAccess.pickup(city), 16)
		or not curb
		or (record.car.chassis.Position - curb).Magnitude > 65
		or leg.traveled < leg.requiredTravel
	then
		return false, L10n.source("Text.e73f09abc026")
	end
	session.lastReturnPay = 0
	session.courierReturn = nil
	return true, "ReturnCompleted"
end

local function finish(player: Player, orderId: any): string
	local session = sessions[player]
	local order = session.order
	if not order then
		return "NoOrder"
	end
	if type(orderId) ~= "string" or orderId ~= order.id then
		return "WrongOrder"
	end
	local vehicle = Vehicles.get(player, "Work")
	local humanoid = if player.Character
		then player.Character:FindFirstChildOfClass("Humanoid")
		else nil
	local door = order.address.Position
	local vehicleDistance = CourierAccess.vehicleDistance(
		order.address.Id,
		door.X,
		door.Y,
		door.Z,
		Config.VehicleDeliveryDistance
	)
	if order.apartment and session.atFlat ~= order.id then
		return "GoUpstairs"
	end
	if
		not vehicle
		or not humanoid
		or humanoid.SeatPart
		or (if order.apartment
			then session.atFlat ~= order.id
				or player:GetAttribute("InteriorId") ~= Stairwell.RoomId
				or player:GetAttribute("StairwellPorch") ~= order.apartment.porch
			else not near(player, order.address.Position, Config.DeliveryDistance))
		or (vehicle.car.chassis.Position - door).Magnitude > vehicleDistance
		or order.traveled < order.requiredTravel
	then
		return "NotArrived"
	end
	if not Gate.ready(order.economy, os.clock(), player.UserId) then
		return "NotArrived"
	end
	local ok, reason = profiles:apply(player.UserId, "delivery:" .. order.id, function(data)
		session.lastPay = Career.applyOperation(data, "Courier")
		Civic.event(data, "Delivered")
		return true, "Delivered"
	end)
	if ok then
		progression.event(session, "Delivered")
		session.courierReturn = {
			id = order.id,
			activeSeconds = 0,
			traveled = 0,
			lastPosition = vehicle.car.chassis.Position,
			requiredTravel = (vehicle.car.chassis.Position - order.curb).Magnitude * 0.65,
			resetVersion = vehicle.lastReset,
		}
		session.order = nil -- only after confirmed commit/replay; unknown result stays frozen and cannot double-pay
		return L10n.source("Text.4f2771edb239")
			.. tostring(session.lastPay or 0)
			.. L10n.source("Text.8d34ff91d760")
	end
	return reason
end

function Service.handle(player: Player, action: any, payload: any): string
	local session = sessions[player]
	if not session or type(action) ~= "string" or #action > 40 then
		return "InvalidRequest"
	end
	-- Saving personal volume must remain available during any activity or sanction.
	if action == "SaveLanguage" then
		local now = os.clock()
		if now < (session.nextLanguageAt or 0) then
			return "RateLimited"
		end
		session.nextLanguageAt = now + 0.20
		if not profiles:setLanguage(player.UserId, payload) then
			return "InvalidRequest"
		end
		session.languageRevision = (session.languageRevision or 0) + 1
		local data = profiles:get(player.UserId)
		actionRemote:FireClient(
			player,
			"LanguageSaved",
			payload,
			session.languageRevision,
			if data and data.DevReplacements then data.DevReplacements.Revision else 0
		)
		return "Saved"
	end
	if action == "SaveAudioMix" then
		local at = os.clock()
		if at < (session.nextMixAt or 0) then
			return "RateLimited"
		end
		session.nextMixAt = at + 0.15
		if not profiles:setAudioMix(player.UserId, payload) then
			return "InvalidRequest"
		end
		actionRemote:FireClient(player, "AudioMixSaved", payload)
		return "Saved"
	end
	local now = os.clock()
	session.tokens = math.min(
		Config.RequestBurst,
		session.tokens + (now - session.tokenTime) * Config.RequestRate
	)
	session.tokenTime = now
	if session.tokens < 1 then
		return "RateLimited"
	end
	session.tokens -= 1
	if action == "Ready" then
		publish(player)
		return "Ready"
	end
	if session.busy or not profiles:get(player.UserId) then
		publish(player, "ProfileBusy")
		return "ProfileBusy"
	end
	if roadOrder then
		local done, result = roadOrder.handle(player, action, payload, profiles:get(player.UserId))
		if done then
			return result or "Handled"
		end
	end
	if TaxiLoginRecovery.blocks(session.taxiRecovery, action) then
		local message = if session.taxiRecovery and session.taxiRecovery.RetryExhausted
			then L10n.source("Text.f5a8c9465c51")
			else L10n.source("Text.fc1a9275f4d5")
		publish(player, message)
		return "TaxiRecoveryPending"
	end
	if city.manual then
		local feature =
			require(script.Parent.Parent.world.HandBuiltActions).feature(action, payload)
		if feature and not city.features[feature] then
			local message = require(ReplicatedStorage.Shared.localization.MarkerLabels).Unavailable
			publish(player, message)
			return "Unavailable"
		end
	end
	if action == "OpenTransit" then
		session.transitVehicle = nil
		publish(player, nil, "Transit")
		return "Opened"
	end
	if action == "TransitRefresh" then
		publish(player, nil, nil, true)
		return "Refreshed"
	end
	if
		action == "OpenDepot"
		or action == "OpenDealer"
		or action == "OpenGarage"
		or action == "OpenFactory"
		or action == "OpenSchool"
		or action == "OpenPassport"
		or action == "OpenBank"
		or action == "OpenPhoneShop"
		or action == "OpenTaxi"
	then
		local point = string.sub(action, 5)
		if
			not near(player, city.locations[point], 16)
			and not (point == "Depot" and near(player, CourierAccess.pickup(city), 16))
			and not (point == "Taxi" and session.taxiShift == true)
		then
			return "TooFar"
		end
		if point == "Garage" then
			session.previewCar = nil
		end
		if civicExperience then
			civicExperience.open(player, session, point)
		end
		progression.event(session, action)
		publish(player, nil, point)
		return "Opened"
	end
	local payloadLimit = if action == "CivicPassportSubmit"
		then 512
		elseif action == "CivicBankSign" then 4096
		elseif action == "JobStep" or action == "TransportAct" then 320
		else 80
	if payload ~= nil and (type(payload) ~= "string" or #payload > payloadLimit) then
		return "InvalidRequest"
	end
	if
		(session.testDrive or session.refuel)
		and (
			ActivityRules.blocksPractice({ phase = "Practice" }, action)
			or action == "TheoryStart"
			or action == "PracticeStart"
		)
	then
		return L10n.source("Text.74abefab88b7")
	end
	if ActivityRules.blocksPractice(session.exam, action) then
		publish(player, L10n.source("Text.3a8505af44a1"), "School")
		return "PracticeActive"
	end
	session.busy = true
	local beforeActivity = ActivityXP.key(session)
	local doorControl = city.manual
		and action == "TransportAct"
		and transport.isScheduled(session.transportJob)
	local success, result = pcall(function(): string
		if daily then
			local dailyResult = daily.handle(player, action, payload)
			if dailyResult then
				return dailyResult
			end
		end
		local civicAction = civicExperience.handle(player, session, action, payload)
		if civicAction then
			return civicAction
		end
		if session.arrivalActive then
			return L10n.source("Text.a7002110d8bb")
		end
		local passengerResult = passengers.handle(player, session, action, payload)
		if passengerResult then
			return passengerResult
		end
		local transportResult = transport.handle(player, session, action, payload)
		if transportResult then
			return transportResult
		end
		local occupationResult = if action == "JobStart" and payload == nil
			then nil
			else occupations.handle(player, session, action, payload)
		if occupationResult then
			return occupationResult
		end
		local socialResult = social.handle(player, session, action, payload)
		if socialResult then
			return socialResult
		end
		local fallbackResult = fallbackTaxi.handle(player, session, action, payload)
		if fallbackResult then
			return fallbackResult
		end
		local taxiResult = taxi.handle(player, session, action, payload)
		if taxiResult then
			return taxiResult
		end
		if action == "PhoneTaxi" then
			if not profiles:get(player.UserId).Civic.Phone then
				return L10n.source("Text.06a07a179543")
			end
			publish(player, nil, "Taxi")
			return L10n.source("Text.50b02e2caa6c")
		end
		if action == "OpenImpound" and city.manual then
			if not near(player, city.locations.Impound, 16) then
				return "TooFar"
			end
			local reason = personalTransport.handle(player, session, "OpenMyTransport", nil)
			if profiles:get(player.UserId).Civic.Phone then
				publish(player, nil, "MyTransport")
			end
			return reason or "Unavailable"
		end
		if action == "OpenOccupations" then
			publish(player, nil, "Occupations")
			return L10n.source("Text.4e464b43dc03")
		end
		if action == "OpenTransportWork" then
			publish(player, nil, "TransportWork")
			return L10n.source("Text.b113e0d6d065")
		end
		local personalResult = personalTransport.handle(player, session, action, payload)
		if personalResult then
			return personalResult
		end
		local dealerResult = dealer.handle(player, session, action, payload)
		if dealerResult then
			return dealerResult
		end

		local questResult = story.handle(player, action, payload)
		if questResult then
			return questResult
		end
		local civicResult = Civic.handle(player, action, city, profiles, near, payload)
		if civicResult then
			return civicResult
		end
		local handled = progression.handle(player, session, action, payload)
		if handled then
			return handled
		end
		if action == "JobStart" then
			if
				session.factoryJob
				or session.occupation
				or session.transportJob
				or session.taxiRequestId
				or session.transitRide
			then
				return L10n.source("Text.2097f0bcc8e9")
			end
			if not near(player, city.locations.Depot, 16) then
				return "TooFar"
			end
			if session.job then
				return "JobStarted"
			end
			local ok, reason = Vehicles.spawn(player, "Work")
			if not ok then
				return reason
			end
			session.job = true
			progression.event(session, "JobStart")
			return "JobStarted"
		elseif action == "TakeOrder" then
			if not session.job or #city.deliveries == 0 then
				return "NotHired"
			end
			if session.order then
				return "ActiveOrder"
			end
			if not near(player, CourierAccess.pickup(city), 16) then
				return "TooFar"
			end
			local vehicle = Vehicles.get(player, "Work")
			local curb = CourierAccess.curb(city, player)
			if not vehicle or not curb or (vehicle.car.chassis.Position - curb).Magnitude > 65 then
				return "NeedVehicle"
			end
			local returned, returnReason = settleReturn(player, session)
			if not returned then
				return returnReason
			end
			session.counter += 1
			local profile = profiles:get(player.UserId)
			local address = CourierAccess.forOrder(
				city,
				vehicle.car.chassis.Position,
				session.counter + math.abs(player.UserId),
				if profile then profile.Career.Operations.Courier or 0 else nil
			)
			session.order = {
				id = HttpService:GenerateGUID(false),
				address = address,
				curb = curb,
				started = os.clock(),
				traveled = 0,
				activeSeconds = 0,
				lastPosition = vehicle.car.chassis.Position,
				requiredTravel = (address.Position - curb).Magnitude * 0.65,
			}
			-- Porches with a stairwell take the parcel up to a numbered flat door.
			local porch = string.match(tostring(address.Id), "(Porch%d+)$")
			local floors = if porch and city.stairwellFloors
				then city.stairwellFloors(porch)
				else nil
			if porch and floors then
				local level, slot =
					Stairwell.pick(session.counter + math.abs(player.UserId), floors)
				session.order.apartment = {
					porch = porch,
					level = level,
					slot = slot,
					number = Stairwell.number(porch, floors, level, slot) or 1,
				}
			end
			session.order.economy = Gate.begin("Courier", curb, os.clock())
			Gate.addRoute(session.order.economy, (address.Position - curb).Magnitude)
			return "OrderTaken"
		elseif action == "Deliver" then
			return finish(player, payload)
		elseif action == "CancelOrder" then
			session.order = nil
			return "Cancelled"
		elseif action == "JobQuit" then
			if
				not near(player, city.locations.Depot, 16)
				and not near(player, CourierAccess.pickup(city), 16)
			then
				return "TooFar"
			end
			local returned, returnReason = settleReturn(player, session)
			if not returned then
				return returnReason
			end
			local ok, reason = Vehicles.remove(player, "Work")
			if not ok then
				return reason
			end
			session.order, session.job = nil, false
			return "JobEnded"
		elseif action == "WorkVehicle" then
			if not session.job then
				return "NotHired"
			end
			if
				not near(player, city.locations.Depot, 16)
				and not near(player, CourierAccess.pickup(city), 16)
			then
				return "TooFar"
			end
			local removed, removalReason = Vehicles.remove(player, "Work")
			if not removed then
				return removalReason
			end
			local hadOrder = session.order ~= nil
			session.order, session.courierReturn = nil, nil -- replacement cancels unfinished legs without payment
			local _, reason = Vehicles.spawn(player, "Work")
			return if reason == "Spawned" and hadOrder then "WorkReplaced" else reason
		end
		return "InvalidRequest"
	end)
	session.busy = false
	if success and beforeActivity ~= ActivityXP.key(session) then
		session.economyActionAt = os.clock()
	end
	if
		(result == "WrongOrder" or result == "WrongChoice")
		and os.clock() >= (session.economyWarnAt or 0)
	then
		session.economyWarnAt = os.clock() + 5
		warn(
			"[Economy] rejected user="
				.. player.UserId
				.. " action="
				.. action
				.. " reason="
				.. result
		)
	end
	if not success then
		warn("[Game] action failed: " .. tostring(result))
		result = "ProfileBusy"
	end
	publish(
		player,
		if result == "RewardSeen"
				or result == "PassportOfferSeen"
				or result == "ArrivalSeen"
				or result == "PassportPhotoStage"
				or result == "BankCardReady"
				or action == "AckQuestReward" and result == "Replayed"
			then nil
			else result,
		if action == "TransportTip" or doorControl
			then nil
			elseif string.sub(action, 1, 9) == "Transport" then "TransportWork"
			else nil
	)
	return result
end

local function newSession(): any
	return {
		job = false,
		factoryJob = false,
		tutorial = 1,
		counter = 0,
		busy = false,
		tokens = Config.RequestBurst,
		tokenTime = os.clock(),
	}
end

function Service.start(district: any, testAdapter: any?)
	city = district
	require(script.Parent.InteriorService).start(city, function(player)
		if sessions[player] then
			publish(player, nil, nil)
		end
	end)
	Vehicles.setWorkParking(city.workParking)
	if testAdapter then
		assert(DevAccess.allowed(nil), "Storage injection requires dev access")
	end
	local adapter = testAdapter
		or (if RunService:IsStudio() then MemoryAdapter.new() else DataStoreAdapter.new())
	profiles = ProfileStore.new(adapter)
	weekly = require(script.Parent.WeeklyRankingService).new(profiles, adapter, nil, publish)
	require(script.Parent.HouseholdService).start(city, profiles, adapter, sessions, publish)
	roadOrder = require(script.Parent.RoadOrderService).new({
		profiles = profiles,
		vehicles = Vehicles,
		sessions = sessions,
		city = city,
		publish = publish,
		suspend = function(player: Player, id: string?)
			local session = sessions[player]
			if not session then
				return
			end
			local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if human and human.SeatPart then
				human.Sit = false
				task.wait()
			end
			if session.transportWork then
				transport.cleanup(player, session)
			end
			if session.taxiShift then
				taxi.cleanup(player, session)
			end
			if session.job then
				Vehicles.finish(player, "Work")
				session.job, session.order, session.courierReturn = false, nil, nil
			end
			if id then
				personalTransport.seize(player, session, id)
			end
		end,
	})
	daily = require(script.Parent.DailyQuestService).new({ profiles = profiles, publish = publish })
	require(script.Parent.DirectMessages).start()
	if city.manual then
		require(script.Parent.FactionService).start({
			city = city,
			profiles = profiles,
			sessions = sessions,
			vehicles = Vehicles,
			publish = publish,
		})
		require(script.Parent.BusinessService).start(city, profiles, adapter, publish)
		require(script.Parent.PhotoService).start(city, profiles)
		postGift = require(script.Parent.PostGiftService).new(profiles, publish)
		require(script.Parent.PostcardService).new({ profiles = profiles, publish = publish }, city)
		require(script.Parent.Parent.world.WeekendActivities).start(city, profiles, publish)
		require(script.Parent.Parent.world.WinterCity).start(city, profiles, publish)
	end
	city.homeVisit = function(owner: Player, guest: Player)
		local current = profiles:get(owner.UserId)
		if owner ~= guest and current and not (current.Today and current.Today.Hosted) then
			profiles:apply(owner.UserId, "today:host", function(candidate)
				require(script.Parent.TodayRules).host(candidate, math.floor(os.time() / 86400))
				return true, "HostedGuest"
			end)
		end
		daily.social(owner, guest, "HomeVisit")
		daily.social(guest, owner, "HomeVisit")
	end
	dealer = DealerService.new({
		city = city,
		profiles = profiles,
		near = near,
		notify = publish,
		handle = Service.handle,
	})
	personalTransport = require(script.Parent.PersonalTransportService).new({
		profiles = profiles,
		vehicles = Vehicles,
		dealer = dealer,
	})
	personalTransport.bindStations(sessions, publish)
	Vehicles.setPersonalIdleHandler(personalTransport.idle)
	exploration = CityExploration.new({ city = city, profiles = profiles, notify = publish })
	city.explorationTargets = exploration.targets()
	progression = Progression.new(city, profiles, near, publish)
	occupations =
		Occupations.new({ city = city, profiles = profiles, near = near, notify = publish })
	social = require(script.Parent.TransportSocialService).new(profiles, publish)
	taxiSettlement = TaxiSettlement.new({ journal = adapter, profiles = profiles })
	timedRides = require(script.Parent.TimedRideService).new(city, profiles, sessions)
	fallbackTaxi = if require(script.Parent.Parent.world.CityActivityConfig).DriverlessTaxi
		then require(script.Parent.NPCTaxiService).new({ profiles = profiles, notify = publish })
		else timedRides
	taxi = TaxiTrips.new({
		city = city,
		profiles = profiles,
		settlement = taxiSettlement,
		fallback = fallbackTaxi,
		social = social,
		vehicles = Vehicles,
		near = near,
		notify = publish,
		participantReady = function(player: Player, session: any): boolean
			return player.Parent ~= nil
				and sessions[player] == session
				and profiles:get(player.UserId) ~= nil
				and not TaxiLoginRecovery.blocks(session.taxiRecovery, "TaxiRequest")
		end,
	})
	transport = TransportWork.new({
		city = city,
		profiles = profiles,
		vehicles = Vehicles,
		near = near,
		notify = publish,
		canDepart = function(record)
			return not publicFleet or publicFleet.canDepart(record)
		end,
	})
	publicFleet = require(script.Parent.PlayerTransitFleet).new(
		NPCTransit.start(city),
		sessions,
		Vehicles,
		city.registry and city.registry.Transit and city.registry.Transit.Lines
	)
	passengers = TransitPassengers.new({
		city = city,
		profiles = profiles,
		fleet = publicFleet,
		social = social,
		near = near,
		notify = publish,
		sessionFor = function(player: Player)
			return sessions[player]
		end,
	})
	publicFleet.setHooks(passengers.hooks)
	Vehicles.setPermissionValidator(
		function(player, kind, catalogId)
			local data = profiles:get(player.UserId)
			local session = sessions[player]
			if not data or not session or session.profileChanging then
				return false
			end
			if require(script.Parent.RoadOrderRules).travelBlocked(data, os.time()) then
				return false
			end
			if city.manual and (kind == "Patrol" or kind == "Ambulance" or kind == "CivicCar") then
				return require(script.Parent.FactionService).canDrive(player, kind)
			end
			local dealerDrive = dealer.canDrive(player, kind, session)
			if dealerDrive ~= nil then
				return dealerDrive
			end
			if kind == "Personal" then
				local record = Vehicles.get(player, kind)
				local id = catalogId or (record and record.car.model:GetAttribute("CatalogId"))
				return (data.LicenseB or id == "moped")
					and id ~= nil
					and data.Owned[id] == true
					and not data.Garage.Cars[id].Impounded
					and not data.Garage.Cars[id].NeedsRecovery
			end
			if kind == "Work" then
				return session.job == true
			end
			if kind == "Taxi" then
				return taxi.canDrive(player, session)
			end
			if
				kind == "CarCourier"
				or kind == "Sanitation"
				or kind == "Bus"
				or kind == "Minibus"
				or kind == "Tram"
				or kind == "Trolley"
			then
				return transport.canDrive(player, session, kind)
			end
			return kind == "Training"
				and (data.LicenseB or (session.exam ~= nil and session.exam.phase == "Practice"))
		end,
		publish,
		function(player, kind)
			if kind ~= "CarCourier" or not profiles:get(player.UserId) then
				return false
			end
			local session = sessions[player]
			return session ~= nil and transport.canPark(player, session, kind)
		end
	)
	civicExperience = require(script.Parent.CivicService).new({
		profiles = profiles,
		city = city,
		sessions = sessions,
		publish = publish,
		handle = Service.handle,
	})
	if not city.manual then
		require(script.Parent.Parent.world.InteractionMarkers).prepare(city)
		city.arrival = require(ReplicatedStorage.Shared.world.DistrictMap).Spawn
	end
	story = QuestService.new(profiles, city, publish)
	stateRemote, actionRemote = Instance.new("RemoteEvent"), Instance.new("RemoteEvent")
	stateRemote.Name, stateRemote.Parent = "GameState", ReplicatedStorage
	actionRemote.Name, actionRemote.Parent = "GameAction", ReplicatedStorage
	actionRemote.OnServerEvent:Connect(function(player, action, payload)
		Service.handle(player, action, payload)
	end)
	for name, prompt in city.prompts do
		prompt.Triggered:Connect(function(player)
			Service.handle(
				player,
				"Open" .. (if name == "CourierLoading" then "Depot" else name),
				nil
			)
		end)
	end
	for _, prompt in city.jobPrompts or {} do
		prompt.Triggered:Connect(function(player)
			if near(player, prompt.Parent.Position, 12) then
				publish(player, nil, "Occupations")
			end
		end)
	end
	for _, prompt in city.transportPrompts or {} do
		prompt.Triggered:Connect(function(player)
			if near(player, prompt.Parent.Position, 12) then
				publish(player, nil, "TransportWork")
			end
		end)
	end
	for _, prompt in city.stationPrompts do
		prompt.Triggered:Connect(function(player)
			if near(player, prompt.Parent.Position, 10) then
				publish(player, nil, "Factory")
			end
		end)
	end
	for id, prompt in city.deliveryPrompts do
		prompt.Triggered:Connect(function(player)
			local session = sessions[player]
			if session and session.order and session.order.address.Id == id then
				if session.order.apartment then
					publish(player, "GoUpstairs")
				else
					Service.handle(player, "Deliver", session.order.id)
				end
			end
		end)
	end
	city.onApartmentDoor = function(player: Player, porch: string, level: number, slot: number)
		local session = sessions[player]
		local apartment = session and session.order and session.order.apartment
		if not apartment or apartment.porch ~= porch then
			publish(player, "NobodyHome")
		elseif apartment.level ~= level or apartment.slot ~= slot then
			publish(player, "WrongDoor")
		else
			-- Set server-side only for this call: the client cannot claim it stood at the door.
			local id = session.order.id
			session.atFlat = id
			Service.handle(player, "Deliver", id)
			session.atFlat = nil
		end
	end
	if DevAccess.canRegister() then
		require(script.Parent.DevTools).start({
			city = city,
			profiles = profiles,
			sessions = sessions,
			handle = Service.handle,
			refresh = function(player: Player)
				publish(player)
			end,
			beginProfileChange = function(player: Player, session: any): (boolean, string)
				if
					session.taxiTrip
					or session.taxiRequestId
					or session.transitRide
					or not session.taxiRecovery
					or not session.taxiRecovery.IndexKnown
					or session.taxiRecovery.Pending
				then
					return false, L10n.source("Text.9ab944d87460")
				end
				session.profileChanging, session.busy = true, true
				local deadline = os.clock() + 8
				while
					not profiles:isIdle(player.UserId)
					or session.storyBusy
					or (session.activityXP and session.activityXP.Busy)
				do
					if os.clock() >= deadline or not player.Parent then
						return false, L10n.source("Text.47e4b7e816d7")
					end
					task.wait(0.05)
				end
				personalTransport.cleanup(player)
				dealer.cleanup(player, session) -- persist fuel before taking the backup
				return true, "Ready"
			end,
			cancelProfileChange = function(player: Player, session: any)
				session.profileChanging, session.busy = false, false
				local data = profiles:get(player.UserId)
				local record = Vehicles.get(player, "Personal")
				if data and record then
					dealer.attach(player, record, data)
				end
			end,
			finishProfileChange = function(player: Player, session: any)
				TaxiLoginRecovery.stop(session.taxiRecovery)
				civicExperience.cleanup(player, session)
				exploration.cleanup(player, session)
				passengers.cleanup(player, session)
				transport.cleanup(player, session)
				timedRides.cleanup(player)
				fallbackTaxi.cleanup(player)
				taxi.cleanup(player, session)
				occupations.cleanup(player, session)
				for _, kind in
					{
						"Personal",
						"Work",
						"Training",
						"TestDrive",
						"Taxi",
						"CarCourier",
						"Sanitation",
						"Bus",
						"Minibus",
						"Tram",
						"Trolley",
					}
				do
					Vehicles.finish(player, kind)
				end
				if not player.Parent or sessions[player] ~= session then
					return
				end
				local fresh = newSession()
				fresh.busy, fresh.profileChanging = true, true
				fresh.taxiRecovery = { IndexKnown = true, Pending = false, Stopped = true }
				sessions[player] = fresh
				player:SetAttribute("RPName", nil)
				profiles:apply(player.UserId, "quests:flow:3", function(data)
					Civic.migrate(data)
					return true, "QuestFlowMigrated"
				end)
				civicExperience.added(player, fresh)
				daily.ensure(player)
				player:LoadCharacterAsync()
				fresh.storyReadyAt = os.clock()
				fresh.busy, fresh.profileChanging = false, false
				publish(player)
			end,
		})
	end
	local function added(player: Player)
		player:SetAttribute("DevAllowed", DevAccess.allowed(player.UserId))
		if sessions[player] then
			return
		end
		local session = newSession()
		sessions[player] = session
		local ok, reason = profiles:open(player.UserId)
		if ok then
			ok, reason = profiles:apply(player.UserId, "quests:flow:3", function(data)
				Civic.migrate(data)
				return true, "QuestFlowMigrated"
			end)
		end
		if ok then
			daily.ensure(player)
			civicExperience.added(player, session)
			session.storyReadyAt = os.clock()
			passengers.recover(player.UserId)
			local loaded = profiles:get(player.UserId)
			if loaded then
				timedRides.recover(player, session, loaded)
			end
			local leaseToken = loaded and loaded.Lease.Token
			if player.Parent and sessions[player] == session and leaseToken then
				session.taxiRecovery = TaxiLoginRecovery.start({
					userId = player.UserId,
					recover = taxiSettlement.recover,
					schedule = task.delay,
					isCurrent = function(): boolean
						if shuttingDown or not player.Parent or sessions[player] ~= session then
							return false
						end
						local current = profiles:get(player.UserId)
						return current ~= nil and current.Lease.Token == leaseToken
					end,
					changed = function(recovery: any)
						publish(
							player,
							if recovery.RetryExhausted
								then L10n.source("Text.a1595f43e971")
								else nil
						)
					end,
				})
			end
		end
		if not player.Parent then
			profiles:close(player.UserId)
			sessions[player] = nil
			return
		end
		publish(player, if ok then "Ready" else reason)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		task.spawn(added, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		roadOrder.leaving(player)
		local session = sessions[player]
		if session then
			daily.time(player, session, true)
		end
		if session then
			personalTransport.cleanup(player)
			dealer.cleanup(player, session)
		end
		Vehicles.finish(player, "Training")
		if session then
			civicExperience.cleanup(player, session)
			TaxiLoginRecovery.stop(session.taxiRecovery)
			exploration.cleanup(player, session)
			passengers.cleanup(player, session)
			transport.cleanup(player, session)
			timedRides.cleanup(player)
			fallbackTaxi.cleanup(player)
			taxi.cleanup(player, session)
			session.order, session.job = nil, false
			occupations.cleanup(player, session)
		end
		profiles:close(player.UserId)
		sessions[player] = nil
	end)
	local sampleTime = 0
	RunService.Heartbeat:Connect(function(dt)
		sampleTime += dt
		if sampleTime < 0.2 then
			return
		end
		local elapsed = sampleTime
		publicFleet.tick()
		sampleTime = 0
		for player, session in sessions do
			if session.profileChanging then
				continue
			end
			roadOrder.tick(player, elapsed)
			dealer.tick(player, session, elapsed)
			daily.tick(player, session)
			civicExperience.tick(player, session)
			story.tick(player, session)
			if session.storyReadyAt then
				ActivityXP.tick(player, session, profiles, publish)
			end
			exploration.tick(player, session, elapsed)
			progression.tick(player, session, elapsed)
			occupations.tick(player, session, elapsed)
			taxi.tick(player, session, elapsed)
			timedRides.tick(player, session)
			transport.tick(player, session, elapsed)
			passengers.tick(player, session, elapsed)
			social.tick(player)
			require(script.Parent.ShiftAppearance).update(
				player,
				session,
				profiles:get(player.UserId)
			)
			if session.transportWork then
				local taskData = transport.snapshot(session, nil).TransportWork.Task
				local key = if taskData
					then taskData.Id
						.. ":"
						.. taskData.Stage
						.. ":"
						.. taskData.Index
						.. ":"
						.. (taskData.Stop or 0)
						.. ":"
						.. tostring(taskData.Target)
					else "idle"
				if session.transportViewKey and session.transportViewKey ~= key then
					publish(player)
				end
				session.transportViewKey = key
			end
			if session.taxiShift or session.taxiRequestId or session.taxiTrip then
				local view = taxi.snapshot(session, nil).Taxi
				local trip = view.Trip
				local keys =
					{ if trip then trip.Id .. ":" .. trip.State .. ":" .. trip.Index else "idle" }
				for _, request in view.Requests do
					table.insert(keys, request.Id)
				end
				local key = table.concat(keys, "|")
				if session.taxiViewKey and session.taxiViewKey ~= key then
					publish(player)
				end
				session.taxiViewKey = key
			end
			local order, record =
				session.order or session.courierReturn, Vehicles.get(player, "Work")
			local taskData = session.factoryTask
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if taskData and not taskData.finalizedSeconds then
				local human = player.Character
					and player.Character:FindFirstChildOfClass("Humanoid")
				local currentStep = taskData.steps[taskData.index]
				local rawStation = currentStep and city.stations[currentStep.station]
				local station = if typeof(rawStation) == "Vector3" then rawStation else nil
				local body = if root and root:IsA("BasePart") then root else nil
				local position = if body then body.Position else nil
				local previous = if typeof(taskData.lastPosition) == "Vector3"
					then taskData.lastPosition
					else nil
				local validStep = station ~= nil
				local sample = {
					HasRoot = body ~= nil,
					Alive = human ~= nil and human.Health > 0,
					Seated = human ~= nil and human.SeatPart ~= nil,
					ValidStep = validStep,
					WithinFactory = position ~= nil
						and (position - city.locations.Factory).Magnitude < 95,
					HasPrevious = previous ~= nil,
					PreviousEligible = taskData.lastFactoryEligible == true,
					SameStation = currentStep ~= nil
						and taskData.lastStation == currentStep.station,
					Elapsed = elapsed,
					Distance = if position and previous then (position - previous).Magnitude else 0,
					Progress = if position
							and previous
							and station
						then (previous - station).Magnitude - (position - station).Magnitude
						else 0,
					LinearSpeed = if body then body.AssemblyLinearVelocity.Magnitude else 0,
				}
				if sample.WithinFactory and body and position and station then
					local walking = FactoryActivity.walkingSeconds(sample)
					if walking > 0 then
						taskData.activeSeconds += walking
					elseif
						validStep
						and human
						and human.Health > 0
						and not human.SeatPart
						and (position - station).Magnitude <= 8
						and body.AssemblyLinearVelocity.Magnitude < 0.6
					then
						local credit = math.max(
							0,
							math.min(math.min(elapsed, 0.4), 2 - taskData.inspectionSeconds)
						)
						taskData.inspectionSeconds += credit
						taskData.activeSeconds += credit
					end
				end
				-- Every sample resets the baseline, including missing/dead/seated/
				-- outside actors and station changes. Never credit their catch-up.
				taskData.lastPosition = position
				taskData.lastStation = if validStep then currentStep.station else nil
				taskData.lastFactoryEligible = FactoryActivity.eligible(sample)
			end
			if order and record then
				local pos = record.car.chassis.Position
				local step = (pos - order.lastPosition).Magnitude
				if step < 100 * elapsed + 3 then
					order.traveled += step
					if
						step > 0.2
						and player.Character
						and record.car.seat.Occupant
							== player.Character:FindFirstChildOfClass("Humanoid")
					then
						order.activeSeconds += math.min(elapsed, 0.4)
					end
				end
				order.lastPosition = pos
			end
		end
	end)
	task.spawn(function()
		while not shuttingDown do
			task.wait(Config.SaveInterval)
			for player in sessions do
				task.spawn(function()
					local ok, reason = profiles:apply(player.UserId, nil, nil)
					if not ok and reason ~= "ProfileBusy" then
						publish(player, reason)
					end
				end)
			end
		end
	end)
	game:BindToClose(function()
		shuttingDown = true
		local pending = 0
		for player in sessions do
			TaxiLoginRecovery.stop(sessions[player].taxiRecovery)
			pending += 1
			task.spawn(function()
				roadOrder.leaving(player)
				personalTransport.cleanup(player)
				dealer.cleanup(player, sessions[player])
				passengers.cleanup(player, sessions[player])
				transport.cleanup(player, sessions[player])
				timedRides.cleanup(player)
				fallbackTaxi.cleanup(player)
				taxi.cleanup(player, sessions[player])
				profiles:close(player.UserId)
				pending -= 1
			end)
		end
		local deadline = os.clock() + 25
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
	print("[SamaraRP] Ready, storage=" .. profiles.mode)
end

-- Server-only fixture access uses the centralized developer policy.
function Service.weeklyView(player: Player, scope: string, category: string): any
	return weekly:view(player, scope, category)
end

function Service.testProfiles(): any
	assert(DevAccess.allowed(nil), "Unpublished Studio tests only")
	return profiles
end

return Service
