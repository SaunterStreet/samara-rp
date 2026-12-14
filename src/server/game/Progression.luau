--!strict
local Factions = require(script.Parent.FactionService)
local WorkChoice = require(game:GetService("ReplicatedStorage").Shared.civic.WorkChoice)

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Private rulebook. Clients receive the current question/task, never answer keys or rewards to apply.
local HttpService = game:GetService("HttpService")
local Vehicles = require(script.Parent.Parent.vehicle.VehicleService)
local Config = require(script.Parent.GameConfig)
local News = require(script.Parent.NewsRules)
local NewsService = require(script.Parent.NewsService)
local Career = require(script.Parent.CareerRules)
local Gate = require(script.Parent.OperationGate)
local Civic = require(script.Parent.CivicProgression)
local Progression = {}
local School = require(script.Parent.DrivingSchoolRules)
local CourierQuest = require(script.Parent.CourierQuest)
local SchoolScene = require(script.Parent.Parent.world.DrivingSchoolScene)
local tutorial = {
	{
		L10n.source("Text.4c7a98edafd4"),
		L10n.source("Text.8ca660e7688f"),
		"Depot",
	},
	{
		L10n.source("Text.156eabd99d19"),
		L10n.source("Text.7cadd7b31bd9"),
		"Depot",
	},
	{
		L10n.source("Text.1c0e320451e8"),
		L10n.source("Text.ff8511dcf8e1"),
		"Depot",
	},
	{
		L10n.source("Text.bf523305b9e7"),
		L10n.source("Text.af4e2ecec257"),
		"Depot",
	},
	{
		L10n.source("Text.12cf07399fed"),
		L10n.source("Text.0d4410bb7061"),
		"Factory",
	},
	{
		L10n.source("Text.3345c5b011e0"),
		L10n.source("Text.f9c31b58e194") .. Config.CarPrice .. L10n.source("Text.e2426cf193d8"),
		"Dealer",
	},
	{
		L10n.source("Text.a5d4d7e6a4ec"),
		L10n.source("Text.2967d22eb13c"),
		"School",
	},
}

