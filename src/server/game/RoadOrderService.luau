--!strict
local Http = game:GetService("HttpService")
local Replicated = game:GetService("ReplicatedStorage")
local Storage = game:GetService("ServerStorage")
local Rules = require(script.Parent.RoadOrderRules)
local Config = require(script.Parent.EconomyConfig).RoadOrder
local Dev = require(script.Parent.DevAccess)
local Keys: any = require(Replicated.Shared.localization.RoadOrderText)
local Factions = require(script.Parent.FactionService)
local Roads = {}

local drivingJobs = {
	TransportStart = true,
	WorkVehicle = true,
	TaxiAccept = true,
	TaxiNpc = true,
	TransportNext = true,
	TaxiStart = true,
	TestDriveStart = true,
	SpawnPersonal = true,
	CallPersonal = true,
	RetrievePersonal = true,
	SpawnWork = true,
	ReplaceWork = true,
	PracticeStart = true,

	CollectPersonal = true,
}
local exempt = {
	Bus = true,
	Minibus = true,
	Trolley = true,
	Tram = true,
	Taxi = true,
	Work = true,
	Sanitation = true,
	CarCourier = true,
}
local function part(parent: Instance?, name: string): BasePart?
	local p = parent and parent:FindFirstChild(name, true)
	return if p and p:IsA("BasePart") then p else nil
end
local function root(player: Player): BasePart?
	return part(player.Character, "HumanoidRootPart")
end
local function currentCar(player: Player, vehicles: any): any
	local char = player.Character
	local h = char and char:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	if not seat then
		return nil
	end
	local m: Instance? = seat.Parent
	while m and not m:GetAttribute("VehicleKind") do
		m = m.Parent
	end
	if not m or m:GetAttribute("DriverUserId") ~= player.UserId then
		return nil
	end
	local kind = m:GetAttribute("VehicleKind")
	local id = m:GetAttribute("CatalogId")
	local r = vehicles.get(player, kind, id)
	if not r or r.car.seat ~= seat or r.car.seat.Occupant ~= h then
		return nil
	end
	return {
		record = r,
		kind = kind,
		id = if kind == "Personal" then id else nil,
		body = r.car.chassis,
		-- Electric mopeds carry no number plate: cameras and posts cannot identify them.
		unplated = m:GetAttribute("VehicleKernel") == "DeliveryBikeV1",
	}
end
local function insideBounds(bounds: BasePart, pos: Vector3): boolean
	local q = bounds.CFrame:PointToObjectSpace(pos)
	local half = bounds.Size * 0.5
	return math.abs(q.X) <= half.X and math.abs(q.Y) <= half.Y and math.abs(q.Z) <= half.Z
