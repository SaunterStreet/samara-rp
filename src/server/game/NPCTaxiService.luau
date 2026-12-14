--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Single-profile fallback fare; no synthetic recipient and no player transfer.
local RunService = game:GetService("RunService")
local Routes = require(game.ReplicatedStorage.Shared.world.TransitRoutes)
local Factory = require(script.Parent.Parent.vehicle.ServiceVehicleFactory)
local Driver = require(script.Parent.Parent.vehicle.RouteDriver)
local VehicleConfig = require(game.ReplicatedStorage.Shared.vehicle.VehicleConfig)
local Steering = require(game.ReplicatedStorage.Shared.vehicle.VehicleSteering)
local NPCTransit = require(script.Parent.NPCTransitService)
local Service = {}
function Service.pickupReady(remaining: number, speed: number, blocked: boolean): boolean
	return remaining == remaining
		and remaining >= 0
		and remaining <= (if blocked then 18 else 5)
		and speed == speed
		and speed >= 0
		and speed < 1.2
end
function Service.command(route: any, frame: CFrame, velocity: Vector3, progress: number?): any
	local speed = velocity:Dot(frame.LookVector)
	local limit = Steering.limit(speed, VehicleConfig)
	local config = {
		Mode = "HeavyRoad",
		Wheelbase = VehicleConfig.Wheelbase,
		ForwardSpeed = 40 / 1.008,
		MaxSteeringDegrees = limit,
		DriveResistance = 0.12,
		Acceleration = VehicleConfig.Acceleration,
	}
	local command = Driver.command(route, config, frame, velocity, progress, route.Length)
	command.Steer = Steering.intentForAngle(command.Steer * limit, speed, VehicleConfig)
	return command
