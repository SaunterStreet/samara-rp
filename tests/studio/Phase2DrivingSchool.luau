--!strict
-- Pure server samples and owned cosmetic fixture, no DataStore or live player manipulation.
return function(serverRoot: any): any
	local root = serverRoot or game.ServerScriptService.Server
	local R = require(root.game.DrivingSchoolRules)
	local E = require(root.vehicle.VehicleEquipment)
	local count = 0
	local function check(ok: boolean, why: string)
		assert(ok, why)
		count += 1
	end
	check(#R.Questions == 10, "Ten illustrated questions")
	for errors = 0, 3 do
		local exam = { phase = "Theory", question = 1, errors = 0 }
		for i, q in R.Questions do
			local answer = if i <= errors then q.Answer % 3 + 1 else q.Answer
			check(R.theoryAnswer(exam, i, answer), "Answer accepted")
			check(not R.theoryAnswer(exam, i, q.Answer), "Replay does not erase error")
			check(R.theoryNext(exam), "Explicit feedback advances")
		end
		check(
			exam.phase == (if errors <= 2 then "PracticeReady" else "TheoryFailed"),
			"Theory error threshold"
		)
	end
	local now = 0
	local exam = R.practice(Vector3.new(395, 3.3, 320), now, 0)
	local function sample(pos: Vector3, extra: any?): any
		now += 2
		local s = {
			Now = now,
			Position = pos,
			Speed = 0,
			Forward = Vector3.new(0, 0, -1),
			Seated = true,
			Belt = true,
			Lights = true,
			Signal = 1,
			SignalState = "Green",
			Reset = 0,
			Sidewalk = false,
			Hit = false,
		}
		for k, v in extra or {} do
			s[k] = v
		end
		return R.observe(exam, s)
	end
	sample(exam.last)
	check(exam.stage == 2, "Belt")
	sample(exam.last)
	check(exam.stage == 3, "Lights")
	sample(exam.last)
	check(exam.stage == 4, "Departure signal")
	sample(R.Path[1])
	sample(R.Path[2])
	check(exam.point == 3, "Ordered route")
	for _ = 1, 8 do
		sample(R.Path[3], { Forward = Vector3.zAxis })
	end
	check(exam.stage == 5, "Full STOP hold")
	sample(Vector3.new(460, 3.3, 343), { Forward = Vector3.zAxis, SignalState = "Red" })
	check(
		exam.points == 3 and not exam.greenCrossed and exam.stage == 5,
		"Red crossing penalized, cannot count green"
	)
	sample(Vector3.new(460, 3.3, 335), { Forward = Vector3.zAxis })
	sample(Vector3.new(460, 3.3, 344), { Forward = Vector3.zAxis })
	sample(R.Path[4], { Forward = Vector3.zAxis })
	check(exam.stage == 6, "Green crossing")
	sample(R.Path[5], { Forward = -Vector3.xAxis })
	for _ = 1, 8 do
		sample(R.Path[6], { Forward = Vector3.zAxis })
	end
	check(exam.phase == "Award" and exam.points <= 5, "Park, pass with three points")
	exam = R.practice(Vector3.zero, now, 0)
	sample(
		Vector3.zero,
		{ Speed = 61, Belt = false, Lights = false, Signal = 0, Sidewalk = true, Hit = true }
	)
	check(exam.phase == "PracticeFailed" and exam.points > 5, "Violations fail exam")
	exam = R.practice(Vector3.zero, now, 0)
	sample(Vector3.zero, { Reset = 1 })
	check(exam.phase == "PracticeFailed", "Reset cannot skip course")
	exam = R.practice(Vector3.zero, now, 0)
	sample(Vector3.new(1000, 0, 0))
	check(exam.phase == "PracticeFailed", "Teleport rejected")
	check(
		R.signalAt(1) == "Green" and R.signalAt(10) == "Yellow" and R.signalAt(15) == "Red",
		"Deterministic real light"
	)
	local model = Instance.new("Model")
	model.Parent = workspace
	local body = Instance.new("Part")
	body.Name, body.Size, body.Parent = "Chassis", Vector3.new(5.5, 1, 12), model
	body.Anchored = true
	model.PrimaryPart = body
	local seat = Instance.new("VehicleSeat")
	seat.Parent = model
	local record = { car = { model = model, chassis = body, seat = seat }, throttle = 0, steer = 0 }
	E.attach(record)
	check(
		model:GetAttribute("LightsOn") == false and model:GetAttribute("BeltOn") == false,
		"Defaults"
	)
	check(E.handle(record, "Lights", 1), "Lights intention")
	E.tick(record, 1)
	local lamps = 0
	for _, v in model:GetDescendants() do
		if v:IsA("SpotLight") then
			check(v.Enabled, "Replicated light enabled")
			lamps += 1
		end
		if v:IsA("BasePart") and v ~= body and v ~= seat then
			check(
				v.Massless and not v.CanCollide and not v.CanTouch and not v.CanQuery,
				"Pure cosmetic part"
			)
		end
	end
	check(lamps == 2, "Two headlights")
	record.car.seat = { Occupant = true }
	record.throttle = -1
	body.AssemblyLinearVelocity = body.CFrame.LookVector * 12
	E.tick(record, 1.5)
	check(model:GetAttribute("BrakeOn") == true, "Brake lamps while opposing motion")
	record.throttle = 0
	E.tick(record, 1.6)
	check(model:GetAttribute("BrakeOn") == false, "Brake lamps release")
	body.AssemblyLinearVelocity = Vector3.zero
	record.car.seat = seat
	E.handle(record, "Belt", 2)
	check(model:GetAttribute("BeltOn") == true, "Belt on server")
	E.handle(record, "SignalRight", 3)
	E.tick(record, 3)
	check(model:GetAttribute("TurnSignal") == 1, "Indicator replicated")
	body.CFrame = CFrame.Angles(0, math.pi / 2, 0)
	E.tick(record, 5)
	check(model:GetAttribute("TurnSignal") == 0, "Auto cancel after turn")
	E.driverChanged(record)
	check(model:GetAttribute("BeltOn") == false, "Belt reset on driver change")
	model:Destroy()
	return { Passed = count, Storage = "No DataStore" }
end
