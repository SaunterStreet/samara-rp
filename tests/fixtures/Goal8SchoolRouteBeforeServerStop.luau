--!strict

-- Temporary ordinary-client practice driver, outside Rojo. Theory, PracticeStart
-- and actual authorized seating are prerequisites, not actions of this helper.
local School = {}

function School.clientSource(): string
	return [[--!strict
local Players, Storage = game:GetService("Players"), game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local player = Players.LocalPlayer
local runId, started = Http:GenerateGUID(false), os.clock()
assert(
	workspace:GetAttribute("Goal8SchoolRouteStatus") ~= "Running",
	"Another school probe is running"
)
workspace:SetAttribute("Goal8SchoolRouteRun", runId)
workspace:SetAttribute("Goal8SchoolRouteStatus", "Running")
workspace:SetAttribute("Goal8SchoolRouteCancel", false)
local report: any = {
	Version = "Goal8SchoolRouteV1",
	RunId = runId,
	Samples = {},
	Stages = {},
	Stops = {},
	NoPoseVelocityClockOrProfileWrites = true,
	Scope = "Real ordinary client Drive/practice snapshots; no theory/seat/license fixtures; not full GUI or live DataStore acceptance",
}
local snapshot: any = nil
local listener: RBXScriptConnection? = nil
local remote: RemoteEvent? = nil
local actions: RemoteEvent? = nil
local canonical: LocalScript? = nil
local originalEnabled: boolean? = nil
local oldGui, oldMarkers = {}, {}
local character, human, car, body, seat: any = nil, nil, nil, nil, nil
local computer, touch = player.DevComputerMovementMode, player.DevTouchMovementMode
local function publicState(value: any): any
	local owned = {}
	for _, row in value.Catalog or {} do
		if row.Owned then
			table.insert(owned, row.Id)
		end
	end
	table.sort(owned)
	return {
		Balance = value.Balance,
		XP = value.Career and value.Career.XP,
		WorkSeconds = value.Career and value.Career.WorkSeconds,
		Earned = value.Career and value.Career.Earned,
		Owned = table.concat(owned, ","),
		LicenseB = value.LicenseB,
		Civic = value.Civic,
		Chapters = value.Quest and value.Quest.Chapters,
	}
end
local function brake(speed: number): number
	return if math.abs(speed) > 0.3 then -math.sign(speed) else 0
end
local function drive(throttle: number, steer: number)
	assert(remote, "Actual VehicleControl unavailable")
	remote:FireServer("Drive", math.clamp(throttle, -1, 1), math.clamp(steer, -1, 1))
end
local function alive()
	assert(
		player.Character == character
			and human.Health > 0
			and car.Parent
			and body.Parent
			and seat.Occupant == human
			and human.SeatPart == seat,
		"Original actual driver/car/SeatWeld unavailable"
	)
	assert(
		workspace:GetAttribute("Goal8SchoolRouteCancel") ~= true,
		"Operator cancelled school driver"
	)
	assert(os.clock() - started < 110, "Real practice route budget expired")
end
local success, failure = pcall(function()
	remote = Storage:WaitForChild("VehicleControl", 5) :: RemoteEvent?
	actions = Storage:WaitForChild("GameAction", 5) :: RemoteEvent?
	local stateRemote = Storage:WaitForChild("GameState", 5) :: RemoteEvent?
	assert(remote and actions and stateRemote, "Actual Bootstrap remotes required")
	listener = stateRemote.OnClientEvent:Connect(function(value: any)
		if type(value) == "table" then
			snapshot = value
		end
	end)
	actions:FireServer("Ready") -- Read-only request for the current authoritative exam snapshot.
	local readyDeadline = math.min(started + 20, os.clock() + 5)
	while not snapshot and os.clock() < readyDeadline do
		task.wait(0.05)
	end
	assert(
		snapshot
			and snapshot.Ready
			and not snapshot.LicenseB
			and snapshot.Exam
			and snapshot.Exam.Phase == "Practice",
		"Begin real practice before staging this helper; license must not already exist"
	)
	local config = require(Storage.Shared.vehicle.VehicleConfig)
	local steering = require(Storage.Shared.vehicle.VehicleSteering)
	local course = require(Storage.Shared.world.DistrictMap).Course
	assert(
		#course == 6 and snapshot.Exam.Count == 6 and snapshot.Exam.Index <= 2,
		"Start of current authored six-point practice required"
	)
	character = player.Character
	human = character and character:FindFirstChildOfClass("Humanoid")
	local vehicles = workspace:FindFirstChild("Vehicles")
	car = vehicles and vehicles:FindFirstChild("Training_" .. player.UserId)
	body, seat = car and car:FindFirstChild("Chassis"), car and car:FindFirstChild("DriverSeat")
	assert(
		character
			and human
			and human.Health > 0
			and car
			and body
			and body:IsA("BasePart")
			and seat
			and seat:IsA("VehicleSeat")
			and seat.Occupant == human
			and human.SeatPart == seat
			and car:GetAttribute("OwnerUserId") == player.UserId,
		"Seat yourself in the real authorized Training car before staging"
	)
	report.Before = publicState(snapshot)
	report.InitialExamIndex, report.InitialExamTarget =
		snapshot.Exam.Index, tostring(snapshot.Exam.Target)
	canonical = player.PlayerScripts:FindFirstChild("Client") :: LocalScript?
	assert(canonical, "Canonical Client unavailable")
	originalEnabled = canonical.Enabled
	report.OriginalEnabled = originalEnabled
	if originalEnabled then
		for _, gui in player.PlayerGui:GetChildren() do
			if
				gui.Name == "SamaraHUD"
				or gui.Name == "CityMap"
				or gui.Name == "VehicleHelp"
				or gui.Name == "InteractionPrompt"
			then
				table.insert(oldGui, gui)
			end
		end
		for _, marker in workspace:GetChildren() do
			if marker.Name == "LocalRouteMarker" then
				table.insert(oldMarkers, marker)
			end
		end
		canonical.Enabled = false -- Avoid competing zero Drive from its VehicleController.
	end
	-- Goal6's proven intermediate geometry expressed against current Map.Course.
	-- The first actual spawn/seat point comes from the server snapshot, not395/320.
	local a, b, c, stop, final =
		course[2].position,
		course[3].position,
		course[4].position,
		course[5].position,
		course[6].position
	local initial = if snapshot.Exam.Index == 1 then snapshot.Exam.Target else body.Position
	assert(typeof(initial) == "Vector3", "Actual spawn target missing")
	local points = {
		{ P = Vector3.new(initial.X, a.Y, a.Z + 19) },
		{ P = a },
		{ P = Vector3.new((a.X + b.X) / 2 + 1, a.Y, a.Z - 7) },
		{ P = b },
		{ P = Vector3.new(c.X, c.Y, b.Z + 19) },
		{ P = c },
		{ P = stop, Stop = true, ExamIndex = 5 },
		{ P = stop + Vector3.new(0, 0, 17) },
		{ P = Vector3.new(stop.X - 20, final.Y, final.Z + 17) },
		{ P = final, Stop = true, Direction = course[6].direction, ExamIndex = 6 },
	}
	report.Points = {}
	for _, point in points do
		table.insert(report.Points, {
			Position = { point.P.X, point.P.Y, point.P.Z },
			Stop = point.Stop == true,
			ExamIndex = point.ExamIndex,
		})
	end
	local index, hold, distance, minUp, last, previousTick = 1, 0, 0, 1, body.Position, os.clock()
	local lastReady, lastSample, lastStage = -math.huge, -math.huge, ""
	local waitingInitial = snapshot.Exam.Index == 1
	while os.clock() - started < 110 do
		alive()
		local now = os.clock()
		local elapsed = now - previousTick
		previousTick = now
		local speed = body.AssemblyLinearVelocity:Dot(body.CFrame.LookVector)
		local fullSpeed = body.AssemblyLinearVelocity.Magnitude
		minUp = math.min(minUp, body.CFrame.UpVector.Y)
		distance += (body.Position - last).Magnitude
		last = body.Position
		report.Distance, report.MinUp, report.RouteIndex, report.StopHold =
			distance, minUp, index, hold
		assert(minUp > 0.8, "Training car rolled during actual route")
		if snapshot.LicenseB then
			report.After = publicState(snapshot)
			for _, key in { "Balance", "XP", "WorkSeconds", "Earned", "Owned" } do
				assert(report.After[key] == report.Before[key], "Unpaid practice changed " .. key)
			end
			report.LicenseObservedFromServer = true
			break
		end
		assert(
			snapshot.Exam and snapshot.Exam.Phase == "Practice",
			"Canonical practice cancelled or changed without a license"
		)
		if now - lastReady >= 1 then
			actions:FireServer("Ready")
			lastReady = now
		end
		local phase = tostring(snapshot.Exam.Index) .. ":" .. tostring(index)
		if phase ~= lastStage then
			table.insert(report.Stages, {
				Time = now - started,
				ExamIndex = snapshot.Exam.Index,
				RouteIndex = index,
				Target = tostring(snapshot.Exam.Target),
			})
			lastStage = phase
		end
		if now - lastSample >= 0.25 then
			table.insert(report.Samples, {
				Time = now - started,
				Position = { body.Position.X, body.Position.Y, body.Position.Z },
				Speed = fullSpeed,
				ForwardSpeed = speed,
				UpY = body.CFrame.UpVector.Y,
				ExamIndex = snapshot.Exam.Index,
				RouteIndex = index,
				StopHold = hold,
			})
			if #report.Samples > 60 then
				table.remove(report.Samples, 1)
			end
			lastSample = now
		end
		if waitingInitial then
			drive(brake(speed), 0)
			if snapshot.Exam.Index >= 2 then
				waitingInitial = false
			end
		elseif index > #points then
			drive(brake(speed), 0)
		else
			local point = points[index]
			local offset =
				body.CFrame:PointToObjectSpace(Vector3.new(point.P.X, body.Position.Y, point.P.Z))
			local separation = Vector2.new(offset.X, offset.Z).Magnitude
			if point.Stop and separation < 5 then
				drive(brake(speed), 0)
				local aligned = not point.Direction
					or body.CFrame.LookVector:Dot(point.Direction) > 0.8
				if fullSpeed < 0.3 and body.CFrame.UpVector.Y > 0.9 and aligned then
					hold += math.min(elapsed, 0.1)
				else
					hold = 0
				end
				if hold >= 3.5 then
					table.insert(report.Stops, {
						Time = now - started,
						RouteIndex = index,
						ExamIndex = snapshot.Exam.Index,
						Hold = hold,
						Speed = fullSpeed,
						Aligned = aligned,
					})
					index += 1
					hold = 0
				end
			elseif not point.Stop and separation < 6 then
				index += 1
				hold = 0
			else
				hold = 0
				local angle = math.atan2(offset.X, -offset.Z)
				local desired = math.deg(
					math.atan2(
						2 * config.Wheelbase * math.sin(angle),
						math.max(7, math.min(separation, 16))
					)
				)
				local targetSpeed = if math.abs(angle) > 1
					then 4
					else math.min(9, math.max(3, separation * 0.7))
				if point.Stop then
					targetSpeed = math.min(targetSpeed, math.sqrt(10 * math.max(0, separation - 3)))
				end
				local throttle = if speed > targetSpeed + 1
					then -0.5
					else math.clamp(0.25 + (targetSpeed - speed) * 0.3, 0, 1)
				drive(throttle, steering.intentForAngle(desired, math.abs(speed), config))
			end
		end
		task.wait(0.05)
	end
	assert(
		report.LicenseObservedFromServer,
		"No authoritative license by bounded end; local waypoint completion is insufficient"
	)
end)
local cleanupOK, cleanupFailure = pcall(function()
	if remote and body and body.Parent and human and seat and seat.Occupant == human then
		local deadline = os.clock() + 3
		repeat
			local speed = body.AssemblyLinearVelocity:Dot(body.CFrame.LookVector)
			drive(brake(speed), 0)
			if body.AssemblyLinearVelocity.Magnitude < 0.5 then
				break
			end
			task.wait(0.05)
		until os.clock() >= deadline
		drive(0, 0)
	end
end)
if listener then
	listener:Disconnect()
end
if canonical and originalEnabled ~= nil then
	if originalEnabled then
		for _, gui in oldGui do
			if gui.Parent then
				gui:Destroy()
			end
		end
		for _, marker in oldMarkers do
			if marker.Parent then
				marker:Destroy()
			end
		end
	end
	canonical.Enabled = originalEnabled
end
report.ControlsRestored = canonical ~= nil and canonical.Enabled == originalEnabled
report.MovementModesUnchanged = player.DevComputerMovementMode == computer
	and player.DevTouchMovementMode == touch
report.SameCharacter = character ~= nil and player.Character == character
report.CleanupCompleted, report.CleanupFailure =
	cleanupOK and report.ControlsRestored and report.MovementModesUnchanged,
	if cleanupOK then nil else tostring(cleanupFailure)
report.Seconds, report.Failure = os.clock() - started, if success then nil else tostring(failure)
report.Passed = success
	and report.LicenseObservedFromServer
	and report.SameCharacter
	and report.CleanupCompleted
workspace:SetAttribute("Goal8SchoolRouteResult", Http:JSONEncode(report))
workspace:SetAttribute("Goal8SchoolRouteStatus", if report.Passed then "Complete" else "Failed")
script:Destroy()
]]
end

return School
