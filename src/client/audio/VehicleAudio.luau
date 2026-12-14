--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Audio = require(script.Parent.AudioController)
local BrakeSqueal = require(script.Parent.BrakeSqueal)
local VehicleAudio = {}

local planar = Vector3.new(1, 0, 1)
local engines = {
	Tram = "EngineTram",
	Trolley = "EngineTrolley",
	Bus = "EngineBus",
	Minibus = "EngineBus",
	Sanitation = "EngineBus",
}
local air = { Bus = true, Trolley = true, Tram = true, Minibus = true }

-- Index the wire end of a physical cantilever, not the roadside mast. Streaming
-- brings in/out individual parts. Each trolley checks at most nine small cells.
local function contactIndex()
	local containers: { RBXScriptConnection } = {}
	local buckets: { [string]: { [BasePart]: Vector3 } } = {}
	local keys: { [BasePart]: string } = {}
	local current: Instance? = nil
	local function key(x: number, z: number): string
		return x .. "/" .. z
	end
	local function add(p: Instance)
		if not p:IsA("BasePart") or p.Name ~= "Cantilever" then
			return
		end
		local tip = p.Position + p.CFrame.LookVector * (p.Size.Z / 2)
		local k = key(math.floor(tip.X / 36), math.floor(tip.Z / 36))
		if not buckets[k] then
			buckets[k] = {}
		end
		buckets[k][p], keys[p] = tip, k
	end
	local function remove(obj: Instance)
		if not obj:IsA("BasePart") then
			return
		end
		local k = keys[obj]
		if k then
			buckets[k][obj], keys[obj] = nil, nil
			if not next(buckets[k]) then
				buckets[k] = nil
			end
		end
	end
	local function reset()
		for _, conn in containers do
			conn:Disconnect()
		end
		table.clear(containers)
		table.clear(buckets)
		table.clear(keys)
		current = nil
	end
	local function closest(at: Vector3): BasePart?
		local city = workspace:FindFirstChild("City")
		local net = city and city:FindFirstChild("TransitNetwork")
		local wires = net and net:FindFirstChild("Contacts")
		if current ~= wires then
			reset()
			current = wires
			if wires then
				table.insert(containers, wires.ChildAdded:Connect(add))
				table.insert(containers, wires.ChildRemoved:Connect(remove))
				for _, child in wires:GetChildren() do
					add(child)
				end
			end
		end
		local x, z = math.floor(at.X / 36), math.floor(at.Z / 36)
		local best, dist = nil, 8.5
		for dx = -1, 1 do
			for dz = -1, 1 do
				local candidates = buckets[key(x + dx, z + dz)]
				if candidates then
					for p, pos in candidates do
						local d = ((pos - at) * planar).Magnitude
						if d < dist then
							best, dist = p, d
						end
					end
				end
			end
		end
		return best
	end
	return closest, reset
end

local function profile(model: Model): string
	return if model:GetAttribute("VehicleKernel") == "DeliveryBikeV1"
		then "EngineMoped"
		else engines[model:GetAttribute("VehicleKind") or ""] or "EngineCar"
end

local function atSeat(m: Model): boolean
	local char = Players.LocalPlayer.Character
	local human = char and char:FindFirstChildOfClass("Humanoid")
	return human ~= nil and human.SeatPart ~= nil and human.SeatPart:IsDescendantOf(m)
end

-- A velocity loss alone could be a heavy brake. Require nearby solid geometry
-- facing the previous velocity at bumper height before sounding an impact.
local function hit(model: Model, chassis: BasePart, previous: Vector3): boolean
	local along = previous.Unit
	local localDir = chassis.CFrame:VectorToObjectSpace(along)
	local half = chassis.Size / 2
	local front = math.min(
		if math.abs(localDir.X) > 0.001 then half.X / math.abs(localDir.X) else math.huge,
		if math.abs(localDir.Z) > 0.001 then half.Z / math.abs(localDir.Z) else math.huge
	)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	local ray = workspace:Raycast(chassis.Position, along * (front + 3), params)
	return ray ~= nil and ray.Normal:Dot(along) < -0.45 and math.abs(ray.Normal.Y) < 0.72
