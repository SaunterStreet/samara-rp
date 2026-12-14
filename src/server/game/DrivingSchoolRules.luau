--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Private answer keys and pure exam state machine. Samples are supplied by server observation.
local Rules = {}
Rules.Questions = {
	{
		Text = L10n.source("Text.350fe91f11e3"),
		Topic = L10n.source("Text.701250374395"),
		Scene = 1,
		Choices = {
			L10n.source("Text.765a74e6ad50"),
			L10n.source("Text.fa1f51eb4981"),
			L10n.source("Text.56284ecb8932"),
		},
		Answer = 2,
		Why = L10n.source("Text.6058b48adcf8"),
	},
	{
		Text = L10n.source("Text.31d122f5fe44"),
		Topic = L10n.source("Text.507fe89652b8"),
		Scene = 2,
		Choices = {
			L10n.source("Text.0e89318222e0"),
			L10n.source("Text.2b3d0bd53305"),
			L10n.source("Text.4f5e6c08c29b"),
		},
		Answer = 1,
		Why = L10n.source("Text.8d7f6b112427"),
	},
	{
		Text = L10n.source("Text.f12c16aada01"),
		Topic = L10n.source("Text.7fe2cde9638c"),
		Scene = 3,
		Choices = {
			L10n.source("Text.5fe4b1d04ee4"),
			L10n.source("Text.7a8058bd3a47"),
			L10n.source("Text.87573dccfa1a"),
		},
		Answer = 3,
		Why = L10n.source("Text.977ebca9e0c2"),
	},
	{
		Text = L10n.source("Text.f77edd3a46e9"),
		Topic = L10n.source("Text.8462ab4123ae"),
		Scene = 4,
		Choices = {
			L10n.source("Text.594cffb01f12"),
			L10n.source("Text.4064ddf22da7"),
			L10n.source("Text.dddd739a5a39"),
		},
		Answer = 2,
		Why = L10n.source("Text.d7ade68372ff"),
	},
	{
		Text = L10n.source("Text.ba73828ec9ee"),
		Topic = L10n.source("Text.7ce2b2ff4194"),
		Scene = 5,
		Choices = {
			L10n.source("Text.2b045809de45"),
			L10n.source("Text.183740da12b1"),
			L10n.source("Text.79a9b6a00a6a"),
		},
		Answer = 1,
		Why = L10n.source("Text.3f3fd6d70793"),
	},
	{
		Text = L10n.source("Text.beb7a943458d"),
		Topic = L10n.source("Text.8f30cb3b4e01"),
		Scene = 6,
		Choices = {
			L10n.source("Text.ac5e96862dc0"),
			L10n.source("Text.27d7f6d5ceda"),
			L10n.source("Text.d79cef4fb48a"),
		},
		Answer = 3,
		Why = L10n.source("Text.1f61db1e33a5"),
	},
	{
		Text = L10n.source("Text.7c22dd37452f"),
		Topic = L10n.source("Text.7738501b967f"),
		Scene = 7,
		Choices = {
			L10n.source("Text.21fbea9b53fe"),
			L10n.source("Text.90999083831e"),
			L10n.source("Text.a5fa073b122a"),
		},
		Answer = 2,
		Why = L10n.source("Text.7f2e94a16032"),
	},
	{
		Text = L10n.source("Text.a196c22c6677"),
		Topic = L10n.source("Text.54b64748b747"),
		Scene = 8,
		Choices = {
			L10n.source("Text.e17a9cb96d3b"),
			L10n.source("Text.200e85660af9"),
			L10n.source("Text.c429d324d6f3"),
		},
		Answer = 1,
		Why = L10n.source("Text.61bf7ed2862a"),
	},
	{
		Text = L10n.source("Text.d5168eedfabf"),
		Topic = L10n.source("Text.d34ff2a3e8fe"),
		Scene = 9,
		Choices = {
			L10n.source("Text.0f485445a528"),
			L10n.source("Text.70f40b725fe7"),
			L10n.source("Text.10f73ed36193"),
		},
		Answer = 3,
		Why = L10n.source("Text.8a7af06278cf"),
	},
	{
		Text = L10n.source("Text.d14c971ab6bc"),
		Topic = L10n.source("Text.f70c6c572b14"),
		Scene = 10,
		Choices = {
			L10n.source("Text.59ccc11fa18a"),
			L10n.source("Text.176675010876"),
			L10n.source("Text.34a86275b9e0"),
		},
		Answer = 2,
		Why = L10n.source("Text.9c22d44a0a10"),
	},
}
Rules.Path = {
	Vector3.new(395, 3.3, 296),
	Vector3.new(460, 3.3, 296),
	Vector3.new(460, 3.3, 315),
	Vector3.new(460, 3.3, 358),
	Vector3.new(416, 3.3, 358),
	Vector3.new(416, 3.3, 371),
}
local cityRegistry =
	require(game:GetService("ReplicatedStorage").Shared.world.CityRegistry).active()
local geometry = cityRegistry and cityRegistry.School
local function vec(a: any): Vector3
	return Vector3.new(a[1], a[2], a[3])
