--!strict

-- Actual engine gameplay rules. Explicit fixture positions only between locations;
-- factory station transitions use Humanoid:MoveTo. No payout or license fixture.
local player = game.Players:GetPlayers()[1]
local probe = game.ServerStorage.Goal3Probe :: BindableFunction
local log = {}
local function state(): any
	return probe:Invoke(player.UserId, "State")
end
local function request(action: string, payload: string?): string
	task.wait(0.38)
	local result = probe:Invoke(player.UserId, "Request", action, payload)
	table.insert(
		log,
		{ action = action, payload = payload, result = result, balance = state().Balance }
	)
	return result
end
local function fixture(position: Vector3)
	assert(not player.Character.Humanoid.SeatPart, "Exit vehicle before business fixture")
	player.Character:PivotTo(CFrame.new(position + Vector3.new(0, 3, -5)))
end
local function walk(position: Vector3)
	local human = player.Character.Humanoid
	local target = position + Vector3.new(0, 2, -4)
	human:MoveTo(target)
	local deadline = os.clock() + 12
	while
		(player.Character.HumanoidRootPart.Position - target).Magnitude > 4
		and os.clock() < deadline
	do
		task.wait(0.1)
	end
	assert(
		(player.Character.HumanoidRootPart.Position - target).Magnitude <= 4,
		"Factory walk timed out"
	)
end
local function run()
	fixture(state().Depot)
	request("JobQuit")
	fixture(state().Factory)
	request("OpenFactory")
	request("FactoryStart")
	for _, kind in { "Sort", "Pack" } do
		fixture(state().Factory)
		local before, started = state().Balance, os.clock()
		request("FactoryTask", kind)
		assert(state().FactoryTask, "Task not created")
		local early = state().FactoryTask
		request("FactoryStep", early.Id .. "|1|" .. early.Choices[1])
		assert(state().Balance == before, "Early factory reward")
		local lastPayload = ""
		while state().FactoryTask do
			local taskData = state().FactoryTask
			walk(taskData.Target)
			task.wait(1.6)
			local choice = if kind == "Sort"
				then string.match(taskData.Title, "«(.-)»")
				else taskData.Choices[if taskData.Station == "Seal" then 2 else 1]
			assert(choice, "Choice missing")
			lastPayload = taskData.Id .. "|" .. taskData.Index .. "|" .. choice
			request("FactoryStep", lastPayload)
			if taskData.Index < taskData.Count then
				request("FactoryStep", lastPayload)
				assert(state().FactoryTask.Index == taskData.Index + 1, "Duplicate advanced task")
			end
		end
		local paid = state().Balance
		request("FactoryStep", lastPayload)
		assert(
			state().Balance == paid
				and paid - before
					== (if kind == "Sort" then state().SortingSalary else state().PackingSalary),
			"Factory duplicate payout"
		)
		table.insert(
			log,
			{ completed = kind, seconds = os.clock() - started, reward = paid - before }
		)
	end
	fixture(state().Factory)
	request("FactoryQuit")
	fixture(state().Dealer)
	request("OpenDealer")
	fixture(state().School)
	request("OpenSchool")
	request("TutorialNext")
	assert(state().Tutorial == nil, "Tutorial did not complete")
	request("TheoryStart")
	request("PracticeCancel")
	assert(state().Exam.Phase == "Theory", "Cancel bypassed theory")
	request("PracticeStart")
	assert(state().Exam.Phase == "Theory" and not state().LicenseB, "Practice bypassed theory")
	local wrong = request("TheoryAnswer", "1:1")
	assert(state().Exam.Index == 1 and state().Exam.Feedback ~= nil, "Wrong answer advanced exam")
	table.insert(log, { wrongAnswerExplanation = wrong })
	for i, answer in { 2, 1, 3, 2, 1, 3 } do
		request("TheoryAnswer", i .. ":" .. answer)
	end
	assert(state().Exam.Phase == "PracticeReady" and not state().LicenseB, "Theory issued license")
	request("PracticeStart")
	assert(state().Exam.Phase == "Practice", "Practice missing")
	return { log = log, state = state(), profile = probe:Invoke(player.UserId, "Profile") }
end
task.spawn(function()
	local ok, result = pcall(run)
	game.ServerStorage:SetAttribute(
		"Goal4Business",
		game:GetService("HttpService")
			:JSONEncode({ ok = ok, result = result, log = if not ok then log else nil })
	)
end)
