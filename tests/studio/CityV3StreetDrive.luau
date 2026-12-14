--!strict
-- Server-only, temporary ModuleScript in a local Play session. Outside Rojo.
-- prepare() stages the prerequisites. sample() only observes the real controller.
local Drive = {}
local cases = {
	Historic = { Vector2.new(148, -220), Vector2.new(380, -248), 6 },
	Business = { Vector2.new(1120, 80), Vector2.new(1160, 357), 16 },
	Industrial = { Vector2.new(1790, -684), Vector2.new(1760, -438), 6 },
	Residential = { Vector2.new(245, 523), Vector2.new(615, 568), 16 },
	Private = { Vector2.new(-1540, 964), Vector2.new(-1490, 1150), 6 },
	Embankment = { Vector2.new(-1460, -1190), Vector2.new(-1050, -1202), 6 },
	Village = { Vector2.new(920, -2645), Vector2.new(680, -2680), 6 },
	BridgeTrip = { Vector2.new(-171, 152), Vector2.new(-84.42, 152), 5.5, 4 },
	TramAvenueTrip = { Vector2.new(-1900, -684), Vector2.new(2300, -684), 36.5, 0 },
}
local trials: { [Player]: any } = {}
local function live(): any
	assert(
		game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer(),
		"Server Play required"
	)
	local server = game.ServerScriptService:FindFirstChild("Server")
	assert(server and workspace:FindFirstChild("City"), "Hand-built server required")
	return server :: any
end

local function xyz(p: Vector3): { number }
	return { math.round(p.X * 100) / 100, math.round(p.Y * 100) / 100, math.round(p.Z * 100) / 100 }
end

function Drive.prepare(player: Player, district: string): any
	local server = live()
	local case: any = cases[district]
	assert(case, "Unknown district")
	local profiles = require(server.game.GameService).testProfiles()
	assert(profiles.mode == "StudioMemory", "Temporary offline memory profiles required")
	local character = player.Character
	assert(character, "Avatar not ready")
	local human = character:FindFirstChildOfClass("Humanoid")
	assert(
		human and not human.SeatPart,
		"Exit the previous vehicle using E before preparing another district"
	)
	local vehicles = require(server.vehicle.VehicleService)
	local previous = vehicles.get(player, "Personal", "volna")
	if previous then
		assert(
			previous.car.model:GetAttribute("V3DrivingFixture") == true,
			"An existing personal Volna is in use"
		)
		local ok, reason = vehicles.remove(player, "Personal", "volna")
		assert(ok, reason)
	end
	local granted, why = profiles:apply(
		player.UserId,
		"city-street-drive-license",
		function(data: any)
			data.LicenseB, data.Owned.volna = true, true
			require(server.data.GarageSchema).migrate(data)
			return true, "QA profile prepared"
		end
	)
	assert(granted, why)
	local a, b = case[1], case[2]
	local tangent = Vector3.new(b.X - a.X, 0, b.Y - a.Y).Unit
	local right = Vector3.new(-tangent.Z, 0, tangent.X)
	local start = Vector3.new(a.X, 0, a.Y) + tangent * (case[4] or 67) + right * case[3]
	player:RequestStreamAroundAsync(start, 6)
	local function ground(p: Vector3): RaycastResult
		local rp = RaycastParams.new()
		rp.FilterType = Enum.RaycastFilterType.Include
		rp.FilterDescendantsInstances = { workspace.City.Roads.CityV3, workspace.Terrain }
		rp.RespectCanCollide = true
		local hit = workspace:Raycast(p + Vector3.yAxis * 12, -Vector3.yAxis * 35, rp)
		assert(hit and hit.Material ~= Enum.Material.Water, "Ground missing")
		return hit
	end
	local floor = ground(start)
	assert(
		floor.Instance.Name == "Asphalt",
		"Expected an asphalt lane; got " .. floor.Instance:GetFullName()
	)
	local p = floor.Position + Vector3.yAxis * 2.6
	local spawned, cause = vehicles.spawn(
		player,
		"Personal",
		"volna",
		{ ParkingFrame = CFrame.lookAt(p, p + tangent) }
	)
	assert(spawned, cause)
	local vehicle = vehicles.get(player, "Personal", "volna")
	local model = vehicle.car.model
	model:SetAttribute("V3DrivingFixture", true)
	-- Walking begins on the verge, away from the car. No seating or movement
	-- after this setup is simulated by this fixture.
	local front = vehicle.car.seat.Position
	local approach = ground(Vector3.new(front.X, 0, front.Z) + right * 7).Position
	local foot = ground(Vector3.new(front.X, 0, front.Z) + right * 12 - tangent * 18).Position
		+ Vector3.yAxis * 3.5
	character:PivotTo(CFrame.lookAt(foot, Vector3.new(front.X, foot.Y, front.Z)))
	trials[player] = {
		district = district,
		tangent = tangent,
		right = right,
		start = vehicle.car.chassis.Position,
		foot = foot,
		car = vehicle,
		reset = vehicle.lastReset,
	}
	return {
		district = district,
		approach = xyz(approach),
		prompt = vehicle.car.prompt.KeyboardKeyCode.Name,
		car = xyz(vehicle.car.chassis.Position),
	}
end

function Drive.sample(player: Player): any
	live()
	local trial = trials[player]
	assert(trial and trial.car.car.model.Parent, "Prepare district first")
	local vehicle = trial.car
	local chassis = vehicle.car.chassis
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { vehicle.car.model, player.Character }
	params.RespectCanCollide = true
	local road = workspace:Raycast(chassis.Position, -Vector3.yAxis * 14, params)
	local character = player.Character
	local occupant = vehicle.car.seat.Occupant
	local delta = chassis.Position - trial.start
	return {
		district = trial.district,
		seated = occupant ~= nil and occupant.Parent == character,
		along = math.round(delta:Dot(trial.tangent) * 10) / 10,
		lateral = math.round(delta:Dot(trial.right) * 10) / 10,
		walkDistance = if character
			then math.round((character:GetPivot().Position - trial.foot).Magnitude * 10) / 10
			else 0,
		underbody = if road then road.Instance:GetFullName() else "",
		upright = chassis.CFrame.UpVector.Y,
		kmh = math.round(chassis.AssemblyLinearVelocity.Magnitude * 1.008),
		reset = vehicle.lastReset ~= trial.reset,
	}
end
return Drive