end
function Service.new(context: any): any
	local profiles, notify = context.profiles, context.notify
	local api, trips = {}, {}
	local function close(t: any, refund: boolean): boolean
		t.closing, t.refund = true, if t.refund == nil then refund else t.refund
		if t.refund and not t.reasonLogged then
			t.reasonLogged = true
			local root = t.record and t.record.car.chassis
			warn(
				"[NPCTaxi] "
					.. (t.reason or "Cancelled")
					.. " at "
					.. tostring(root and root.Position)
			)
		end
		local ok = profiles:apply(t.player.UserId, "npc-taxi-close:" .. t.id, function(data)
			local r = data.TransitReceipts and data.TransitReceipts[t.id]
			if not r then
				return true, "Closed"
			end
			if r.Kind ~= "Taxi" or r.Amount ~= t.fare then
				return false, "ReceiptMismatch"
			end
			if t.refund then
				if data.Balance + r.Amount > 1e9 then
					return false, "MoneyLimit"
				end
				data.Balance += r.Amount
			end
			data.TransitReceipts[t.id] = nil
			return true, "Closed"
		end)
		if not ok then
			return false
		end
		if t.record then
			local character = t.player.Character
			local human = character and character:FindFirstChildOfClass("Humanoid")
			local wasPassenger = human ~= nil and human.SeatPart == t.record.car.passengerSeat
			t.record.ejectAll()
			if
				wasPassenger
				and character == t.character
				and t.record.car.chassis.AssemblyLinearVelocity.Magnitude < 1.2
			then
				character:PivotTo(t.record.car.chassis.CFrame * CFrame.new(8, 2, 0))
			end
			t.record.destroy(true)
		end
		if t.probe then
			t.probe:Destroy()
		end
		t.session.taxiFallback = nil
		trips[t.player.UserId] = nil
		notify(
			t.player,
			if t.refund then L10n.source("Text.b01468cca2d5") else L10n.source("Text.12a55f7127dc"),
			"Taxi"
		)
		return true
	end
	function api.start(player: Player, session: any, request: any, configuration: any): boolean
		local count = 0
		for _ in trips do
			count += 1
		end
		if count >= 4 or trips[player.UserId] then
			return false
		end
		local t: any = {
			id = request.id,
			player = player,
			session = session,
			fare = request.fare,
			character = player.Character,
			state = "Escrow",
			created = os.clock(),
			target = request.destination.Title,
		}
		trips[player.UserId], session.taxiFallback = t, t
		local ok = profiles:apply(player.UserId, "npc-taxi-hold:" .. t.id, function(data)
			data.TransitReceipts = data.TransitReceipts or {}
			if data.TransitReceipts[t.id] then
				return true, "Held"
			end
			local receipts = 0
			for _ in data.TransitReceipts do
				receipts += 1
			end
			if receipts >= 16 or data.Balance < t.fare then
				return false, "NotEnoughMoney"
			end
			data.Balance -= t.fare
			data.TransitReceipts[t.id] = { Amount = t.fare, Kind = "Taxi", State = "Pending" }
			return true, "Held"
		end)
		if not ok then
			close(t, true)
			return true
		end
		local safe, problem = pcall(function()
			local path = configuration.Route(configuration.Hub, request.pickup)
			assert(type(path) == "table" and #path >= 2, "NoPickupRoute")
			t.approach, t.destination =
				Routes.compile(path, false), Routes.compile(request.path, false)
			local direction = (path[2] - path[1]) * Vector3.new(1, 0, 1)
			local origin = CFrame.lookAt(
				path[1] + Vector3.new(0, 3.3, 0),
				path[1] + Vector3.new(0, 3.3, 0) + direction
			)
			for _, model in workspace:WaitForChild("Vehicles"):GetChildren() do
				local body = model:FindFirstChild("Chassis")
				if
					body
					and body:IsA("BasePart")
					and (body.Position - origin.Position).Magnitude < 35
				then
					error("TaxiDepotOccupied")
				end
			end
			local record, why = Factory.create(
				workspace:WaitForChild("Vehicles"),
				origin,
				"Taxi",
				{ Name = "NPC_Taxi_" .. t.id }
			)
			assert(record, why)
			t.record = record
			local model = Instance.new("Model")
			model.Name = "Driver"
			local human = Instance.new("Humanoid")
			human.RequiresNeck, human.DisplayName, human.Parent =
				false, L10n.source("Text.e0b161af79a5"), model
			local root = Instance.new("Part")
			root.Name, root.Size, root.CFrame =
				"HumanoidRootPart",
				Vector3.new(2, 2, 1),
				record.car.seat.CFrame * CFrame.new(0, 2, 0)
			root.Transparency, root.CanCollide, root.Massless, root.Parent = 1, false, true, model
			for _, d in
				{
					{ "Torso", Vector3.new(2, 2, 1), Vector3.zero },
					{ "Head", Vector3.new(1.4, 1.4, 1.4), Vector3.new(0, 1.6, 0) },
				}
			do
				local p = Instance.new("Part")
				p.Name, p.Size, p.CFrame, p.Color =
					d[1], d[2], root.CFrame * CFrame.new(d[3]), Color3.fromRGB(218, 180, 80)
				p.CanCollide, p.Massless, p.Parent = false, true, model
				local w = Instance.new("WeldConstraint")
				w.Part0, w.Part1, w.Parent = root, p, p
			end
			model.Parent = record.car.model
			record.car.seat:Sit(human)
			record.wake()
			t.human, t.route, t.progress, t.state = human, t.approach, 0, "Approaching"
			local probe = Instance.new("Part")
			probe.Name, probe.Size, probe.Anchored, probe.Transparency =
				"TaxiObstacleProbe", Vector3.new(9, 4, 12), true, 1
			probe.CanCollide, probe.CanTouch, probe.CanQuery = false, false, false
			probe.Parent, t.probe = workspace, probe
			local overlap = OverlapParams.new()
			overlap.FilterType, overlap.FilterDescendantsInstances =
				Enum.RaycastFilterType.Exclude, { record.car.model, probe }
			t.overlap = overlap
		end)
		if not safe then
			warn("[NPCTaxi] " .. tostring(problem))
			t.reason = "SpawnUnavailable"
			close(t, true)
		end
		notify(player, L10n.source("Text.c374e3719635"), "Taxi")
		return true
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		local t = session.taxiFallback
		if
			not t
			or (action ~= "TaxiBoard" and action ~= "TaxiCancel" and action ~= "TaxiStopRequest")
		then
			return nil
		end
		if payload ~= t.id then
			return "WrongOrder"
		end
		if action == "TaxiCancel" then
			close(t, true)
			return L10n.source("Text.f0e85ce3818b")
		end
		if action == "TaxiStopRequest" then
			t.stopRequested = true
			return L10n.source("Text.014a3a4e6088")
		end
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not human or t.state ~= "Pickup" or not t.record then
			return L10n.source("Text.f9bf00278d93")
		end
		local ok = t.record.boardPassenger(human, 1)
		if not ok then
			return L10n.source("Text.d2ba1d77ac06")
		end
		t.state, t.route, t.progress = "Boarding", t.destination, 0
		return L10n.source("Text.63385d94cfa2")
	end
	function api.snapshot(session: any): any
		local t = session.taxiFallback
		return t
			and {
				Id = t.id,
				Kind = "NPCDriver",
				State = t.state,
				Destination = t.target,
				Fare = t.fare,
				Target = if t.state == "Approaching"
					then t.approach.Points[#t.approach.Points]
					else t.record and t.record.car.chassis.Position,
				Index = 0,
				Count = 0,
			}
	end
	function api.cleanup(player: Player)
		local t = trips[player.UserId]
		if t then
			close(t, true)
		end
	end
	local connection = RunService.PreSimulation:Connect(function(dt)
		for _, t in trips do
			local safe, problem = pcall(function()
				local now = os.clock()
				if now - (t.lastRefresh or 0) >= 1 then
					t.lastRefresh = now
					notify(t.player, nil)
				end
				if t.closing then
					if t.record and not t.record.destroyed then
						t.record.physics.step(0, 0, true, dt)
					end
					if now - (t.lastClose or 0) > 2 then
						t.lastClose = now
						close(t, t.refund)
					end
					return
				end
				local r = t.record
				if not r then
					return
				end
				local root = r.car.chassis
				local human = t.player.Character
					and t.player.Character:FindFirstChildOfClass("Humanoid")
				if
					t.player.Character ~= t.character
					or not human
					or human.Health <= 0
					or now - t.created > 600
					or r.destroyed
				then
					close(t, true)
					return
				end
				if t.state == "Boarding" then
					if r.car.passengerSeat.Occupant == human then
						r.setDoorsOpen(false)
						t.state = "Driving"
						notify(t.player, L10n.source("Text.129b4b63523c"), "Taxi")
					end
				end
				if t.state == "Driving" and r.car.passengerSeat.Occupant ~= human then
					close(t, true)
					return
				end
				if t.stopRequested then
					r.physics.step(0, 0, true, dt)
					if root.AssemblyLinearVelocity.Magnitude < 1.2 then
						close(t, true)
					end
					return
				end
				if t.state == "Pickup" or t.state == "Boarding" then
					r.physics.step(0, 0, true, dt)
					return
				end
				local c =
					Service.command(t.route, root.CFrame, root.AssemblyLinearVelocity, t.progress)
				t.progress = c.Progress or t.progress
				if c.Fault then
					t.reason = "Route:" .. tostring(c.Fault)
					close(t, true)
					return
				end
				local blocked =
					NPCTransit.obstacleAhead(root, Vector3.new(10.12, 8, 13.15), t.probe, t.overlap)
				t.blocked = if blocked then (t.blocked or 0) + dt else 0
				if t.blocked > 25 then
					t.reason = "ObstacleWatchdog"
					close(t, true)
					return
				end
				if
					Service.pickupReady(
						c.Remaining,
						root.AssemblyLinearVelocity.Magnitude,
						blocked and t.state == "Approaching"
					)
				then
					if t.state == "Approaching" then
						t.state = "Pickup"
						r.setDoorsOpen(true)
						notify(t.player, L10n.source("Text.b69d7968f156"), "Taxi")
					else
						close(t, false)
					end
					return
				end
				r.physics.step(if blocked then 0 else c.Throttle, c.Steer, blocked or c.Parked, dt)
			end)
			if not safe then
				warn("[NPCTaxi] " .. tostring(problem))
				pcall(close, t, true)
			end
		end
	end)
	function api.stop()
		connection:Disconnect()
		for _, t in trips do
			close(t, true)
		end
	end
	return api
end
return Service