end
if geometry then
	Rules.Path = {}
	for _, point in geometry.path do
		table.insert(Rules.Path, vec(point))
	end
end
local normal = if geometry then vec(geometry.normal) else Vector3.zAxis
local stopLine = if geometry then vec(geometry.stopLine) else Vector3.new(460, 0, 322.5)
local signalLine = if geometry then vec(geometry.signalLine) else Vector3.new(460, 0, 348)
local signalExit = if geometry then vec(geometry.signalExit) else Vector3.new(460, 0, 356)
local bayFrame = if geometry
	then CFrame.lookAt(vec(geometry.bay), vec(geometry.bay) + vec(geometry.bayDirection))
	else CFrame.new(416, 0, 371) * CFrame.Angles(0, math.pi, 0)
local bayWidth, bayLength =
	if geometry then geometry.baySize[1] else 12, if geometry then geometry.baySize[2] else 20
local function frontDistance(
	position: Vector3,
	line: Vector3,
	forward: Vector3,
	length: number
): number
	return (position - line):Dot(normal) + math.abs(forward:Dot(normal)) * length / 2
end
Rules.Titles = {
	L10n.source("Text.64ddfdfb1c1f"),
	L10n.source("Text.7f713db9197c"),
	L10n.source("Text.ac7d403271e5"),
	L10n.source("Text.353fe0be8c46"),
	L10n.source("Text.56b08247f790"),
	L10n.source("Text.454e14170bb2"),
}
function Rules.signalAt(seconds: number): string
	local t = seconds % 20
	return if t < 9 then "Green" elseif t < 11 then "Yellow" else "Red"
end
function Rules.theoryAnswer(exam: any, index: number, choice: number): boolean
	local q = Rules.Questions[exam.question]
	if
		exam.phase ~= "Theory"
		or index ~= exam.question
		or exam.feedback
		or not q
		or not q.Choices[choice]
	then
		return false
	end
	local correct = choice == q.Answer
	exam.selectedChoice, exam.feedbackCorrect = choice, correct
	exam.errors = (exam.errors or 0) + (if correct then 0 else 1)
	exam.feedback = if correct then L10n.source("Text.305e6faf5d5a") .. q.Why else q.Why
	return true
end
function Rules.theoryNext(exam: any): boolean
	if exam.phase ~= "Theory" or not exam.feedback then
		return false
	end
	if exam.question == #Rules.Questions then
		exam.phase = if exam.errors <= 2 then "PracticeReady" else "TheoryFailed"
	else
		exam.question += 1
	end
	exam.feedback, exam.selectedChoice, exam.feedbackCorrect = nil, nil, nil
	return true
end
function Rules.practice(start: Vector3, now: number, reset: number?): any
	return {
		phase = "Practice",
		stage = 1,
		point = 1,
		points = 0,
		hold = 0,
		started = now,
		startPosition = start,
		last = start,
		lastAt = now,
		reset = reset or 0,
		cooldowns = {},
		violations = {},
	}
end
function Rules.penalty(exam: any, key: string, points: number, text: string, now: number)
	if now < (exam.cooldowns[key] or -math.huge) then
		return
	end
	exam.cooldowns[key] = now + 8
	exam.points += points
	exam.lastPenalty = text .. " · +" .. points
	table.insert(exam.violations, { Kind = key, Points = points })
end
local function flat(v: Vector3): Vector3
	return v * Vector3.new(1, 0, 1)
