--!strict
-- Edit: TransitWorld.install(workspace.City, workspace.Palette, decodedTransitNetwork)
local World = {}
local steel = Color3.fromRGB(89, 97, 100)
local stone = Color3.fromRGB(149, 146, 136)
local timber = Color3.fromRGB(138, 108, 73)
local cream = Color3.fromRGB(247, 240, 218)
local navy = Color3.fromRGB(40, 65, 72)
local up = Vector3.yAxis
local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end
local function vec(p: any, y: number): Vector3
	return Vector3.new(p[1], y, p[2])
end
local function part(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	c: Color3,
	material: Enum.Material,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Name, p.CFrame, p.Size, p.Color, p.Material = name, cf, size, c, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, solid == true, false, solid == true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function beam(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	width: number,
	height: number,
	c: Color3,
	material: Enum.Material
): Part?
	if (b - a).Magnitude < 0.05 then
		return nil
	end
	return part(
		parent,
		name,
		CFrame.lookAt((a + b) * 0.5, b),
		Vector3.new(width, height, (b - a).Magnitude),
		c,
		material
	)
end
local function triangle(parent: Instance, points: any, color: Color3)
	local a, b, c = vec(points[1], 0.75), vec(points[2], 0.75), vec(points[3], 0.75)
	if (c - a).Magnitude > (a - b).Magnitude then
		b, c = c, b
	end
	if (b - c).Magnitude > (a - b).Magnitude then
		a, c = c, a
	end
	local ab = (b - a).Unit
	local foot = a + ab * (c - a):Dot(ab)
	local h = c - foot
	if h.Magnitude < 0.05 then
		return
	end
	for _, p in { a, b } do
		local leg = p - foot
		if leg.Magnitude < 0.05 then
			continue
		end
		local w = Instance.new("WedgePart")
		w.Name, w.Size = "Ballast", Vector3.new(0.36, h.Magnitude, leg.Magnitude)
		-- A WedgePart's tall edge is at local +Z. Its base leg points towards -Z.
		local back = -leg.Unit
		w.CFrame = CFrame.fromMatrix(foot + (h + leg) * 0.5, h.Unit:Cross(back), h.Unit, back)
		w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch = true, true, true, false
		w.Color, w.Material = color, Enum.Material.Pebble
		w.Parent = parent
	end
end
local function template(palette: Instance): Instance
	local library = game.ServerStorage:FindFirstChild("TramBuilder")
	return (library and library:FindFirstChild("T6_Straight", true))
		or assert(palette:FindFirstChild("T6_Straight", true), "T6_Straight")
end
local function track(parent: Instance, kit: Instance, visual: any)
	parent:SetAttribute("BallastRevision", 2)
	local rail = kit:FindFirstChild("Rail", true)
	local bed = kit:FindFirstChild("Ballast", true)
	local color = if rail and rail:IsA("BasePart")
		then rail.Color
		else Color3.fromRGB(120, 122, 119)
	local ballast = if bed and bed:IsA("BasePart") then bed.Color else Color3.fromRGB(115, 111, 103)
	for _, tri in visual.bed do
		triangle(parent, tri, ballast)
	end
	for _, line in visual.rails do
		for i = 2, #line do
			beam(
				parent,
				"Rail",
				vec(line[i - 1], 1.07),
				vec(line[i], 1.07),
				0.38,
				0.22,
				color,
				Enum.Material.Metal
			)
		end
	end
	for _, line in visual.main do
		for i = 2, #line do
			beam(
				parent,
				"T6Wire",
				vec(line[i - 1], 18.6),
				vec(line[i], 18.6),
				0.12,
				0.12,
				steel,
				Enum.Material.Metal
			)
		end
	end
end
local function contacts(parent: Instance, visual: any)
	for _, line in visual.trolley do
		for i = 2, #line do
			local a, b = vec(line[i - 1], 19.4), vec(line[i], 19.4)
			if (a - b).Magnitude < 0.05 then
				continue
			end
			local n = (b - a).Unit:Cross(up) * 1.55
			for _, side in { -1, 1 } do
				beam(
					parent,
					"ContactWire",
					a + n * side,
					b + n * side,
					0.12,
					0.12,
					steel,
					Enum.Material.Metal
				)
			end
		end
	end
	for _, r in visual.poles do
		local top = Vector3.new(r[3], r[5] + 0.5, r[4])
		local wire = Vector3.new(r[1], r[5] + 0.22, r[2])
		part(
			parent,
			"Mast",
			CFrame.new(top.X, top.Y * 0.5, top.Z),
			Vector3.new(0.45, top.Y, 0.45),
			steel,
			Enum.Material.Metal
		)
		beam(parent, "Cantilever", top, wire, 0.19, 0.19, steel, Enum.Material.Metal)
	end
end
local function sign(parent: Instance, base: CFrame, title: string, lines: string)
	local face =
		part(parent, "Timetable", base, Vector3.new(7.2, 2.65, 0.32), navy, Enum.Material.Metal)
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local surface = Instance.new("SurfaceGui")
		surface.Name, surface.Face, surface.SizingMode, surface.PixelsPerStud =
			"Schedule", side, Enum.SurfaceGuiSizingMode.PixelsPerStud, 54
		surface.LightInfluence = 0.12
		surface.MaxDistance = 115
		surface.Parent = face
		for i, t in { title, lines } do
			local text = Instance.new("TextLabel")
			text.Name, text.Text, text.Font, text.TextScaled =
				if i == 1 then "StopName" else "Lines", t, Enum.Font.GothamMedium, true
			text.Size = UDim2.fromScale(0.94, if i == 1 then 0.46 else 0.37)
			text.Position = UDim2.fromScale(0.03, if i == 1 then 0.05 else 0.55)
			text.TextColor3, text.BackgroundTransparency = cream, 1
			text.Parent = surface
		end
	end
end
local function platform(parent: Instance, id: string, stop: any, numbers: { string })
	local group = folder(parent, id)
	group:SetAttribute("TransitStopId", id)
	local at = vec(stop.at, if stop.rail then 1.08 else 1.62)
	local direction = vec(stop.dir, 0).Unit
	-- Local +X follows the kerb. Local +Z points away from the passenger doors.
	local away = (at - vec(stop.road, at.Y)).Unit
	local frame = CFrame.fromMatrix(at, direction, up, away)
	local original = stop.rail and id:match("^T_%d") ~= nil
	if not original then
		local length = if stop.rail then 48 else 28
		-- Road stops sit on the existing footpath. Only a tram reservation gets
		-- a new solid platform. The pedestrian waiting area stays open at both ends.
		if stop.rail then
			part(
				group,
				"Platform",
				frame * CFrame.new(0, -0.15, 1.1),
				Vector3.new(length, 0.62, 6.0),
				stone,
				Enum.Material.Concrete,
				true
			)
		end
		for _, x in { -6.4, 6.4 } do
			part(
				group,
				"ShelterPost",
				frame * CFrame.new(x, 3.35, 3.9),
				Vector3.new(0.24, 6.7, 0.24),
				steel,
				Enum.Material.Metal
			)
		end
		part(
			group,
			"Canopy",
			frame * CFrame.new(0, 6.7, 2.15) * CFrame.Angles(math.rad(3), 0, 0),
			Vector3.new(15, 0.29, 5.7),
			Color3.fromRGB(83, 110, 108),
			Enum.Material.Metal
		)
		part(
			group,
			"Bench",
			frame * CFrame.new(-1, 1.45, 2.55),
			Vector3.new(8, 0.34, 1.55),
			timber,
			Enum.Material.Wood,
			true
		)
		part(
			group,
			"Backrest",
			frame * CFrame.new(-1, 2.28, 3.25),
			Vector3.new(8, 0.85, 0.22),
			timber,
			Enum.Material.Wood
		)
		for _, x in { -3.8, 1.8 } do
			part(
				group,
				"BenchLeg",
				frame * CFrame.new(x, 0.73, 2.55),
				Vector3.new(0.34, 1.4, 0.7),
				steel,
				Enum.Material.Metal
			)
		end
		part(
			group,
			"LitterBin",
			frame * CFrame.new(9.8, 1, 2.7),
			Vector3.new(1.4, 1.85, 1.3),
			navy,
			Enum.Material.Metal
		)
		part(
			group,
			"BinLid",
			frame * CFrame.new(9.8, 2, 2.85),
			Vector3.new(1.5, 0.16, 0.99),
			steel,
			Enum.Material.Metal
		)
	end
	local post = if original then 21 else -10.5
	part(
		group,
		"TimetablePost",
		frame * CFrame.new(post, 3.4, 2.9),
		Vector3.new(0.30, 6.8, 0.30),
		steel,
		Enum.Material.Metal
	)
	table.sort(numbers)
	sign(group, frame * CFrame.new(post, 6.2, 2.9), stop.name, table.concat(numbers, "  "))
	group:SetAttribute("BoardingPosition", vec(stop.board or stop.at, stop.height or at.Y))
end
local function switches(parent: Instance, rows: any)
	for _, row in rows do
		local item = folder(parent, row.id)
		local at = vec(row.at, 1.225)
		local u = vec(row.dir, 0).Unit
		local n = u:Cross(up)
		local a = at + n * 2.2
		local b = a + u * 12
		local branch = vec(row.branch[2], at.Y) + n * 2.1
		local blade = assert(beam(item, "Blade", a, b, 0.24, 0.12, steel, Enum.Material.Metal))
		item:SetAttribute("At", at)
		item:SetAttribute("Direction", u)
		item:SetAttribute("BranchLine", row.line)
		item:SetAttribute("BranchLines", table.concat(row.lines or { row.line }, ","))
		item:SetAttribute("StraightFrame", blade.CFrame)
		item:SetAttribute("BranchFrame", CFrame.lookAt(a + (branch - a).Unit * 6, branch))
		part(
			item,
			"PointMachine",
			CFrame.lookAt(at + n * 4.5, at + n * 4.5 + u),
			Vector3.new(1.2, 0.65, 3.4),
			steel,
			Enum.Material.Metal
		)
	end
end
local function parked(parent: Instance, palette: Instance, positions: any)
	local vehicles = palette:FindFirstChild("Vehicles")
	local source = vehicles
		and (vehicles:FindFirstChild("In_Tatran_3_Reworked") or vehicles:FindFirstChild("Tatran_3"))
	if not source or not source:IsA("Model") then
		return
	end
	for i, p in positions do
		local clone = source:Clone()
		clone.Name = "ParkedTram" .. i
		for _, v in clone:GetDescendants() do
			if v:IsA("BasePart") then
				v.Anchored = true
				v.CanCollide = false
				v.CanTouch = false
				v.CanQuery = false
			end
		end
		local box, size = clone:GetBoundingBox()
		local relative = clone:GetPivot():ToObjectSpace(box)
		clone:PivotTo(CFrame.new(p[1], 1.22 + size.Y / 2, p[2] - 23) * relative:Inverse())
		clone.Parent = parent
	end
end
function World.install(city: Instance, palette: Instance, data: any): any
	assert(not game:GetService("RunService"):IsRunning(), "Edit only")
	assert(data.lines.Tram4 and data.visual.bed and data.stops, "Incomplete route bake")
	local network = Instance.new("Folder")
	network.Name = "TransitNetwork"
	local ok, err = pcall(function()
		track(folder(network, "Tracks"), template(palette), data.visual)
		contacts(folder(network, "Contacts"), data.visual)
		switches(folder(network, "Switches"), data.junctions)
		parked(folder(network, "Depot"), palette, data.depot)
		local platforms = folder(network, "Stops")
		local numbers: any = {}
		for _, r in data.lines do
			for _, id in r.stops do
				numbers[id] = numbers[id] or {}
				table.insert(numbers[id], "№" .. r.number)
			end
		end
		for id, stop in data.stops do
			platform(platforms, id, stop, numbers[id])
		end
		local encoded = Instance.new("StringValue")
		encoded.Name = "ServicePlan"
		encoded.Value = game.HttpService:JSONEncode({ lines = data.lines, stops = data.stops })
		encoded.Parent = network
	end)
	if not ok then
		network:Destroy()
		error(err)
	end
	local old = city:FindFirstChild(network.Name)
	if old then
		local storage = game.ServerStorage
		local archive = storage:FindFirstChild("_archive") or folder(storage, "_archive")
		old.Name = "TransitNetwork_" .. os.time()
		old.Parent = archive
	end
	network.Parent = city
	return {
		lines = 16,
		stops = #network.Stops:GetChildren(),
		switches = #network.Switches:GetChildren(),
		parked = #network.Depot:GetChildren(),
		instances = #network:GetDescendants(),
	}
end
-- Rebuild the horizontal faces that were mirrored in the first wedge bake.
-- Existing rails, switch hardware, poles and contact wire have independent geometry.
function World.refreshBallast(city: Instance, data: any): any
	assert(not game.RunService:IsRunning(), "Edit only")
	local tracks = city.TransitNetwork.Tracks
	if tracks:GetAttribute("BallastRevision") == 2 then
		return { changed = 0, revision = 2 }
	end
	local old = {}
	for _, child in tracks:GetChildren() do
		if child:IsA("WedgePart") and child.Name == "Ballast" then
			table.insert(old, child)
		end
	end
	assert(#old > 0 and #data.visual.bed > 0, "Missing original ballast or triangle survey")
	local staged = Instance.new("Folder")
	staged.Name = "TransitBallastStaging"
	for _, tri in data.visual.bed do
		triangle(staged, tri, old[1].Color)
	end
	local replacement = staged:GetChildren()
	assert(#replacement == #old, "Unexpected ballast subdivision")
	local archive = game.ServerStorage:FindFirstChild("_archive")
		or folder(game.ServerStorage, "_archive")
	local backup = folder(archive, "TransitBallast_" .. os.time())
	for _, child in old do
		child.Parent = backup
	end
	for _, child in replacement do
		child.Parent = tracks
	end
	staged:Destroy()
	tracks:SetAttribute("BallastRevision", 2)
	return {
		changed = #replacement,
		triangles = #data.visual.bed,
		backup = backup.Name,
		revision = 2,
	}
end
-- Replace the timetable and overhead only; published platforms and tram tracks stay in place.
function World.refreshRoads(city: Instance, data: any): number
	assert(not game.RunService:IsRunning(), "Edit only")
	local network = city.TransitNetwork
	local plan = network.ServicePlan :: StringValue
	local previous = game.HttpService:JSONDecode(plan.Value)
	local encoded = game.HttpService:JSONEncode({ lines = data.lines, stops = data.stops })
	for id, stop in previous.stops do
		local nextStop = assert(data.stops[id], id)
		assert(
			vec(nextStop.at, 0) == vec(stop.at, 0) and vec(nextStop.road, 0) == vec(stop.road, 0),
			id
		)
	end
	for id in data.stops do
		assert(previous.stops[id] and network.Stops:FindFirstChild(id), id)
	end
	for id, line in previous.lines do
		local updated = assert(data.lines[id], id)
		assert(#updated.stops == #line.stops, id)
		for i, stop in line.stops do
			assert(updated.stops[i] == stop, id)
		end
	end
	local existing = network.Contacts
	local wireVersion = "RoundedJunctions1"
	if existing:GetAttribute("GeometryVersion") == wireVersion and plan.Value == encoded then
		return 0
	end
	local replacement = Instance.new("Folder")
	replacement.Name = "Contacts"
	contacts(replacement, data.visual)
	replacement:SetAttribute("GeometryVersion", wireVersion)
	local archive = game.ServerStorage:FindFirstChild("_archive")
		or folder(game.ServerStorage, "_archive")
	existing.Name = "TransitContacts_" .. os.time()
	existing.Parent = archive
	replacement.Parent = network
	plan.Value = encoded
	return #replacement:GetChildren()
end
-- Patch boarding metadata and public schedules without recreating any world geometry.
function World.refreshBoarding(city: Instance, data: any): number
	assert(not game.RunService:IsRunning(), "Edit only")
	local network = city.TransitNetwork
	local changes = 0
	for id, stop in data.stops do
		if stop.board then
			local physical = assert(network.Stops:FindFirstChild(id), id)
			local safe = vec(stop.board, stop.height or 1.6)
			if physical:GetAttribute("BoardingPosition") ~= safe then
				physical:SetAttribute("BoardingPosition", safe)
				changes += 1
			end
		end
	end
	network.ServicePlan.Value =
		game.HttpService:JSONEncode({ lines = data.lines, stops = data.stops })
	return changes
end
-- Update public labels in an existing local installation without changing any position.
function World.refreshSchedules(city: Instance, data: any): number
	assert(not game.RunService:IsRunning(), "Edit only")
	local network = assert(city:FindFirstChild("TransitNetwork"))
	local plan = network:FindFirstChild("ServicePlan") :: StringValue
	local stops = assert(network:FindFirstChild("Stops"))
	local updated = 0
	for id, stop in data.stops do
		local physical = assert(stops:FindFirstChild(id), id)
		local signFace = assert(physical:FindFirstChild("Timetable"))
		for _, face in signFace:GetChildren() do
			local caption = face:FindFirstChild("StopName")
			if caption and caption:IsA("TextLabel") and caption.Text ~= stop.name then
				caption.Text = stop.name
				updated += 1
			end
		end
	end
	local oldSwitches = network:FindFirstChild("Switches")
	local replacement = Instance.new("Folder")
	replacement.Name = "Switches"
	switches(replacement, data.junctions)
	if oldSwitches then
		local archive = game.ServerStorage:FindFirstChild("_archive")
			or folder(game.ServerStorage, "_archive")
		oldSwitches.Name = "TransitSwitches_" .. os.time()
		oldSwitches.Parent = archive
	end
	replacement.Parent = network
	plan.Value = game.HttpService:JSONEncode({ lines = data.lines, stops = data.stops })
	return updated
end
return World
