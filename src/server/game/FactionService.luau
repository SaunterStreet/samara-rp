--!strict
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local Store = game:GetService("ReplicatedStorage")
local Rules = require(script.Parent.FactionRules)
local World = require(script.Parent.FactionWorld)
local Career = require(script.Parent.CareerRules)
local Service = {}
local active: any = nil
local duty: { [Player]: string } = {}
local documents: { [Player]: any } = {}
local function guid(): string
	return Http:GenerateGUID(false)
end
local function nearby(p: Player, at: Vector3, radius: number): boolean
	local r = World.root(p)
	return r ~= nil and (r.Position - at).Magnitude <= radius
end
local function clerkEligible(employee: Player, applicant: Player): boolean
	if duty[employee] ~= "Clerk" or employee == applicant then
		return false
	end
	local office = active.offices.Clerk
	local p = World.root(applicant)
	return (office and nearby(employee, office.Desk.Position, 22))
		or (p ~= nil and nearby(employee, p.Position, 30))
end
function Service.reviewDocument(p: Player, kind: string): Player?
	if not active then
		return nil
	end
	local staff = {}
	for employee in duty do
		if clerkEligible(employee, p) then
			table.insert(staff, employee)
		end
	end
	if #staff == 0 then
		return nil
	end
	if documents[p] then
		return nil
	end
	local request = { kind = kind, done = false, id = guid() }
	documents[p] = request
	for _, employee in staff do
		active.notify(employee, "DocumentWaiting")
	end
	active.notify(p, "Review")
	local deadline = os.clock() + 14
	repeat
		task.wait(0.15)
	until request.done or not p.Parent or os.clock() >= deadline
	if documents[p] == request then
		documents[p] = nil
	end
	return if request.employee
			and request.employee.Parent
			and clerkEligible(request.employee, p)
		then request.employee
		else nil
end
function Service.completedDocument(employee: Player?, p: Player, kind: string)
	if not active or not employee or duty[employee] ~= "Clerk" then
		return
	end
	local id = "doc:" .. kind .. ":" .. p.UserId
	active.contact(employee, p, id, "Document")
	active.pay(employee, p, id, "Clerk")
end
function Service.canDrive(p: Player, kind: string): boolean
	local r = duty[p]
	local d = active and active.data(p)
	return r ~= nil
		and d ~= nil
		and d.LicenseB
		and not (d.RoadOrder.SuspendedUntil > os.time())
		and Rules.Roles[r].Kind == kind
end
function Service.officerNear(pos: Vector3): boolean
	return active ~= nil and active.patrol.near(pos)
end
function Service.offerViolation(p: Player, row: any, settle: any): boolean
	return active ~= nil and active.patrol.offer(p, row, settle)
end
function Service.vehicleSample(p: Player, car: any, velocity: Vector3, dt: number)
	if active then
		active.rescue.sample(p, car, velocity, dt)
	end
