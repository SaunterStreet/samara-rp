--!strict
local Rules = require(script.Parent.FactionRules)
local W = require(script.Parent.FactionWorld)
local Rescue = {}
function Rescue.new(ctx: any): any
	local api = {}
	local samples, calls, cool = {}, {}, {}
	local function recover(p: Player, c: any)
		if c.recovered then
			return
		end
		c.recovered = true
		local h = c.human
		if h.Parent and h:GetAttribute("FactionConcussion") == c.id then
			h:SetAttribute("FactionConcussion", nil)
			if h.WalkSpeed == 0 then
				h.WalkSpeed = c.walk
			end
			if h.JumpPower == 0 then
				h.JumpPower = c.jump
			end
			if h.JumpHeight == 0 then
				h.JumpHeight = c.height
			end
		end
		if p.Parent then
			p:SetAttribute("ConcussionUntil", nil)
			ctx.notify(p, "Recovered")
		end
	end
	local function finish(p: Player, c: any)
		if calls[p] ~= c then
			return
		end
		calls[p] = nil
		recover(p, c)
		if c.seat and c.seat.Parent and c.seat.Occupant == c.human then
			c.human.Sit = false
		end
	end
	function api.sample(p: Player, car: any, v: Vector3, dt: number)
		local d = ctx.data(p)
		if not d or Rules.protected(d.Faction, os.time()) or calls[p] then
			samples[p] = nil
			return
		end
		local b = car.body
		local t = os.clock()
		local old = samples[p]
		local speed = (v * Vector3.new(1, 0, 1)).Magnitude
		samples[p] = { t = t, body = b, pos = b.Position, dir = v, speed = speed }
		if
			not old
			or old.body ~= b
			or t - old.t > 0.65
			or t < (cool[p] or 0)
			or not Rules.crash(old.speed, speed, dt, true)
		then
			return
		end
		local filter = RaycastParams.new()
		filter.FilterType, filter.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
		filter.FilterDescendantsInstances = { car.record.car.model, p.Character }
		local dir = (old.dir * Vector3.new(1, 0, 1)).Unit
		local length = math.min(32, (b.Position - old.pos).Magnitude + b.Size.Z * 0.55 + 3)
		local impact = workspace:Blockcast(
			CFrame.lookAt(old.pos, old.pos + dir),
			Vector3.new(b.Size.X * 0.68, 1.35, 1),
			dir * length,
			filter
		)
		if not impact or math.abs(impact.Normal.Y) > 0.63 or -impact.Normal:Dot(dir) < 0.40 then
			return
		end
		local h = W.human(p)
		if not h or h.Health <= 0 then
			return
		end
		-- Eject the driver from the collision seat. Health remains intact.
		local c = {
			id = ctx.guid(),
			pos = b.Position,
			human = h,
			walk = h.WalkSpeed,
			jump = h.JumpPower,
			height = h.JumpHeight,
			untilAt = os.time() + 30,
		}
		calls[p], cool[p] = c, t + 150
		h.Sit = false
		h.WalkSpeed, h.JumpPower, h.JumpHeight = 0, 0, 0
		h:SetAttribute("FactionConcussion", c.id)
		p:SetAttribute("ConcussionUntil", c.untilAt)
		ctx.notify(p, "Crash")
		for medic, role in ctx.duty do
			if role == "Medic" then
				ctx.notify(medic, "Dispatch")
			end
		end
		task.delay(30, function()
			if calls[p] == c then
				recover(p, c)
			end
		end)
		task.delay(240, function()
			finish(p, c)
		end)
	end
	function api.self(p: Player): any
		local c = calls[p]
		return if c
			then { Accepted = c.accepted == true, Until = c.untilAt, Aboard = c.seat ~= nil }
			else nil
	end
	function api.options(medic: Player): any
		local out = {}
		for patient, c in calls do
			local r = W.root(patient)
			if patient ~= medic and (not c.medic or c.medic == medic) and r then
				table.insert(out, {
					Who = patient.UserId,
					Name = patient.DisplayName,
					Position = r.Position,
					Accepted = c.accepted == true,
					Boarded = c.seat ~= nil,
				})
			end
		end
		return out
	end
	function api.consent(p: Player, accept: boolean): string
		local c = calls[p]
		if not c then
			return "NoCall"
		end
		if accept then
			c.accepted = true
			return "Consented"
		end
		finish(p, c)
		return "Cancelled"
	end
	function api.act(p: Player, action: string, target: Player): string
		local c = calls[target]
		local r = W.root(target)
		local model, b = W.driver(p)
		local clinic = ctx.offices.Medic
		if
			not c
			or p == target
			or not c.accepted
			or not r
			or ctx.duty[p] ~= "Medic"
			or (c.medic and c.medic ~= p)
		then
			return "NoCall"
		end
		if
			not b
			or not model
			or model:GetAttribute("VehicleKind") ~= "Ambulance"
			or model:GetAttribute("OwnerUserId") ~= p.UserId
		then
			return "NeedAmbulance"
		end
		local seat = model:FindFirstChild("PatientSeat")
		if
			not seat
			or not seat:IsA("Seat")
			or b.AssemblyLinearVelocity.Magnitude > 6
			or (r.Position - b.Position).Magnitude > 18
		then
			return "ParkNear"
		end
		if action == "PickUp" then
			if c.seat or seat.Occupant or c.human ~= W.human(target) then
				return "NoCall"
			end
			seat:Sit(c.human)
			if seat.Occupant ~= c.human then
				return "ParkNear"
			end
			c.seat, c.medic, c.tookAt, c.origin = seat, p, os.time(), b.Position
			ctx.notify(target, "OnBoard")
			return "OnBoard"
		end
		if
			not c.seat
			or not clinic
			or not Rules.delivered(
				c.tookAt,
				os.time(),
				(b.Position - c.origin).Magnitude,
				(clinic.Door.Position - b.Position).Magnitude <= 52,
				c.seat == seat and seat.Occupant == c.human
			)
		then
			return "GoClinic"
		end
		finish(target, c)
		-- A cured patient steps onto the actual clinic landing, clear of the traffic lane.
		local char = target.Character
		if char then
			task.defer(function()
				if target.Character == char and c.human.Parent and c.human.SeatPart == nil then
					char:PivotTo(clinic.Door.CFrame * CFrame.new(0, 2.5, 4))
				end
			end)
		end
		ctx.contact(p, target, c.id, "Treated")
		ctx.pay(p, target, "rescue:" .. c.id, "Medic")
		ctx.notify(target, "Treated")
		return "Treated"
	end
	function api.leave(p: Player)
		samples[p], cool[p] = nil, nil
		if calls[p] then
			finish(p, calls[p])
		end
		for patient, c in calls do
			if c.medic == p then
				if c.seat and c.seat.Parent and c.seat.Occupant == c.human then
					c.human.Sit = false
				end
				c.seat, c.medic = nil, nil
				ctx.notify(patient, "RescueAgain")
			end
		end
	end
	return api
end
return Rescue