end
function Roads.new(ctx: any): any
	local api = {}
	local equipment = workspace:FindFirstChild("City")
		and workspace.City:FindFirstChild("Roads")
		and workspace.City.Roads:FindFirstChild("OrderEquipment")
	local posts = equipment and equipment:FindFirstChild("PolicePosts")
	local cameras = {}
	local function detectors(name: string)
		local list = equipment and equipment:FindFirstChild(name)
		for _, d in if list then list:GetChildren() else {} do
			if d:IsA("BasePart") and d:GetAttribute("Monitored") == true then
				table.insert(cameras, d)
			end
		end
	end
	detectors("SpeedCameras")
	detectors("StopLines")
	local junctions = equipment and equipment:FindFirstChild("Junctions")
	local event = Instance.new("RemoteEvent")
	event.Name = "RoadOrderNotice"
	event.Parent = Replicated
	local jail: Model? = nil
	local templates = Storage:FindFirstChild("Interiors")
	local supplied = templates and templates:FindFirstChild("Detention")
	if supplied and supplied:IsA("Model") then
		local room = supplied:Clone()
		room:PivotTo(CFrame.new(0, math.max(-440, workspace.FallenPartsDestroyHeight + 70), 7800))
		room.Parent = workspace:FindFirstChild("Interiors") or workspace
		jail = room
	end
	local spawnIn = part(jail, "SpawnIn")
	local bounds = part(jail, "Bounds")
	local broom = part(jail, "YardWork")
	local release = part(equipment and equipment:FindFirstChild("DetentionSite"), "ReleasePoint")
	local runtime: { [Player]: any } = {}
	local random = Random.new()
	local function state(player: Player): any
		if not runtime[player] then
			runtime[player] = { pending = {}, cool = {}, served = 0, work = false, nextSweep = 0 }
		end
		return runtime[player]
	end
	local function notify(p: Player, kind: string, info: any?)
		if p.Parent then
			local payload = info or {}
			local code = if kind == "Fine"
				then "Fine" .. payload.reason
				elseif kind == "CellDoor" then (if payload.entering
					then "CellIn"
					else "CellOut")
				elseif kind == "Clear" and payload.code then payload.code
				elseif kind == "Response" then payload.code
				else kind
			payload.key = Keys[code] or (if code == "Replayed" then Keys.Settled else Keys.Busy)
			event:FireClient(p, kind, payload)
		end
	end
	local function place(p: Player, target: BasePart?, inside: boolean)
		local st = state(p)
		local char = p.Character
		local hr = root(p)
		if not target then
			return
		end
		if not char or not hr or st.moving then
			if not inside then
				st.releasePending = true
			end
			return
		end
		if not inside then
			st.releasePending = nil
		end
		st.moving = true
		task.spawn(function()
			if workspace.StreamingEnabled then
				pcall(function()
					p:RequestStreamAroundAsync((target :: BasePart).Position, 3)
				end)
			end
			-- Keep the listener at the post for the opening beat before the cell transition.
			-- The restriction already applies, and rejoining or ordinary releases have no delay.
			if inside and st.whistledAt then
				local remaining = st.whistledAt + 0.8 - os.clock()
				if remaining > 0 then
					task.wait(remaining)
				end
			end
			if
				p.Parent
				and p.Character == char
				and hr.Parent
				and (p:GetAttribute("RoadDetained") == true) == inside
			then
				local h = char:FindFirstChildOfClass("Humanoid")
				if h and h.SeatPart then
					h.Sit = false
					task.wait()
				end
				if ctx.city.leaveForDrive then
					ctx.city.leaveForDrive(p)
				end
				char:PivotTo((target :: BasePart).CFrame * CFrame.new(0, 2.6, 0))
				hr.AssemblyLinearVelocity = Vector3.zero
				notify(p, "CellDoor", { entering = inside, at = target.Position })
			elseif not inside and runtime[p] == st and p.Parent then
				st.releasePending = true
			end
			st.moving = false
		end)
	end
	function api.snapshot(p: Player, data: any): any
		local v = data and data.RoadOrder
		if not v then
			return nil
		end
		local st = state(p)
		st.tier = Rules.tier(v, Config)
		st.hold = v.PurchaseHold == true
		st.suspended = v.SuspendedUntil
		local old = st.remaining or 0
		st.remaining = v.Remaining
		p:SetAttribute("RoadDetained", v.Remaining > 0)
		if old == 0 and v.Remaining > 0 then
			st.served = 0
			place(p, spawnIn, true)
		elseif old > 0 and v.Remaining == 0 then
			st.served = 0
			place(p, release, false)
		end
		return {
			Guide = {
				grace = Config.SpeedGraceKmh,
				speed = Config.Fees.Speed,
				red = Config.Fees.Red,
				disobey = Config.Fees.Disobey,
				documents = Config.Fees.Documents,
				arrears = Config.Fees.Arrears,
				warning = Config.WarningDebt,
				hold = Config.MandatoryStopDebt,
				license = Config.SuspensionDebt,
				suspend = Config.SuspensionSeconds / 60,
				jail = Config.DetentionDebt,
				minutes = Config.DetentionSeconds / 60,
			},
			Ledger = v.Ledger,
			Debt = Rules.debt(v),
			Tier = st.tier,
			SuspendedUntil = v.SuspendedUntil,
			Remaining = v.Remaining,
			ReleaseAt = workspace:GetServerTimeNow() + math.max(0, v.Remaining - st.served),
			PurchaseHold = st.hold,
			Revision = v.Revision,
		}
	end
	local function written(p: Player)
		if p.Parent and ctx.sessions[p] then
			ctx.publish(p)
		end
	end
	local function charge(
		p: Player,
		reason: string,
		station: string,
		placeName: string,
		speed: number?,
		limit: number?,
		id: string?,
		practice: number?,
		detector: BasePart?
	)
		local st = state(p)
		local cooldownId = Rules.cooldownId(station, reason)
		if st.pending[cooldownId] or (st.cool[cooldownId] or 0) > os.clock() then
			return
		end
		local row = {
			Id = Http:GenerateGUID(false),
			At = os.time(),
			Station = station,
			Place = placeName,
			Reason = reason,
			Amount = practice,
			Speed = if speed then math.clamp(math.round(speed), 0, 2000) else nil,
			Limit = limit,
		}
		st.pending[cooldownId] = true
		local function settle(gate: any?): (boolean, string)
			local result = "Unavailable"
			local previous = st.tier or 0
			for _ = 1, 12 do
				if runtime[p] ~= st or not p.Parent then
					break
				end
				local ok, msg = ctx.profiles:apply(p.UserId, "fine:" .. row.Id, function(d)
					if gate then
						local pass, code = gate(d)
						if not pass then
							return false, code
						end
					end
					return Rules.issue(d, row, Config, id)
				end)
				result = msg
				if ok then
					st.cool[cooldownId] = os.clock() + Config.CameraCooldown
					if detector then
						detector:SetAttribute("FlashAt", workspace:GetServerTimeNow())
					end
					notify(p, "Fine", {
						reason = reason,
						amount = Config.Fees[reason] or practice,
						place = placeName,
						speed = row.Speed,
						limit = limit,
					})
					written(p)
					if previous < 3 and (st.tier or 0) >= 3 then
						local data = ctx.profiles:get(p.UserId)
						local seized = id or (data and data.SelectedCar)
						ctx.suspend(p, seized)
						written(p)
					end
					st.pending[cooldownId] = nil
					return true, msg
				end
				if msg ~= "ProfileBusy" then
					break
				end
				task.wait(0.25)
			end
			if not gate then
				st.pending[cooldownId] = nil
			end
			return false, result
		end
		if detector and Factions.offerViolation(p, row, settle) then
			return
		end
		task.spawn(settle, nil)
	end
	local function serviceTime(p: Player, exiting: boolean)
		local st = runtime[p]
		if not st or st.flush or (st.remaining or 0) <= 0 then
			return
		end
		local elapsed = math.min(math.floor(st.served), st.remaining)
		if
			elapsed < 1
			or not exiting and elapsed < math.min(Config.CheckpointSeconds, st.remaining)
		then
			return
		end
		st.flush = true
		local op = "serve:" .. Http:GenerateGUID(false)
		local ok = false
		local deadline = os.clock() + 4
		repeat
			local status, msg = ctx.profiles:apply(p.UserId, op, function(d)
				return Rules.serve(d, elapsed)
			end)
			ok = status
			if ok or not exiting or msg ~= "ProfileBusy" then
				break
			end
			task.wait(0.10)
		until os.clock() >= deadline
		if ok then
			st.served = math.max(0, st.served - elapsed)
			if not exiting then
				written(p)
			end
		end
		st.flush = false
	end
	function api.leaving(p: Player)
		local st = runtime[p]
		if st then
			st.leaving = true
			local stop = os.clock() + 4
			while st.flush and os.clock() < stop do
				task.wait(0.05)
			end
			serviceTime(p, true)
			runtime[p] = nil
		end
	end
	local function sweep(p: Player)
		local st = state(p)
		local r = root(p)
		if
			not broom
			or not r
			or not st.remaining
			or st.remaining < 1
			or st.work
			or os.clock() < st.nextSweep
			or (r.Position - broom.Position).Magnitude > 8
		then
			return
		end
		st.work = true
		local start = os.clock()
		task.spawn(function()
			while os.clock() - start < Config.WorkSeconds do
				task.wait(0.25)
				local h = root(p)
				if
					runtime[p] ~= st
					or not h
					or (h.Position - (broom :: BasePart).Position).Magnitude > 8
					or st.remaining < 1
				then
					st.work = false
					return
				end
			end
			local ok = ctx.profiles:apply(
				p.UserId,
				"sweep:" .. Http:GenerateGUID(false),
				function(d)
					return Rules.credit(d, Config.WorkCredit)
				end
			)
			st.work = false
			st.nextSweep = os.clock() + 5
			if ok then
				notify(p, "Response", { code = "Worked", amount = Config.WorkCredit })
				written(p)
			end
		end)
		notify(p, "Response", { code = "Sweeping" })
	end
	if broom then
		local prompt = broom:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			prompt.Triggered:Connect(sweep)
		end
	end
	function api.handle(p: Player, action: string, payload: any, data: any): (boolean, string?)
		local v = data.RoadOrder
		if not v then
			return false, nil
		end
		if action == "RoadPay" then
			if type(payload) ~= "string" or #payload > 70 then
				return true, "Invalid"
			end
			local _, msg = ctx.profiles:apply(p.UserId, "road-pay:" .. payload, function(d)
				return Rules.pay(d, payload)
			end)
			notify(p, "Response", { code = msg })
			written(p)
			return true, msg
		end
		if action == "RoadDevLevel" or action == "RoadDevRelease" then
			if not Dev.allowed(p.UserId) then
				return true, "Denied"
			end
			if action == "RoadDevRelease" then
				local _, msg = ctx.profiles:apply(p.UserId, nil, function(d)
					return Rules.serve(d, 1800)
				end)
				written(p)
				return true, msg
			end
			local target = ({
				["1"] = Config.WarningDebt,
				["2"] = Config.MandatoryStopDebt,
				["3"] = Config.SuspensionDebt,
				["4"] = Config.DetentionDebt,
			})[payload]
			if target then
				local amount = target - Rules.debt(v)
				if amount > 0 then
					charge(p, "Practice", "Dev" .. payload, "", nil, nil, nil, amount)
				end
			end
			return true, "Handled"
		end
		local buying = action == "BuyCar"
			or action == "QuotePurchase"
			or action == "ConfirmPurchase"
		if
			v.Remaining > 0
			or buying and (v.PurchaseHold or Rules.tier(v, Config) >= 2)
			or (drivingJobs[action] or action == "JobStart" and payload == nil)
				and Rules.travelBlocked(data, os.time())
		then
			notify(p, "Response", {
				code = if buying then "PurchaseHold" else "Restricted",
			})
			return true, "Restricted"
		end
		return false, nil
	end
	local function whistle(p: Player, post: Instance)
		local at = part(post:FindFirstChild("Officer"), "Head") or part(post, "StopZone")
		if at then
			state(p).whistledAt = os.clock()
			event:FireAllClients("WorldWhistle", at.Position)
		end
		notify(p, "Whistle", {})
	end
	local function stop(p: Player, st: any, car: any, pos: Vector3, speed: number, dt: number)
		if not posts or exempt[car.kind] or car.unplated or Factions.officerNear(pos) then
			if st.post then
				notify(p, "Clear", {})
			end
			st.post = nil
			return
		end
		local now = os.clock()
		if not st.post then
			for _, post in posts:GetChildren() do
				if not post:IsA("Model") then
					continue
				end
				local zone = part(post, "StopZone")
				if not zone or Factions.officerNear(zone.Position) then
					continue
				end
				local q = zone.CFrame:PointToObjectSpace(pos)
				local k = post.Name
				if q.Z >= Config.ApproachStuds + 25 or math.abs(q.X) > 62 then
					st["seen" .. k] = nil
				end
				if
					q.Z > 95
					and q.Z <= Config.ApproachStuds
					and math.abs(q.X) < 40
					and math.abs(q.Y) < 9
					and car.body.CFrame.LookVector:Dot(zone.CFrame.LookVector) > 0.65
				then
					local roll = not st["seen" .. k] and now >= (st.nextPost or 0)
					st["seen" .. k] = true
					local forced = Rules.mandatoryStop(
						st.tier or 0,
						speed,
						post:GetAttribute("SpeedLimit") or 60,
						Config
					)
					if forced or roll and random:NextNumber() < Config.RandomStopChance then
						st.post = post
						st.still = 0
						st.nextPost = now + Config.PostCooldown
						local stamp = workspace:GetServerTimeNow()
						post:SetAttribute("SignalAt", stamp)
						local motor = post:FindFirstChild("DirectTraffic", true)
						if motor and motor:IsA("Motor6D") then
							local rest = motor:GetAttribute("Rest") or motor.C0
							motor:SetAttribute("Rest", rest)
							local tween = game:GetService("TweenService")
							tween
								:Create(
									motor,
									TweenInfo.new(0.45),
									{ C0 = rest * CFrame.Angles(math.rad(72), 0, math.rad(42)) }
								)
								:Play()
							task.delay(0.55, function()
								if motor.Parent and post:GetAttribute("SignalAt") == stamp then
									tween
										:Create(
											motor,
											TweenInfo.new(
												0.6,
												Enum.EasingStyle.Sine,
												Enum.EasingDirection.InOut,
												2,
												true
											),
											{
												C0 = rest
													* CFrame.Angles(math.rad(50), 0, math.rad(82)),
											}
										)
										:Play()
								end
							end)
							task.delay(4.35, function()
								if motor.Parent and post:GetAttribute("SignalAt") == stamp then
									tween:Create(motor, TweenInfo.new(0.45), { C0 = rest }):Play()
								end
							end)
						end
						notify(p, "Stop", { place = post:GetAttribute("Street") })
						break
					end
				end
			end
			return
		end
		local post = st.post
		local zone = part(post, "StopZone")
		if not zone then
			st.post = nil
			return
		end
		local q = zone.CFrame:PointToObjectSpace(pos)
		local code = post:GetAttribute("EquipmentId") or post.Name
		if
			math.abs(q.Z) <= zone.Size.Z / 2
			and math.abs(q.X) <= zone.Size.X / 2
			and speed <= Config.StopSpeedKmh
		then
			st.still += dt
		else
			st.still = 0
		end
		if st.still >= Config.StopSeconds then
			st.post = nil
			local d = ctx.profiles:get(p.UserId)
			if not d then
				return
			end
			local registered = car.kind ~= "Personal" or d.Owned[car.id or ""] == true
			local chargeReason = Rules.documentCheck(d, registered, os.time())
			notify(p, "Clear", { code = if chargeReason then "CheckDone" else "Clear" })
			if chargeReason then
				charge(p, chargeReason, code, post:GetAttribute("Street"), nil, nil, car.id)
			end
		elseif q.Z < -35 or math.abs(q.X) > 75 or q.Z > Config.ApproachStuds + 50 then
			st.post = nil
			whistle(p, post)
			charge(p, "Disobey", code, post:GetAttribute("Street"), nil, nil, car.id)
		end
	end
	function api.tick(p: Player, dt: number)
		local st = runtime[p]
		if not st or st.leaving then
			return
		end
		if st.releasePending and (st.remaining or 0) == 0 and not st.moving then
			place(p, release, false)
		end
		if (st.remaining or 0) > 0 then
			st.releasePending = nil
			st.served += dt
			local r = root(p)
			if
				spawnIn
				and r
				and (
					(r.Position - spawnIn.Position).Magnitude > 72
					or r.Position.Y < spawnIn.Position.Y - 5
					or (bounds and not insideBounds(bounds, r.Position))
				)
			then
				place(p, spawnIn, true)
			end
			if st.served >= math.min(st.remaining, Config.CheckpointSeconds) and not st.flush then
				task.spawn(serviceTime, p, false)
			end
			st.last = nil
			return
		end
		local car = currentCar(p, ctx.vehicles)
		if not car then
			if st.post then
				local zone = part(st.post, "StopZone")
				local q = zone and st.last and zone.CFrame:PointToObjectSpace(st.last)
				if
					q
					and math.abs(q.X) <= zone.Size.X / 2
					and math.abs(q.Z) <= zone.Size.Z / 2
					and (st.speed or 0) <= Config.StopSpeedKmh
				then
					-- Continue this document check against the parked car even when the driver steps out.
					local r = root(p)
					if r and (r.Position - st.last).Magnitude < 10 and st.driver then
						stop(p, st, st.driver, st.last, 0, dt)
						return
					end
				end
				whistle(p, st.post)
				charge(
					p,
					"Disobey",
					st.post:GetAttribute("EquipmentId") or st.post.Name,
					st.post:GetAttribute("Street"),
					nil,
					nil,
					st.driver and st.driver.id
				)
			end
			st.driver = nil
			st.last = nil
			st.post = nil
			st.car = nil
			return
		end
		local pos = car.body.Position
		local last = st.last
		local same = st.car == car.body
		st.car = car.body
		st.last = pos
		local velocity = car.body.AssemblyLinearVelocity
		local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude * 1.008
		if
			same
			and last
			and not car.unplated
			and (pos - last).Magnitude < math.max(55, dt * 360)
		then
			for _, c in cameras do
				if (pos - c.Position).Magnitude > 100 then
					continue
				end
				local a, b = c.CFrame:PointToObjectSpace(last), c.CFrame:PointToObjectSpace(pos)
				if not Rules.crossed(-a.Z, -b.Z, a.X, b.X, a.Y, b.Y, c.Size.X) then
					continue
				end
				local limit = c:GetAttribute("SpeedLimit")
				local reason = nil
				if c.Parent.Name == "SpeedCameras" then
					if type(limit) == "number" and Rules.speeding(speed, limit, Config) then
						reason = "Speed"
					end
				else
					local j = junctions
						and junctions:FindFirstChild(c:GetAttribute("JunctionId") or "")
					local group = c:GetAttribute("SignalGroup") or "A"
					if
						group:sub(1, 4) == "Tram" and car.kind ~= "Tram"
						or group:sub(1, 4) ~= "Tram" and car.kind == "Tram"
					then
						continue
					end
					if
						j
						and j:GetAttribute(
								if group == "A" or group == "B" then "Vehicle" .. group else group
							)
							== "Red"
					then
						reason = "Red"
					end
				end
				if reason then
					charge(
						p,
						reason,
						c:GetAttribute("EquipmentId") or c.Name,
						c:GetAttribute("Street") or "",
						speed,
						limit,
						car.id,
						nil,
						c
					)
				end
			end
		end
		Factions.vehicleSample(p, car, velocity, dt)
		st.speed, st.driver = speed, car
		stop(p, st, car, pos, speed, dt)
	end
	return api
end
return Roads