end
function Service.start(config: any)
	if active then
		return
	end
	local ctx: any = { duty = duty, guid = guid }
	local notices = Instance.new("RemoteEvent")
	notices.Name, notices.Parent = "FactionNotice", Store
	local rpc = Instance.new("RemoteFunction")
	rpc.Name, rpc.Parent = "FactionDesk", Store
	local cooling, working, reserved = {}, {}, {}
	function ctx.data(p: Player): any
		return config.profiles:get(p.UserId)
	end
	function ctx.notify(p: Player, key: string)
		if p.Parent then
			notices:FireClient(p, key)
		end
	end
	function ctx.cool(p: Player, k: string, duration: number): boolean
		local map = cooling[p] or {}
		cooling[p] = map
		if (map[k] or 0) > os.clock() then
			return true
		end
		map[k] = os.clock() + duration
		return false
	end
	local function update(p: Player, id: string?, fn: any): (boolean, string)
		if not p.Parent then
			return false, "Unavailable"
		end
		return config.profiles:apply(p.UserId, if id then "faction:" .. id else nil, fn)
	end
	local function log(p: Player, id: string, kind: string, other: number)
		return update(p, "log:" .. id, function(data)
			return Rules.note(data.Faction, id, kind, other, os.time()), "Saved"
		end)
	end
	function ctx.contact(employee: Player, subject: Player, id: string, kind: string)
		-- The same server-created contact is retained by both participants. Reports
		-- reference this receipt, never an arbitrary player ID supplied by the client.
		local ok = log(employee, id, kind, subject.UserId)
		if ok then
			log(subject, id, "By" .. kind, employee.UserId)
		end
	end
	function ctx.pay(p: Player, subject: Player, id: string, role: string)
		local ok, why = update(p, "pay:" .. id, function(data)
			return Rules.reward(
				data,
				"paid:" .. id,
				subject.UserId,
				os.time(),
				Career.multiplier(Career.level(data.Career.XP)),
				role
			)
		end)
		if ok and why ~= "Replayed" then
			local d = ctx.data(p)
			World.uniform(p, duty[p], Rules.rank(d.Faction.Tasks))
			ctx.notify(p, "Paid")
			config.publish(p)
		end
	end
	local function off(p: Player)
		local role = duty[p]
		duty[p] = nil
		p:SetAttribute("DutyFaction", nil)
		World.uniform(p, nil)
		if ctx.patrol then
			ctx.patrol.leave(p)
			ctx.rescue.leave(p)
		end
		if role then
			config.vehicles.finish(p, Rules.Roles[role].Kind)
		end
	end
	function ctx.strike(p: Player, other: Player, id: string)
		local ok, code = update(p, "strike:" .. id, function(d)
			local ended = Rules.strike(d.Faction, id, other.UserId, os.time())
			return true, if ended then "Dismissed" else "Misconduct"
		end)
		if ok and code == "Dismissed" then
			off(p)
			ctx.notify(p, code)
		end
	end
	ctx.offices = World.offices(config.city, function(p, _role)
		config.publish(p, nil, "Factions")
	end)
	ctx.patrol = require(script.Parent.FactionPatrol).new(ctx)
	ctx.rescue = require(script.Parent.FactionRescue).new(ctx)
	active = ctx
	local function officeNear(p: Player, role: string): boolean
		local o = ctx.offices[role]
		return o ~= nil and (nearby(p, o.Desk.Position, 18) or nearby(p, o.Door.Position, 18))
	end
	local function count(role: string): number
		local n = 0
		for _, v in duty do
			if v == role then
				n += 1
			end
		end
		for _, v in reserved do
			if v == role then
				n += 1
			end
		end
		return n
	end
	local function reportOptions(p: Player, d: any): any
		local rows = {}
		for _, row in Rules.reportable(d.Faction, os.time()) do
			if row.Other == p.UserId then
				continue
			end
			local member = Players:GetPlayerByUserId(row.Other)
			table.insert(
				rows,
				{ Id = row.Id, Role = row.Role, Name = member and member.DisplayName }
			)
			if #rows == 5 then
				break
			end
		end
		return rows
	end
	local function snapshot(p: Player): any
		local d = ctx.data(p)
		if not d then
			return { Code = "Unavailable" }
		end
		local r = World.root(p)
		local f = d.Faction
		local offices = {}
		for _, id in { "DPS", "Medic", "Clerk" } do
			local office = ctx.offices[id]
			if office then
				table.insert(offices, {
					Id = id,
					Near = officeNear(p, id),
					Position = office.Door.Position,
					Distance = if r
						then math.round((r.Position - office.Door.Position).Magnitude)
						else 0,
					Count = count(id),
					Cap = Rules.Roles[id].Cap,
					Level = Rules.Roles[id].Level,
				})
			end
		end
		local requests = {}
		if duty[p] == "Clerk" then
			for target, q in documents do
				if not q.done and clerkEligible(p, target) then
					table.insert(
						requests,
						{ Who = target.UserId, Name = target.DisplayName, Kind = q.kind }
					)
				end
			end
		end
		local logRows = {}
		for i = #f.Log, math.max(1, #f.Log - 5), -1 do
			table.insert(logRows, { Kind = f.Log[i].Kind, At = f.Log[i].At })
		end
		local personal = if duty[p] then config.vehicles.get(p, Rules.Roles[duty[p]].Kind) else nil
		local patient = ctx.rescue.self(p)
		return {
			Role = f.Role,
			Duty = duty[p],
			Rank = Rules.rank(f.Tasks),
			Tasks = f.Tasks,
			RP = f.RP,
			Protected = math.max(0, 600 - (os.time() - f.JoinedAt)),
			Level = Career.level(d.Career.XP),
			Offices = offices,
			Reports = reportOptions(p, d),
			Log = logRows,
			Drivers = if duty[p] == "DPS" then ctx.patrol.options(p) else {},
			Documents = requests,
			Calls = if duty[p] == "Medic" then ctx.rescue.options(p) else {},
			Patient = patient,
			Car = personal ~= nil,
			CarPosition = personal and personal.car.chassis.Position,
			Beacons = personal and personal.car.model:GetAttribute("ServiceBeacons") == true,
		}
	end
	local function action(p: Player, verb: string, arg: any): string
		local d = ctx.data(p)
		if not d then
			return "Unavailable"
		end
		local role = duty[p]
		if verb == "RP" then
			if type(arg) ~= "boolean" then
				return "Unavailable"
			end
			if not arg and role then
				off(p)
			end
			local ok = update(p, nil, function(raw)
				raw.Faction.RP = arg
				return true, "Saved"
			end)
			if ok and not arg then
				ctx.patrol.leave(p)
				ctx.rescue.leave(p)
			end
			return if ok then "Saved" else "Wait"
		elseif verb == "Apply" then
			if type(arg) ~= "string" or not Rules.Roles[arg] or not officeNear(p, arg) then
				return "GoOffice"
			end
			if role then
				return "OnDuty"
			end
			local n = count(arg)
			reserved[p] = arg
			local applicationId = guid()
			local ok, why = update(p, nil, function(raw)
				local accepted, msg =
					Rules.apply(raw.Faction, arg, Career.level(raw.Career.XP), n, os.time())
				if accepted then
					Rules.note(raw.Faction, applicationId, "Accepted", 0, os.time())
				end
				return accepted, msg
			end)
			reserved[p] = nil
			if ok and p.Parent then
				duty[p] = arg
				p:SetAttribute("DutyFaction", arg)
				World.uniform(p, arg, Rules.rank(d.Faction.Tasks))
			end
			return if ok then "OnDuty" else why
		elseif verb == "End" then
			off(p)
			return "OffDuty"
		elseif verb == "Resign" then
			local ok = update(p, nil, function(raw)
				raw.Faction.Role, raw.Faction.Tasks = "", 0
				return true, "Saved"
			end)
			if ok then
				off(p)
			end
			return if ok then "Resigned" else "Wait"
		elseif verb == "Vehicle" then
			if not role or not officeNear(p, role) then
				return "GoOffice"
			end
			local spec = Rules.Roles[role]
			if not Service.canDrive(p, spec.Kind) then
				return "NeedLicence"
			end
			if config.vehicles.get(p, spec.Kind) then
				return "VehicleReady"
			end
			local frames = World.bays(config.city, ctx.offices[role].Door)
			local cf = config.vehicles.findParking(p, frames)
			if not cf then
				return "ParkingFull"
			end
			local ok =
				config.vehicles.spawn(p, spec.Kind, spec.Car, { ParkingFrame = cf, Color = 5 })
			local record = config.vehicles.get(p, spec.Kind)
			if ok and record and duty[p] == role then
				World.livery(record.car, role)
				return "VehicleReady"
			end
			if record and duty[p] ~= role then
				config.vehicles.finish(p, spec.Kind)
			end
			return "ParkingFull"
		elseif verb == "Beacon" then
			if role ~= "DPS" and role ~= "Medic" then
				return "OffDuty"
			end
			local model = World.driver(p)
			if
				not model
				or model:GetAttribute("VehicleKind") ~= Rules.Roles[role].Kind
				or model:GetAttribute("OwnerUserId") ~= p.UserId
			then
				return "DriveFirst"
			end
			World.beacons(model, model:GetAttribute("ServiceBeacons") ~= true)
			return "Saved"
		elseif verb == "AcceptCare" or verb == "DeclineCare" then
			return ctx.rescue.consent(p, verb == "AcceptCare")
		elseif verb == "Report" then
			if type(arg) ~= "string" or #arg > 90 then
				return "NoContact"
			end
			local encounter = Rules.caseId(arg)
			local other = nil
			for _, row in Rules.reportable(d.Faction, os.time()) do
				if row.Id == encounter then
					other = row.Other
					break
				end
			end
			if not other or other == p.UserId then
				return "NoContact"
			end
			-- The server-issued encounter is already present in the caller's private log.
			-- Filing survives a departure, and an online employee receives a matching entry.
			local ok, code = update(p, "file:" .. encounter, function(raw)
				return Rules.file(raw.Faction, encounter, os.time())
			end)
			if not ok then
				return code
			end
			local member = Players:GetPlayerByUserId(other)
			if member then
				update(member, "complaint:" .. encounter, function(raw)
					return Rules.report(raw.Faction, encounter, p.UserId, os.time())
				end)
			end
			return "Reported"
		end
		if type(arg) ~= "number" or arg % 1 ~= 0 or math.abs(arg) > 1e13 then
			return "NoContact"
		end
		local target = Players:GetPlayerByUserId(arg)
		if not target or target == p then
			return "NoContact"
		end
		if
			role == "DPS"
			and (verb == "Stop" or verb == "Inspect" or verb == "Fine" or verb == "Release")
		then
			return ctx.patrol.act(p, verb, target)
		end
		if role == "Medic" and (verb == "PickUp" or verb == "Deliver") then
			return ctx.rescue.act(p, verb, target)
		end
		if verb == "Issue" and role == "Clerk" and clerkEligible(p, target) then
			local request = documents[target]
			if not request or request.done then
				return "NoRequest"
			end
			request.employee, request.done = p, true
			return "Approved"
		end
		return "Unavailable"
	end
	rpc.OnServerInvoke = function(p, verb, arg)
		if type(verb) ~= "string" or #verb > 20 then
			return { Code = "Unavailable" }
		end
		if verb == "Read" then
			if ctx.cool(p, "read", 0.22) then
				return { Code = "Wait" }
			end
			return snapshot(p)
		end
		if working[p] or ctx.cool(p, "action", 0.4) then
			return { Code = "Wait" }
		end
		working[p] = true
		local success, code = pcall(action, p, verb, arg)
		working[p], reserved[p] = nil, nil
		if not success then
			warn("[Faction] " .. tostring(code))
			code = "Unavailable"
		end
		local out = snapshot(p)
		out.Code = code
		return out
	end
	local function joined(p: Player)
		p.CharacterAdded:Connect(function(char)
			task.spawn(function()
				char:WaitForChild("Head", 8)
				local d = ctx.data(p)
				if p.Character == char and d and duty[p] then
					World.uniform(p, duty[p], Rules.rank(d.Faction.Tasks))
				end
			end)
		end)
	end
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(p)
		off(p)
		if documents[p] then
			documents[p].done = true
			documents[p] = nil
		end
		for _, q in documents do
			if q.employee == p then
				q.done = true
			end
		end
		working[p], cooling[p], reserved[p] = nil, nil, nil
	end)
end
return Service