end

function VehicleAudio.start(): () -> ()
	local folder = workspace:WaitForChild("Vehicles")
	local records: { [Model]: any } = {}
	local nearestContact, clearContacts = contactIndex()
	local function register(item: Instance)
		if not item:IsA("Model") or records[item] then
			return
		end
		local m: Model = item
		local r: any = {
			driver = m:GetAttribute("DriverUserId") or 0,
			doors = m:GetAttribute("DoorsOpen"),
			rail = 0,
			lastHit = 0,
			braking = {},
			lastWire = 0,
			velocity = Vector3.zero,
			samples = 0,
			doorSequence = 0,
			curve = {},
		}
		records[m] = r
		r.watch = m.AttributeChanged:Connect(function(name)
			local ch = m:FindFirstChild("Chassis")
			if not ch or not ch:IsA("BasePart") then
				return
			end
			local kind = m:GetAttribute("VehicleKind")
			local value = m:GetAttribute(name)
			if name == "HornAt" or name == "TramBellAt" then
				if
					type(value) == "number"
					and math.abs(workspace:GetServerTimeNow() - value) < 2
				then
					Audio.play(if name == "HornAt" then "CarHorn" else "TramBell", ch)
				end
			elseif name == "TramSwitchAt" then
				if
					type(value) == "number"
					and math.abs(workspace:GetServerTimeNow() - value) < 2
				then
					Audio.play("RailJoint", ch)
				end
			elseif name == "DriverUserId" then
				local id = value or 0
				if id == r.driver then
					return
				end
				local last = r.driver
				r.driver = id
				r.doorSequence += 1
				local sequence = r.doorSequence
				local conventional = not air[kind] and profile(m) ~= "EngineMoped"
				if conventional and (id ~= 0 or last ~= 0) then
					Audio.play("DoorOpen", ch)
					task.delay(0.42, function()
						if records[m] == r and sequence == r.doorSequence and ch.Parent then
							Audio.play("DoorClose", ch)
						end
					end)
				end
				if id ~= 0 then
					if kind == "Tram" or kind == "Trolley" then
						Audio.play("TrolleyContact", ch, 0.56)
					else
						Audio.play("EngineStart", ch, 0.8)
					end
					local stop = m:GetAttribute("TransitNextStopName")
					if
						air[kind]
						and type(stop) == "string"
						and stop ~= ""
						and r.announced ~= stop
					then
						r.announced = stop
						Audio.play("StopChime", ch)
					end
				else
					r.announced = nil
				end
			elseif name == "DoorsOpen" and air[kind] then
				local previous = r.doors
				r.doors = value
				if type(previous) ~= "boolean" or previous == value then
					return
				end
				r.doorSequence += 1
				local sequence = r.doorSequence
				if value then
					Audio.play("AirDoorOpen", ch)
				else
					Audio.play("DoorWarning", ch)
					task.delay(0.32, function()
						if
							records[m] == r
							and sequence == r.doorSequence
							and m:GetAttribute("DoorsOpen") == false
						then
							Audio.play("AirDoorClose", ch)
						end
					end)
				end
			elseif
				name == "TransitNextStopName"
				and air[kind]
				and r.driver ~= 0
				and type(value) == "string"
				and value ~= ""
				and value ~= r.announced
			then
				r.announced = value
				Audio.play("StopChime", ch)
			elseif
				name == "IndicatorLit"
				and value == true
				and (m:GetAttribute("TurnSignal") or 0) ~= 0
				and atSeat(m)
			then
				Audio.play("TurnTick")
			elseif name == "Parked" and value == true and r.samples > 0 then
				Audio.play("Handbrake", ch)
				if kind == "Personal" and r.driver == 0 and profile(m) ~= "EngineMoped" then
					Audio.play("LockChirp", ch, 0.75)
				end
			end
		end)
	end
	local function unregister(item: Instance)
		if not item:IsA("Model") then
			return
		end
		local r = records[item]
		if r then
			r.watch:Disconnect()
			Audio.stop(item)
			Audio.stop(r.curve)
			records[item] = nil
		end
	end
	local add = folder.ChildAdded:Connect(register)
	local remove = folder.ChildRemoved:Connect(unregister)
	for _, item in folder:GetChildren() do
		register(item)
	end
	local elapsed = 0
	local clock = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.15 then
			return
		end
		local interval = elapsed
		elapsed = 0
		local camera = workspace.CurrentCamera
		local now = os.clock()
		for m, r in records do
			local ch = m:FindFirstChild("Chassis")
			if
				not camera
				or not ch
				or not ch:IsA("BasePart")
				or r.driver == 0
				or m:GetAttribute("FuelEmpty") == true
				or ((ch.Position - camera.CFrame.Position).Magnitude > 160 and not atSeat(m))
			then
				if r.active then
					Audio.stop(m)
					Audio.stop(r.curve)
					r.active = false
					table.clear(r.braking)
				end
				r.velocity, r.rail, r.lastSupport = Vector3.zero, 0, nil
				continue
			end
			r.active = true
			r.samples += 1
			local velocity = ch.AssemblyLinearVelocity * planar
			local speed = velocity.Magnitude
			local prev = r.velocity
			local accel = (speed - prev.Magnitude) / interval
			local engine = profile(m)
			local rail = engine == "EngineTram"
			local electric = rail or engine == "EngineTrolley"
			local load = math.clamp(accel / 25, 0, 1)
			local amount = math.clamp(
				speed / (if electric then 56 elseif engine == "EngineMoped" then 34 else 76),
				0,
				1
			)
			Audio.loop(
				m,
				engine,
				ch,
				0.48 + 0.36 * amount + 0.14 * load,
				0.72 + 0.72 * amount + 0.13 * load
			)
			local impact = prev.Magnitude > 13
				and accel < -34
				and prev.Magnitude - speed > 6
				and now - r.lastHit > 1.1
				and hit(m, ch, prev)
			if impact then
				r.lastHit = now
				Audio.play("Impact", ch, math.clamp((prev.Magnitude - speed) / 19, 0.4, 1))
			end
			if
				not rail
				and BrakeSqueal.sample(
					r.braking,
					now,
					interval,
					prev.Magnitude,
					speed,
					m:GetAttribute("BrakeOn") == true,
					impact,
					engine == "EngineMoped"
				)
			then
				Audio.play("TireSkid", ch, 0.72)
			end
			if rail then
				r.rail += speed * math.min(interval, 0.35)
				if r.rail > 39 then
					r.rail %= 39
					Audio.play("RailJoint", ch, 0.7)
				end
				local bend = math.abs(ch.AssemblyAngularVelocity.Y)
				if speed > 7 and bend > 0.13 then
					Audio.loop(
						r.curve,
						"RailCurve",
						ch,
						math.clamp(bend, 0.22, 0.85),
						0.88 + amount * 0.23
					)
				else
					Audio.stop(r.curve)
				end
			elseif engine == "EngineTrolley" and speed > 3 then
				local support = nearestContact(ch.Position - ch.CFrame.LookVector * 10)
				if support and support ~= r.lastSupport and now - r.lastWire > 0.85 then
					r.lastWire = now
					Audio.play("TrolleyContact", ch, 0.75)
				end
				r.lastSupport = support
			end
			r.velocity = velocity
		end
	end)
	return function()
		clock:Disconnect()
		add:Disconnect()
		remove:Disconnect()
		clearContacts()
		for m in records do
			unregister(m)
		end
	end
end
return VehicleAudio
