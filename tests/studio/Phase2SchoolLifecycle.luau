--!strict
-- Fresh isolated modules and owned instances; no real player, DataStore or physics is touched.
return function(serverRoot: any): any
	local canonical = serverRoot or game.ServerScriptService.Server
	local fixture = Instance.new("Folder")
	fixture.Name = "SchoolLifecycleFixture"
	fixture.Parent = game.ServerStorage
	canonical.game:Clone().Parent = fixture
	canonical.data:Clone().Parent = fixture
	local world = Instance.new("Folder")
	world.Name, world.Parent = "world", fixture
	canonical.world.DrivingSchoolScene:Clone().Parent = world
	local vehicles = Instance.new("Folder")
	vehicles.Name, vehicles.Parent = "vehicle", fixture
	local stub = Instance.new("ModuleScript")
	stub.Name, stub.Parent = "VehicleService", vehicles
	stub.Source = [=[--!strict
 local V: any={Record=nil,Removed=0}
 function V.get(_player: any,_kind: string): any return V.Record end
 function V.finish(_player: any,_kind: string): (boolean,string)V.Record=nil V.Removed+=1 return true,"Removed"end
 return V
 ]=]
	local passed = 0
	local function check(ok: boolean, why: string)
		assert(ok, why)
		passed += 1
	end
	local ok, result = pcall(function()
		local R = require(fixture.game.DrivingSchoolRules)
		local Vehicle = require(stub)
		local Schema = require(fixture.data.ProfileSchema)
		local Progression = require(fixture.game.Progression)
		local Quest = require(fixture.game.QuestLine)
		local cityModel = Instance.new("Model")
		cityModel.Parent = fixture
		local character = Instance.new("Model")
		character.Parent = fixture
		local humanoid = Instance.new("Humanoid")
		humanoid.Parent = character
		local model = Instance.new("Model")
		model.Parent = fixture
		local body = Instance.new("Part")
		body.Size = Vector3.new(5.5, 1, 12)
		body.CFrame = CFrame.lookAt(R.Path[6], R.Path[6] + Vector3.zAxis)
		body.Parent = model
		model:SetAttribute("BeltOn", true)
		model:SetAttribute("LightsOn", true)
		Vehicle.Record = {
			car = {
				model = model,
				chassis = body,
				seat = {
					Occupant = { Parent = character },
				},
			},
		}
		local player = { UserId = 90515, Character = character }
		local exam = R.practice(R.Path[6], os.clock() - 0.25, 0)
		exam.stage, exam.point, exam.hold = 6, 6, 1.9
		local session = { exam = exam }
		local data = Schema.new()
		local calls = 0
		local profiles = {}
		function profiles:apply(_user: number, id: string, mutation: any): (boolean, string)
			check(
				Vehicle.Record == nil and Vehicle.Removed == 1,
				"Vehicle removed BEFORE persistence response"
			)
			check(id == "license:B", "Permanent idempotent license operation")
			calls += 1
			if calls == 1 then
				mutation(data)
				return false, "OutcomeUnknown"
			end
			return true, "Replay"
		end
		local api = Progression.new({ model = cityModel, locations = {} }, profiles, function()
			return true
		end, function() end)
		api.tick(player, session, 0.2)
		task.wait()
		check(
			exam.phase == "Award" and session.exam == exam and Vehicle.Record == nil,
			"Unknown response retains award, never car"
		)
		exam.retryAt = 0
		api.tick(player, session, 0.2)
		task.wait()
		check(
			data.LicenseB and session.exam == nil and Vehicle.Removed == 1,
			"Retry confirms license without recreating vehicle"
		)
		local found = false
		for _, step in
			Quest.snapshot(data, { locations = { School = Vector3.zero, Dealer = Vector3.one } }).Quest.Chapters
		do
			if step.Id == "LicenseB" then
				found = true
			end
			if step.Id == "Bought" then
				check(found, "License quest precedes dealer")
			end
		end
		return { Passed = passed, Storage = "Isolated profile callback; no DataStore" }
	end)
	fixture:Destroy()
	assert(ok, tostring(result))
	return result
end