function Progression.new(city: any, profiles: any, near: any, notify: any): any
	NewsService.start()
	local api = {}
	local function advance(session: any, step: number)
		if session.tutorial == step then
			session.tutorial += 1
		end
	end
	function api.event(session: any, name: string)
		local expected = {
			OpenDepot = 2,
			JobStart = 3,
			Delivered = 4,
			OpenFactory = 5,
			OpenDealer = 6,
			OpenSchool = 7,
		}
		local step = expected[name]
		if step then
			advance(session, step)
		end
	end
	function api.snapshot(session: any, data: any): any
		local result: any = {
			CityNews = News.snapshot(),
			LicenseB = data ~= nil and data.LicenseB == true,
			Factory = city.locations.Factory,
			School = city.locations.School,
		}
		if session.tutorial and not (data and data.TutorialDone) then
			local tip = tutorial[session.tutorial]
			if tip then
				result.Tutorial = {
					Step = session.tutorial,
					Total = #tutorial,
					Title = tip[1],
					Text = tip[2],
					Target = city.locations[tip[3]],
				}
			else
				result.Tutorial = {
					Step = 8,
					Total = 7,
					Title = L10n.source("Text.9e84de0d498e"),
					Text = L10n.source("Text.8abda1aeb5a8"),
				}
			end
		end
		local taskData = session.factoryTask
		if taskData then
			local step = taskData.steps[taskData.index]
			result.FactoryTask = {
				Id = taskData.id,
				Kind = taskData.kind,
				Index = taskData.index,
				Count = #taskData.steps,
				Title = step.title,
				Target = city.stations[step.station],
				Station = step.station,
				Choices = step.choices,
				Salary = Career.quote(
					if data then data.Career.XP else 0,
					"Factory" .. taskData.kind,
					0,
					data and data.Career.Operations
				),
				PayText = Career.payText(
					if data then data.Career.XP else 0,
					"Factory" .. taskData.kind,
					data and data.Career.Operations
				),
			}
		end
		local exam = session.exam
		if exam then
			result.Exam = {
				Phase = exam.phase,
				Errors = exam.errors or 0,
				Points = exam.points or 0,
				Feedback = exam.feedback,
				Penalty = exam.lastPenalty,
			}
			if exam.phase == "Theory" then
				local q = School.Questions[exam.question]
				result.Exam.Index, result.Exam.Count = exam.question, #School.Questions
				result.Exam.Question, result.Exam.Choices, result.Exam.Scene =
					q.Text, q.Choices, q.Scene
				result.Exam.Topic = q.Topic
				if exam.feedback then
					result.Exam.SelectedChoice, result.Exam.CorrectChoice =
						exam.selectedChoice, q.Answer
					result.Exam.FeedbackCorrect = exam.feedbackCorrect
				end
			elseif exam.phase == "Practice" then
				result.Exam.Index, result.Exam.Count = exam.stage, 6
				result.Exam.Title = School.Titles[exam.stage]
				if exam.stage == 6 and exam.point < #School.Path then
					result.Exam.Title = L10n.source("Text.a8b50b7b976f")
				end
				result.Exam.Target = if exam.stage <= 3
					then exam.startPosition
					else School.Path[exam.point]
				result.Exam.Route = {}
				if exam.stage >= 4 then
					for i = exam.point, #School.Path do
						table.insert(result.Exam.Route, School.Path[i])
					end
				end
			elseif exam.phase == "PracticeReady" then
				result.Exam.Title = L10n.source("Text.3d24bfe1110c")
			elseif exam.phase == "TheoryFailed" then
				result.Exam.Title = L10n.source("Text.7d028c348af4")
			elseif exam.phase == "PracticeFailed" then
				result.Exam.Title = L10n.source("Text.73dddb7442e5")
			elseif exam.phase == "Award" then
				result.Exam.Title = L10n.source("Text.3836d0ff49ab")
			end
		end
		return result
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if action == "TutorialNext" then
			if session.tutorial == 1 then
				session.tutorial = 2
				return L10n.source("Text.b56db6b13220")
			end
			if session.tutorial ~= 8 then
				return L10n.source("Text.c87db6c9a820")
			end
			action = "TutorialSkip"
		end
		if action == "TutorialSkip" then
			local ok, reason = profiles:apply(player.UserId, "tutorial:done", function(data)
				data.TutorialDone = true
				return true, "TutorialDone"
			end)
			if ok then
				session.tutorial = nil
				return L10n.source("Text.50dbd1228f4d")
			end
			return reason
		end
		if action == "FactoryStart" then
			if not near(player, city.locations.Factory, 16) then
				return "TooFar"
			end
			if
				session.job
				or session.occupation
				or session.transportJob
				or session.taxiRequestId
				or session.transitRide
			then
				return L10n.source("Text.18cff9f103c2")
			end
			session.factoryJob = true
			return L10n.source("Text.d0d12a9a0f30")
		elseif action == "FactoryQuit" then
			if not near(player, city.locations.Factory, 16) then
				return "TooFar"
			end
			session.factoryJob, session.factoryTask = false, nil
			return L10n.source("Text.612803347e40")
		elseif action == "FactoryTask" then
			if not session.factoryJob then
				return L10n.source("Text.3b80ec7f71b0")
			end
			if not near(player, city.locations.Factory, 16) then
				return "TooFar"
			end
			if session.factoryTask then
				return L10n.source("Text.a02d2f50c78c")
			end
			local steps = {}
			if payload == "Sort" then
				local sequence = {
					L10n.source("Text.66d12fb99282"),
					L10n.source("Text.21b4d916f326"),
					L10n.source("Text.a4bb19e1436f"),
					L10n.source("Text.66d12fb99282"),
				}
				local shift = session.counter % 3
				for i = 1, 4 do
					local color = sequence[((i + shift - 1) % 4) + 1]
					table.insert(steps, {
						station = if i % 2 == 1 then "SortA" else "SortB",
						title = L10n.source("Text.9caa9d9c5132") .. color .. L10n.source(
							"Text.b4e0e3d199a3"
						),
						choices = {
							L10n.source("Text.21b4d916f326"),
							L10n.source("Text.a4bb19e1436f"),
							L10n.source("Text.66d12fb99282"),
						},
						answer = color,
					})
				end
			elseif payload == "Pack" then
				steps = {
					{
						station = "Blank",
						title = L10n.source("Text.15d9c8866d80"),
						choices = { L10n.source("Text.5fe2932640ee") },
						answer = L10n.source("Text.5fe2932640ee"),
					},
					{
						station = "Fold",
						title = L10n.source("Text.2d032c8977d4"),
						choices = {
							L10n.source("Text.560e3b601fd2"),
							L10n.source("Text.e3ad042250d9"),
						},
						answer = L10n.source("Text.560e3b601fd2"),
					},
					{
						station = "Seal",
						title = L10n.source("Text.16e9bac08e4f"),
						choices = {
							L10n.source("Text.16756678c8b8"),
							L10n.source("Text.6545a7cb326a"),
						},
						answer = L10n.source("Text.6545a7cb326a"),
					},
					{
						station = "Dispatch",
						title = L10n.source("Text.02e569b4314d"),
						choices = { L10n.source("Text.a9601a418e45") },
						answer = L10n.source("Text.a9601a418e45"),
					},
				}
			else
				return "InvalidRequest"
			end
			session.counter += 1
			session.factoryTask = {
				id = HttpService:GenerateGUID(false),
				kind = payload,
				index = 1,
				steps = steps,
				last = os.clock(),
				activeSeconds = 0,
				inspectionSeconds = 0,
				salary = if payload == "Sort" then Config.SortingSalary else Config.PackingSalary,
			}
			session.factoryTask.economy =
				Gate.begin("Factory" .. payload, city.locations.Factory, os.clock())
			return L10n.source("Text.456aaee7a3e8")
		elseif action == "FactoryStep" then
			local current = session.factoryTask
			if not current then
				return L10n.source("Text.c68ec7d36130")
			end
			local id, index, choice = string.match(payload or "", "^([^|]+)|(%d+)|(.+)$")
			if id ~= current.id or tonumber(index) ~= current.index then
				return "WrongOrder"
			end
			local step = current.steps[current.index]
			choice = WorkChoice.resolve(choice, "Factory", step.choices)
			local human = if player.Character
				then player.Character:FindFirstChildOfClass("Humanoid")
				else nil
			if not human or human.SeatPart or not near(player, city.stations[step.station], 8) then
				return "TooFar"
			end
			if current.inspectionSeconds < 2 then
				Gate.reject(current.economy, os.clock(), player.UserId, "inspection-too-fast")
				return L10n.source("Text.10da07ef80db")
			end
			if choice ~= step.answer then
				return L10n.source("Text.e2b973e99394")
			end
			if
				not Gate.step(
					current.economy,
					city.stations[step.station],
					os.clock(),
					2,
					player.UserId
				)
			then
				return L10n.source("Text.d8062cd77575")
			end
			if current.index < #current.steps then
				Gate.advance(current.economy, city.stations[step.station], os.clock())
				current.inspectionSeconds = 0
				current.index += 1
				current.last = os.clock()
				return L10n.source("Text.2bfbc74518bc")
			end
			if not Gate.ready(current.economy, os.clock(), player.UserId) then
				return L10n.source("Text.8ee35d7c8270")
			end
			current.finalizedSeconds = current.finalizedSeconds
				or math.min(120, math.floor(current.activeSeconds))
			local ok, reason = profiles:apply(
				player.UserId,
				"factory:" .. current.id,
				function(data)
					current.paid = Career.applyOperation(data, "Factory" .. current.kind)
					Civic.event(data, "FactoryPaid")
					return true, "FactoryPaid"
				end
			)
			if ok then
				session.factoryTask = nil
				return L10n.source("Text.f34ae339d416")
					.. tostring(current.paid or 0)
					.. L10n.source("Text.0ea04171ab1a")
			end
			return reason
		elseif action == "TheoryStart" then
			if CourierQuest.shift(session) then
				return L10n.source("Text.4b7597413dc3")
			end
			if not near(player, city.locations.School, 16) then
				return "TooFar"
			end
			if
				session.exam and (session.exam.phase == "Practice" or session.exam.phase == "Award")
			then
				return L10n.source("Text.620917a5debd")
			end
			session.exam = { phase = "Theory", question = 1, errors = 0 }
			return L10n.source("Text.ed87dbbf162a")
		elseif action == "TheoryAnswer" then
			local exam = session.exam
			if not exam or exam.phase ~= "Theory" then
				return L10n.source("Text.553e199534a4")
			end
			if not near(player, city.locations.School, 16) then
				return "TooFar"
			end
			if type(payload) ~= "string" then
				return "InvalidRequest"
			end
			local index, answer = payload:match("^(%d+):(%d+)$")
			if
				not index
				or not answer
				or not School.theoryAnswer(
					exam,
					tonumber(index) :: number,
					tonumber(answer) :: number
				)
			then
				return "InvalidRequest"
			end
			return exam.feedback
		elseif action == "TheoryNext" then
			if not near(player, city.locations.School, 16) then
				return "TooFar"
			end
			local exam = session.exam
			if not exam or not School.theoryNext(exam) then
				return "InvalidRequest"
			end
			return if exam.phase == "TheoryFailed"
				then L10n.source("Text.7586ea983a50")
				else L10n.source("Text.db4f72b73f6f")
		elseif action == "PracticeStart" then
			if not near(player, city.locations.School, 16) then
				return "TooFar"
			end
			if
				session.job
				or session.factoryJob
				or session.occupation
				or session.transportJob
				or session.taxiRequestId
				or session.transitRide
			then
				return L10n.source("Text.e8fb1f187397")
			end
			if
				not session.exam
				or (
					session.exam.phase ~= "PracticeReady"
					and session.exam.phase ~= "PracticeFailed"
				)
			then
				return L10n.source("Text.b680e1d69edb")
			end
			local ok, reason = Vehicles.spawn(player, "Training")
			if not ok then
				return reason
			end
			local car = Vehicles.get(player, "Training").car
			session.exam = School.practice(
				car.chassis.Position,
				os.clock(),
				car.model:GetAttribute("ResetSerial")
			)
			return L10n.source("Text.fc8e7c6e598f")
		elseif action == "PracticeCancel" then
			if session.exam and session.exam.phase == "Award" then
				return L10n.source("Text.9cc9595b9fad")
			end
			if
				session.exam
				and session.exam.phase ~= "Practice"
				and session.exam.phase ~= "PracticeFailed"
				and session.exam.phase ~= "Award"
			then
				return L10n.source("Text.37a973ab06b7")
			end
			local ok, reason = Vehicles.finish(player, "Training")
			if not ok then
				return reason
			end
			if session.exam then
				session.exam = { phase = "PracticeReady" }
			end
			return L10n.source("Text.5f3abdda907e")
		end
		return nil
	end
	local scene = city.model or workspace:FindFirstChild("SamaraDistrict")
	local function issueLicense(player: Player, session: any, exam: any)
		if session.busy or os.clock() < (exam.retryAt or 0) then
			return
		end
		session.busy = true
		exam.retryAt = os.clock() + 3
		task.spawn(function()
			local clerk = Factions.reviewDocument(player, "Licence")
			if not player.Parent or session.exam ~= exam or exam.phase ~= "Award" then
				session.busy = false
				return
			end
			local ok, reason = profiles:apply(player.UserId, "license:B", function(data)
				data.LicenseB = true
				Civic.event(data, "LicenseB")
				return true, "LicenseIssued"
			end)
			if session.exam == exam and ok then
				session.exam = nil
				if reason ~= "Replayed" then
					Factions.completedDocument(clerk, player, "Licence")
				end
			end
			session.busy = false
			notify(player, if ok then L10n.source("Text.99b850a2b130") else reason)
		end)
	end
	function api.tick(player: Player, session: any, _dt: number)
		local signal = if scene then SchoolScene.signal(scene) else "Red"
		local exam = session.exam
		if not exam or session.busy then
			return
		end
		if exam.phase == "Award" then
			issueLicense(player, session, exam)
			return
		end
		if exam.phase ~= "Practice" then
			return
		end
		local vehicle = Vehicles.get(player, "Training")
		if not vehicle then
			session.exam = { phase = "PracticeReady" }
			notify(player, L10n.source("Text.380593676c20"))
			return
		end
		local body = vehicle.car.chassis
		local model = vehicle.car.model
		local seated = vehicle.car.seat.Occupant
			and vehicle.car.seat.Occupant.Parent == player.Character
		local speed = (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not human or human.Health <= 0 then
			Vehicles.finish(player, "Training")
			session.exam = { phase = "PracticeFailed", points = exam.points }
			notify(player, L10n.source("Text.0f3f208b61a5"))
			return
		end
		local ray = RaycastParams.new()
		ray.FilterType = Enum.RaycastFilterType.Exclude
		ray.FilterDescendantsInstances = { model, player.Character :: Model }
		local ground = workspace:Raycast(body.Position, Vector3.new(0, -8, 0), ray)
		local sidewalk = ground ~= nil
			and (
				ground.Material == Enum.Material.Pavement
				or ground.Instance.Name:lower():find("sidewalk", 1, true) ~= nil
			)
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { model, player.Character :: Model }
		local hit = false
		if (exam.speed or 0) > 3 then
			for _, p in
				workspace:GetPartBoundsInBox(
					body.CFrame,
					body.Size + Vector3.new(0.8, 0.6, 0.8),
					overlap
				)
			do
				if
					p.CanCollide
					and p.Position.Y + p.Size.Y / 2 > body.Position.Y - 0.2
					and ((exam.speed or 0) - speed > 2 or speed > 6)
				then
					hit = true
					break
				end
			end
		end
		exam.speed = speed
		local pointsBefore = exam.points
		local change = School.observe(exam, {
			Now = os.clock(),
			Position = body.Position,
			Speed = speed,
			Forward = body.CFrame.LookVector,
			Width = model:GetAttribute("VisualEnvelopeWidth"),
			Length = model:GetAttribute("VisualEnvelopeLength"),
			Upright = body.CFrame.UpVector.Y > 0.9,
			Seated = seated == true,
			Belt = model:GetAttribute("BeltOn") == true,
			Lights = model:GetAttribute("LightsOn") == true,
			Signal = model:GetAttribute("TurnSignal") or 0,
			SignalState = signal,
			Reset = model:GetAttribute("ResetSerial") or 0,
			Hit = hit,
			Sidewalk = sidewalk,
		})
		if change == "Complete" then
			Vehicles.finish(player, "Training")
			issueLicense(player, session, exam)
		elseif change == "Failed" then
			Vehicles.finish(player, "Training")
			notify(player, L10n.source("Text.e84308d3c19d"))
		elseif change == "Changed" then
			notify(
				player,
				if exam.points > pointsBefore
					then exam.lastPenalty
					else if exam.stage == 6 and exam.point < #School.Path
						then L10n.source("Text.a8b50b7b976f")
						else School.Titles[exam.stage]
			)
		end
	end
	return api
end

return Progression