end
function Rules.observe(exam: any, s: any): string?
	if exam.phase ~= "Practice" then
		return nil
	end
	local previousStage, previousPoint, previousPoints = exam.stage, exam.point, exam.points
	local dt = math.clamp(s.Now - exam.lastAt, 0, 0.3)
	local delta = flat(s.Position - exam.last)
	if s.Reset ~= exam.reset or delta.Magnitude > 110 * (s.Now - exam.lastAt) + 3 then
		Rules.penalty(exam, "reset", 6, L10n.source("Text.0a24ea6ce58a"), s.Now)
	end
	if s.Seated then
		if s.Speed > 2 then
			if not s.Belt then
				Rules.penalty(exam, "belt", 1, L10n.source("Text.64ddfdfb1c1f"), s.Now)
			end
			if not s.Lights then
				Rules.penalty(exam, "lights", 1, L10n.source("Text.7f713db9197c"), s.Now)
			end
			if not exam.departed then
				exam.departed = true
				if s.Signal == 0 and exam.stage >= 4 then
					Rules.penalty(exam, "signal", 1, L10n.source("Text.1e44cf9144bf"), s.Now)
				end
			end
		end
		if s.Speed * 1.008 > 60 then
			Rules.penalty(exam, "speed", 1, L10n.source("Text.a1a4fdd8a77d"), s.Now)
		end
		if s.Sidewalk then
			Rules.penalty(exam, "sidewalk", 2, L10n.source("Text.8ce0d74b8b92"), s.Now)
		end
		if s.Hit then
			Rules.penalty(exam, "hit", 3, L10n.source("Text.bee8757da51d"), s.Now)
		end
		local target = Rules.Path[exam.point]
		if exam.stage >= 4 and target then
			local from = if exam.point == 1 then exam.startPosition else Rules.Path[exam.point - 1]
			local segment = flat(target - from)
			local offset = flat(s.Position - from)
			if segment.Magnitude > 1 then
				local t = math.clamp(offset:Dot(segment) / segment:Dot(segment), 0, 1)
				local distance = (offset - segment * t).Magnitude
				if distance > 22 and s.Speed > 2 then
					Rules.penalty(exam, "lane", 1, L10n.source("Text.24c85771ba1c"), s.Now)
				elseif s.Speed > 3 and s.Forward and s.Forward:Dot(segment.Unit) < -0.5 then
					Rules.penalty(exam, "oncoming", 1, L10n.source("Text.a0bf81f49dc4"), s.Now)
				end
			end
		end
		if s.Signal ~= 0 then
			exam.signalAt = s.Now
			-- Measure the next unannounced turn from the last indicated heading.
			-- Keeping a 41-degree checkpoint from the middle of a valid turn
			-- penalized its final steering correction after auto cancellation.
			exam.turnHeading = s.Forward
		end
		if s.Forward then
			exam.turnHeading = exam.turnHeading or s.Forward
			if exam.turnHeading:Dot(s.Forward) < 0.5 and s.Speed > 3 then
				if
					exam.stage >= 4
					and exam.stage <= 5
					and s.Now - (exam.signalAt or -math.huge) > 4
				then
					Rules.penalty(exam, "signal", 1, L10n.source("Text.4468234e9ad5"), s.Now)
				end
				exam.turnHeading = s.Forward
			end
		end
		if exam.stage == 1 and s.Belt then
			exam.stage = 2
		elseif exam.stage == 2 and s.Lights then
			exam.stage = 3
		elseif exam.stage == 3 and s.Signal ~= 0 then
			exam.stage = 4
		elseif exam.stage == 4 then
			local inside = flat(s.Position - Rules.Path[exam.point]).Magnitude
				< (if exam.point == 3 then 11 else 16)
			if inside and exam.point < 3 then
				exam.point += 1
			elseif
				inside
				and s.Speed < 0.8
				and exam.point == 3
				and s.Forward:Dot(normal) > 0.6
				and frontDistance(s.Position, stopLine, s.Forward, s.Length or 14.58) <= 3
			then
				exam.hold += dt
				if exam.hold >= 1.5 then
					exam.stage, exam.point, exam.hold = 5, 4, 0
				end
			else
				exam.hold = 0
			end
		elseif exam.stage == 5 then
			local front = frontDistance(s.Position, signalLine, s.Forward, s.Length or 14.58)
			local lastFront = frontDistance(exam.last, signalLine, s.Forward, s.Length or 14.58)
			if lastFront <= 0 and front > 0 then
				if s.SignalState == "Red" then
					Rules.penalty(exam, "red", 3, L10n.source("Text.4fb6aba0e32f"), s.Now)
				end
				-- Crossing on red costs points but never leaves the exam stuck at the light.
				exam.greenCrossed = true
			end
			if exam.greenCrossed and (s.Position - signalExit):Dot(normal) >= 0 then
				-- V2's fourth waypoint is farther beyond the signal. Skipping it
				-- made a legal exit 35 studs behind the next segment's start and
				-- immediately issued an unavoidable lane penalty.
				exam.stage, exam.point = 6, 4
			end
		elseif exam.stage == 6 then
			if
				exam.point < #Rules.Path
				and flat(s.Position - Rules.Path[exam.point]).Magnitude < 14
			then
				exam.point += 1
			end
			local forward = bayFrame:VectorToObjectSpace(s.Forward)
			local localPosition = bayFrame:PointToObjectSpace(s.Position)
			local halfWidth = math.abs(forward.X) * ((s.Length or 14.58) / 2)
				+ math.abs(forward.Z) * ((s.Width or 8.86) / 2)
			local halfLength = math.abs(forward.Z) * ((s.Length or 14.58) / 2)
				+ math.abs(forward.X) * ((s.Width or 8.86) / 2)
			-- A child parks roughly: allow a little overhang of the painted bay.
			local inBay = math.abs(localPosition.X) + halfWidth <= bayWidth / 2 + 2
				and math.abs(localPosition.Z) + halfLength <= bayLength / 2 + 3
			if
				inBay
				and s.Speed < 0.8
				and math.abs(s.Forward:Dot(bayFrame.LookVector)) > 0.7
				and s.Upright ~= false
				and s.Belt
				and s.Lights
			then
				exam.hold += dt
				if exam.hold >= 1.5 then
					exam.phase = "Award"
				end
			else
				exam.hold = 0
			end
		end
	end
	exam.last, exam.lastAt = s.Position, s.Now
	if exam.points > 8 then
		exam.phase = "PracticeFailed"
		return "Failed"
	end
	if exam.phase == "Award" then
		return "Complete"
	end
	if
		exam.stage ~= previousStage
		or exam.point ~= previousPoint
		or exam.points ~= previousPoints
	then
		return "Changed"
	end
	return nil
end
return table.freeze(Rules)
