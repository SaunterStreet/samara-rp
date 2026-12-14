--!strict
local Players = game:GetService("Players")
local Tags = game:GetService("CollectionService")
local Replicated = game:GetService("ReplicatedStorage")
local Rules = require(script.Parent.Parent.game.RaceRules)
local Vehicles = require(script.Parent.Parent.vehicle.VehicleService)
local Calendar = require(Replicated.Shared.world.WeekendCalendar)
local Text = require(Replicated.Shared.localization.Text)
local Race = {}
local blue, white, amber =
	Color3.fromRGB(39, 79, 92), Color3.fromRGB(239, 233, 207), Color3.fromRGB(228, 157, 70)
local function piece(
	parent: Instance,
	name: string,
	frame: CFrame,
	size: Vector3,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = name, true, false, false, false
	p.Size, p.CFrame, p.Color, p.Material = size, frame, color, Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end
local function arch(folder: Folder, g: Rules.Gate, index: number): CFrame
	local position = Vector3.new(g.x, g.y, g.z)
	local direction = Vector3.new(g.dx, 0, g.dz)
	-- Front surfaces face the incoming driver. The two pylons sit beyond the scoring span.
	local frame = CFrame.lookAt(position, position - direction)
	local model = Instance.new("Model")
	model.Name, model.Parent = "Gate" .. index, folder
	for _, side in { -1, 1 } do
		local post = frame * CFrame.new(side * (g.span + 0.35), 0, 0)
		piece(model, "Ballast", post * CFrame.new(0, 0.28, 0), Vector3.new(1.6, 0.56, 1.4), blue)
		piece(model, "Upright", post * CFrame.new(0, 4.1, 0), Vector3.new(0.42, 8.2, 0.56), white)
		piece(model, "Band", post * CFrame.new(0, 2.25, 0), Vector3.new(0.44, 0.7, 0.58), amber)
	end
	if index == 1 then
		-- Raised rubber chevrons are outside the tyre line and point down-course.
		for _, lane in { -1, 1 } do
			for _, wing in { -1, 1 } do
				local tail =
					frame:PointToWorldSpace(Vector3.new(lane * (g.span - 2) + wing, 0.12, -5))
				local tip = frame:PointToWorldSpace(Vector3.new(lane * (g.span - 2), 0.12, -3))
				piece(
					model,
					"Arrow",
					CFrame.lookAt((tail + tip) * 0.5, tip),
					Vector3.new(0.38, 0.1, (tail - tip).Magnitude),
					amber
				)
			end
		end
	end
	local bar = piece(
		model,
		"Header",
		frame * CFrame.new(0, 8.55, 0),
		Vector3.new(2 * g.span + 1.25, 0.84, 0.64),
		if index == 1 then blue else amber
	)
	-- A single front-facing board makes the legal direction visible before the crossing.
	local sign = piece(
		model,
		"GateFace",
		bar.CFrame * CFrame.new(0, 0.39, -0.14),
		Vector3.new(if index == 1 then 10.5 else 3.1, 2.55, 0.6),
		blue
	)
	sign:SetAttribute("Gate", index)
	Tags:AddTag(sign, "SamaraRaceGate")
	return frame
end
local function board(folder: Folder, frame: CFrame): BasePart
	local at = frame:PointToWorldSpace(Vector3.new(19, 0, -1))
	local base = CFrame.lookAt(at, frame:PointToWorldSpace(Vector3.new(0, 0, -16)))
	for _, side in { -1, 1 } do
		piece(
			folder,
			"TimingStand",
			base * CFrame.new(side * 5.1, 2.1, 0),
			Vector3.new(0.38, 4.2, 0.42),
			blue
		)
	end
	local face = piece(
		folder,
		"TimingBoard",
		base * CFrame.new(0, 4.65, 0),
		Vector3.new(12, 5.8, 0.45),
		blue
	)
	Tags:AddTag(face, "SamaraRaceBoard")
	return face
end
local function ownCar(p: Player): any?
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	local model = seat and seat:FindFirstAncestorOfClass("Model")
	if
		not h
		or h.Health <= 0
		or not model
		or model:GetAttribute("VehicleKind") ~= "Personal"
		or model:GetAttribute("DriverUserId") ~= p.UserId
	then
		return nil
	end
	local id = model:GetAttribute("CatalogId")
	if typeof(id) ~= "string" or id == "moped" then
		return nil
	end
	local r = Vehicles.get(p, "Personal", id)
	if
		not r
		or r.car.model ~= model
		or r.car.seat ~= seat
		or r.car.seat.Occupant ~= h
		or r.car.chassis.Anchored
	then
		return nil
	end
	return r.car
end
local function clear(p: Player)
	for _, id in
		{ "RaceGate", "RaceStarted", "RaceLastLap", "RaceBestLap", "RaceResultAt", "RaceNearby" }
	do
		p:SetAttribute(id, nil)
	end
end
function Race.start(folder: Folder, city: any, profiles: any, publish: any, event: any): Vector3?
	if event.id ~= "Race" then
		return nil
	end
	local school = city.registry and city.registry.School
	local course = school and Rules.course(school.path)
	if not course then
		return nil
	end
	local first: CFrame? = nil
	for i, g in course.gates do
		local f = arch(folder, g, i)
		if i == 1 then
			first = f
		end
	end
	local start = first :: CFrame
	local panel = board(folder, start)
	local best: { [number]: Rules.Entry } = {}
	local tracking: { [Player]: { car: any, sample: Rules.Sample? } } = {}
	local paid: { [number]: boolean } = {}
	local paying: { [number]: boolean } = {}
	local function award(player: Player)
		local uid = player.UserId
		if paying[uid] or paid[uid] then
			return
		end
		paying[uid] = true
		task.spawn(function()
			local ok, reason = profiles:apply(uid, "weekend:" .. event.start, function(data)
				return Rules.reward(data, event.start)
			end)
			paying[uid] = nil
			paid[uid] = ok
			if ok and reason == "WeekendCompleted" and player.Parent and folder.Parent then
				publish(player, Text.format("PX.EventDone", { amount = Text.money(240) }))
			end
		end)
	end
	local function post(player: Player, seconds: number, now: number)
		if Rules.record(best, player.UserId, player.DisplayName, seconds) then
			for i, row in Rules.ranking(best) do
				if i > 5 then
					break
				end
				panel:SetAttribute("Name" .. i, row.name)
				panel:SetAttribute("Time" .. i, row.time)
			end
			panel:SetAttribute("Revision", (panel:GetAttribute("Revision") or 0) + 1)
		end
		player:SetAttribute("RaceLastLap", seconds)
		player:SetAttribute("RaceBestLap", best[player.UserId].time)
		player:SetAttribute("RaceResultAt", now)
		player:SetAttribute("WeekendSteps", 3)
		award(player)
	end
	local function drop(p: Player)
		local old = tracking[p]
		if old then
			tracking[p] = nil
			p:SetAttribute("RaceNearby", nil)
			if old.sample and old.sample.lap then
				p:SetAttribute("RaceGate", nil)
				p:SetAttribute("RaceStarted", nil)
			end
		end
	end
	local remove = Players.PlayerRemoving:Connect(function(p)
		tracking[p] = nil
	end)
	folder.Destroying:Once(function()
		remove:Disconnect()
		for _, p in Players:GetPlayers() do
			clear(p)
		end
		table.clear(tracking)
	end)
	task.spawn(function()
		while folder.Parent do
			local utc = Calendar.now()
			if utc < event.start or utc >= event.finish then
				break
			end
			local now = workspace:GetServerTimeNow()
			for _, p in Players:GetPlayers() do
				local car = ownCar(p)
				if
					not car
					or (car.chassis.Position - start.Position).Magnitude > course.perimeter * 0.65
					or p:GetAttribute("InteriorId")
				then
					drop(p)
					continue
				end
				local rec = tracking[p]
				if not rec or rec.car ~= car then
					drop(p)
					rec = { car = car, sample = nil }
					tracking[p] = rec
				end
				local pos = car.chassis.Position
				local near = (pos - start.Position).Magnitude < 35
				if (p:GetAttribute("RaceNearby") == true) ~= near then
					p:SetAttribute("RaceNearby", if near then true else nil)
				end
				local sample, kind, elapsed =
					Rules.sample(course, rec.sample, { x = pos.X, y = pos.Y, z = pos.Z }, now)
				rec.sample = sample
				if kind then
					p:SetAttribute("RaceStarted", if sample.lap then sample.lap.start else nil)
					p:SetAttribute("RaceGate", if sample.lap then sample.lap.next else nil)
					if kind == "Finish" and elapsed then
						post(p, elapsed, now)
					elseif kind == "Reset" then
						publish(p, Text.source("Race.Restart"))
					end
				end
			end
			task.wait(0.12)
		end
	end)
	return start.Position
end
return Race
