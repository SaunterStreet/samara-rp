--!strict
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Rules = require(script.Parent.FactionRules)
local World = {}
local colors = {
	DPS = Color3.fromRGB(37, 65, 100),
	Medic = Color3.fromRGB(39, 133, 130),
	Clerk = Color3.fromRGB(85, 81, 112),
}
local function label(parent: Instance, key: string): TextLabel
	local text = Instance.new("TextLabel")
	text.Name, text.Text, text.Font =
		"RoleLabel", Text.source("Faction." .. key), Enum.Font.GothamBold
	text:SetAttribute("FactionTextKey", "Faction." .. key)
	text.Size, text.TextScaled, text.BackgroundTransparency = UDim2.fromScale(1, 1), true, 1
	text.TextColor3, text.TextStrokeTransparency = Color3.new(1, 1, 1), 0.5
	text:AddTag("FactionLocalized")
	text.Parent = parent
	return text
end
local function attached(
	parent: Instance,
	anchor: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, anchor.CFrame * offset, color
	p.Massless, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow =
		true, false, false, false, false
	p.Parent = parent
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1, weld.Parent = anchor, p, p
	return p
end
function World.uniform(player: Player, role: string?, rank: number?)
	local char = player.Character
	if not char then
		return
	end
	local old = char:FindFirstChild("FactionUniform")
	if old then
		old:Destroy()
	end
	if not role then
		return
	end
	local torso = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
	local head = char:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "FactionUniform", char
	local size = torso.Size
	local vest = attached(
		folder,
		torso,
		"ServiceVest",
		Vector3.new(size.X * 0.96, size.Y * 0.91, size.Z * 1.10),
		CFrame.new(),
		colors[role]
	)
	attached(
		folder,
		vest,
		"ReflectiveBand",
		Vector3.new(size.X * 0.97, 0.11, size.Z * 1.13),
		CFrame.new(0, -size.Y * 0.18, 0),
		Color3.fromRGB(211, 225, 210)
	)
	for i = 1, rank or 1 do
		attached(
			folder,
			vest,
			"RankBar" .. i,
			Vector3.new(0.20, 0.034, 0.025),
			CFrame.new(-size.X * 0.22, size.Y * 0.16 + i * 0.05, -vest.Size.Z / 2),
			Color3.fromRGB(246, 203, 115)
		)
	end
	local name = Instance.new("BillboardGui")
	name.Name, name.Adornee, name.Size, name.StudsOffset, name.MaxDistance =
		"DutyBadge", head, UDim2.fromOffset(144, 23), Vector3.new(0, 2.15, 0), 55
	name.Parent = folder
	label(name, role)
end
function World.livery(car: any, role: string)
	local chassis, model = car.chassis, car.model
	local floor = car.seat.CFrame.Position.Y - chassis.Position.Y
	local top = if role == "Medic" then 3.45 else 2.63
	local stripe = colors[role]
	for _, sign in { -1, 1 } do
		local p = attached(
			model,
			chassis,
			"ServicePanel",
			Vector3.new(0.065, 0.69, 4.0),
			CFrame.new(sign * chassis.Size.X * 0.48, floor + 0.48, 0.65),
			stripe
		)
		local face = Instance.new("SurfaceGui")
		face.Face, face.SizingMode, face.PixelsPerStud =
			if sign == 1 then Enum.NormalId.Right else Enum.NormalId.Left,
			Enum.SurfaceGuiSizingMode.PixelsPerStud,
			32
		face.Parent = p
		label(face, role)
		if role ~= "Clerk" then
			local lamp = attached(
				model,
				chassis,
				"ServiceLamp",
				Vector3.new(0.78, 0.36, 0.69),
				CFrame.new(sign * 0.65, top, 0),
				if sign == 1 then Color3.fromRGB(44, 112, 235) else Color3.fromRGB(222, 65, 59)
			)
			local light = Instance.new("PointLight")
			light.Name, light.Color, light.Range, light.Brightness, light.Enabled, light.Parent =
				"Beacon", lamp.Color, 12, 1.4, false, lamp
		end
	end
	if role == "Medic" then
		local seat = Instance.new("Seat")
		seat.Name, seat.Size, seat.CFrame =
			"PatientSeat",
			Vector3.new(1.6, 0.35, 1.8),
			chassis.CFrame * CFrame.new(0.95, floor, 2.3)
		seat.CanCollide, seat.CanTouch, seat.CanQuery, seat.Massless, seat.Transparency =
			false, false, false, true, 1
		seat.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = chassis, seat, seat
	end
end
function World.beacons(model: Model, enabled: boolean)
	model:SetAttribute("ServiceBeacons", enabled)
	local stamp = (model:GetAttribute("BeaconSequence") or 0) + 1
	model:SetAttribute("BeaconSequence", stamp)
	local lamps = {}
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Name == "ServiceLamp" then
			table.insert(lamps, p)
		end
	end
	task.spawn(function()
		local phase = false
		while model.Parent and model:GetAttribute("BeaconSequence") == stamp do
			for i, p in lamps do
				local on = enabled and (i == 1) == phase
				p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				local light = p:FindFirstChildOfClass("PointLight")
				if light then
					light.Enabled = on
				end
			end
			if not enabled then
				break
			end
			phase = not phase
			task.wait(0.36)
		end
	end)
end
function World.root(p: Player): BasePart?
	local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end
function World.human(p: Player): Humanoid?
	return if p.Character then p.Character:FindFirstChildOfClass("Humanoid") else nil
end
function World.driver(p: Player): (Model?, BasePart?)
	local h = World.human(p)
	local seat = h and h.SeatPart
	local m = seat and seat:FindFirstAncestorOfClass("Model")
	while m and not m:GetAttribute("VehicleKind") do
		m = m:FindFirstAncestorOfClass("Model")
	end
	if
		m
		and seat
		and seat:IsA("VehicleSeat")
		and seat.Occupant == h
		and m:GetAttribute("DriverUserId") == p.UserId
	then
		return m, m.PrimaryPart
	end
	return nil, nil
end
-- These are the public counter tops in the three authored QuarterInterior rooms.
-- The role sign sits above the work surface and faces visitors walking in from +Z.
local counters = {
	DPS = Vector3.new(8.0, 4.125, -2.65),
	Medic = Vector3.new(-8.65, 4.125, -7.10),
	Clerk = Vector3.new(-9.0, 4.125, -5.50),
}
function World.deskFrame(room: Instance?, door: BasePart, role: string): (CFrame, Vector3)
	if room and room:IsA("Model") and room:FindFirstChild("QuarterInterior") and counters[role] then
		local at = counters[role]
		return room:GetPivot() * CFrame.lookAt(at, at + Vector3.zAxis), Vector3.new(2.5, 1.05, 0.16)
	end
	local spawn = room and room:FindFirstChild("SpawnIn", true)
	return if spawn and spawn:IsA("BasePart")
		then spawn.CFrame * CFrame.new(3.7, 0.1, -6.5)
		else door.CFrame * CFrame.new(4, 0, 1),
		Vector3.new(2.2, 2.8, 0.55)
end
function World.offices(city: any, open: (Player, string) -> ()): any
	local map = {}
	local root = workspace:FindFirstChild("City")
	local doors = root and root:FindFirstChild("Doors")
	if not doors then
		return map
	end
	local rooms = workspace:FindFirstChild("Interiors")
	for role, spec in Rules.Roles do
		for _, door in doors:GetDescendants() do
			if not door:IsA("BasePart") or door:GetAttribute("InteriorId") ~= spec.Office then
				continue
			end
			local room = rooms and rooms:FindFirstChild(spec.Office)
			local frame, size = World.deskFrame(room, door, role)
			local marker = Instance.new("Part")
			marker.Name = role .. "_ServiceDesk"
			marker.Color, marker.Anchored = colors[role], true
			marker.CanCollide, marker.CanTouch = false, false
			marker.Size, marker.CFrame = size, frame
			marker.Parent = room or city.model or root
			local face = Instance.new("SurfaceGui")
			face.Face, face.Parent = Enum.NormalId.Front, marker
			label(face, role)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText =
				"FactionDesk", Text.source("Faction.Desk"), Text.source("Faction." .. role)
			prompt.RequiresLineOfSight, prompt.MaxActivationDistance, prompt.Parent =
				false, 10, marker
			prompt:SetAttribute("FactionTextKey", "Faction." .. role)
			prompt:AddTag("FactionLocalized")
			prompt.Triggered:Connect(function(p)
				local r = World.root(p)
				if r and (r.Position - marker.Position).Magnitude <= 12 then
					open(p, role)
				end
			end)
			map[role] = { Door = door, Desk = marker }
			break
		end
	end
	return map
end
function World.bays(city: any, door: BasePart): { CFrame }
	local all = {}
	for _, group in (city.registry and city.registry.SpawnFrames) or {} do
		for _, frame in group do
			if typeof(frame) == "CFrame" and math.abs(frame.Y - door.Position.Y) < 26 then
				table.insert(all, frame)
			end
		end
	end
	table.sort(all, function(a, b)
		return (a.Position - door.Position).Magnitude < (b.Position - door.Position).Magnitude
	end)
	local out = {}
	for i = 1, math.min(#all, 8) do
		if (all[i].Position - door.Position).Magnitude <= 145 then
			table.insert(out, all[i])
		end
	end
	-- Some offices have no parking marker. Use their closest authored drivable road edge.
	local graph = city.registry and city.registry.RoadGraph
	local best: Vector2? = nil
	local dir: Vector2? = nil
	local width = 0
	local distance = math.huge
	local origin = Vector2.new(door.Position.X, door.Position.Z)
	for _, edge in if graph then graph.edges else {} do
		if edge[5] or edge[4] < 15 then
			continue
		end
		local a, b =
			Vector2.new(table.unpack(graph.nodes[edge[1]])),
			Vector2.new(table.unpack(graph.nodes[edge[2]]))
		local d = b - a
		if d.Magnitude <= 1 then
			continue
		end
		local q = a + d * math.clamp((origin - a):Dot(d) / d:Dot(d), 0, 1)
		if (q - origin).Magnitude < distance then
			best, dir, width, distance = q, d.Unit, edge[4], (q - origin).Magnitude
		end
	end
	if best and dir and distance <= 150 then
		local right = Vector2.new(-dir.Y, dir.X)
		if (origin - best):Dot(right) < 0 then
			right = -right
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		local roads = workspace.City:FindFirstChild("Roads")
		params.FilterDescendantsInstances = if roads then { roads } else {}
		for _, long in { 0, 14, -14, 28, -28 } do
			local q = best + right * (width * 0.5 - 4.4) + dir * long
			local hit = workspace:Raycast(
				Vector3.new(q.X, door.Position.Y + 12, q.Y),
				Vector3.new(0, -32, 0),
				params
			)
			if hit then
				local p = hit.Position + Vector3.new(0, 2.8, 0)
				table.insert(out, CFrame.lookAt(p, p + Vector3.new(dir.X, 0, dir.Y)))
			end
		end
	end
	return out
end
return World
