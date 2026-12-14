--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Goal8 expansion geometry. Reuses actual original mesh exports while the art
-- overhaul continues. Transit infrastructure here is static, never a claim of
-- implemented passenger vehicles or completed transportation occupations.
local Layout = require(game:GetService("ReplicatedStorage").Shared.world.ProductionLayout)
local Meshes = require(script.Parent.MeshLibrary)
local Identity = require(script.Parent.CommercialIdentity)
local District = {}

local C = {
	grass = Color3.fromRGB(129, 144, 105),
	road = Color3.fromRGB(86, 91, 94),
	paving = Color3.fromRGB(185, 181, 165),
	paint = Color3.fromRGB(234, 231, 209),
	metal = Color3.fromRGB(76, 89, 91),
	ink = Color3.fromRGB(38, 62, 69),
	accent = Color3.fromRGB(221, 171, 85),
}

local function v2(raw: { number }): Vector2
	return Vector2.new(raw[1], raw[2])
end

local function v3(raw: { number }): Vector3
	return Vector3.new(raw[1], raw[2], raw[3])
end

local function point(raw: { number }, y: number): Vector3
	return Vector3.new(raw[1], y, raw[2])
end

local function closest(p: Vector2, a: Vector2, b: Vector2): (Vector2, number)
	local d = b - a
	local t = math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 0.001), 0, 1)
	return a + d * t, t
end

local function cross(a: Vector2, b: Vector2): number
	return a.X * b.Y - a.Y * b.X
end

local function intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2): Vector2?
	local u, v = b - a, d - c
	local determinant = cross(u, v)
	if math.abs(determinant) < 0.0001 then
		return nil
	end
	local t, s = cross(c - a, v) / determinant, cross(c - a, u) / determinant
	if t < -0.001 or t > 1.001 or s < -0.001 or s > 1.001 then
		return nil
	end
	return a + u * t
end

function District.create(parent: Model): any
	assert(not parent:FindFirstChild("ProductionDistrict"), "ProductionDistrict already created")
	local model = Instance.new("Model")
	model.Name, model.Parent = "ProductionDistrict", parent
	model:SetAttribute("LayoutRevision", Layout.Revision)
	model:SetAttribute("ArtStatus", "Existing original families; production overhaul pending")
	model:SetAttribute("BoundsAreaMultiplier", Layout.Metrics.BoundsAreaMultiplier)
	model:SetAttribute("DryLandMultiplier", Layout.Metrics.DryLandMultiplier)
	local function group(name: string): Model
		local result = Instance.new("Model")
		result.Name, result.Parent = name, model
		return result
	end
	local land, streets, buildings, transit, workplaces =
		group("Land"),
		group("Streets"),
		group("Buildings"),
		group("TransitInfrastructure"),
		group("Workplaces")
	local visuals = group("OccupationVisuals")
	local function part(
		into: Instance,
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material,
		collide: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
		p.Anchored, p.Material = true, material
		p.CanCollide, p.CanQuery, p.CanTouch = collide ~= false, collide ~= false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = into
		return p
	end
	local function proxy(into: Instance, name: string, size: Vector3, frame: CFrame): Part
		local p = part(into, name, size, frame, C.metal, Enum.Material.SmoothPlastic)
		p.Transparency = 1
		p:SetAttribute("CollisionProxy", true)
		return p
	end
	local function plate(
		into: Instance,
		name: string,
		text: string,
		frame: CFrame,
		w: number,
		h: number
	)
		local p =
			part(into, name, Vector3.new(w, h, 0.06), frame, C.ink, Enum.Material.Metal, false)
		Identity.text(p, text, C.paint, Enum.Font.GothamMedium)
		return p
	end
	local function strip(
		into: Instance,
		name: string,
		a: Vector3,
		b: Vector3,
		width: number,
		height: number,
		color: Color3,
		material: Enum.Material,
		collide: boolean?,
		overlap: number?
	)
		local d = (b - a).Magnitude
		if d < 0.01 then
			return
		end
		part(
			into,
			name,
			Vector3.new(width, height, d + (overlap or 0)),
			CFrame.lookAt((a + b) / 2, b),
			color,
			material,
			collide
		)
	end

	for index, rect in Layout.LandRects do
		if rect.Render then
			local lo, hi = v2(rect.Min), v2(rect.Max)
			local center = (lo + hi) / 2
			part(
				land,
				rect.Id,
				Vector3.new(hi.X - lo.X, 6, hi.Y - lo.Y),
				CFrame.new(center.X, -3, center.Y),
				C.grass,
				Enum.Material.Grass
			)
		end
		if index % 25 == 0 then
			task.wait()
		end
	end

	-- Sidewalks stop at real intersections and T accesses. A low .04stud lip
	-- replaces a continuous raised curb across parking and service entrances.
	local function walkIntervals(road: any, side: number): { { number } }
		local a, b = v2(road.A), v2(road.B)
		local direction, length = (b - a).Unit, (b - a).Magnitude
		local normal = Vector2.new(-direction.Y, direction.X) * side
		local cuts = {}
		for _, other in Layout.Roads do
			if other.Id == road.Id then
				continue
			end
			local c, d = v2(other.A), v2(other.B)
			if math.abs(direction:Dot((d - c).Unit)) > 0.97 then
				continue
			end
			local p = intersect(a, b, c, d)
			if p then
				local midpoint = (c + d) / 2
				local tJunction = (c - p).Magnitude < 0.1 or (d - p).Magnitude < 0.1
				if tJunction and (midpoint - p):Dot(normal) < -0.1 then
					continue
				end
				local along = (p - a):Dot(direction)
				local half = other.Width / 2 + 2
				table.insert(cuts, { math.max(0, along - half), math.min(length, along + half) })
			end
		end
		table.sort(cuts, function(x, y)
			return x[1] < y[1]
		end)
		local intervals, cursor = {}, 0
		for _, cut in cuts do
			if cut[1] > cursor + 0.2 then
				table.insert(intervals, { cursor, cut[1] })
			end
			cursor = math.max(cursor, cut[2])
		end
		if cursor < length - 0.2 then
			table.insert(intervals, { cursor, length })
		end
		return intervals
	end
	local roadsById = {}
	for index, road in Layout.Roads do
		roadsById[road.Id] = road
		local a, b = point(road.A, 0.11), point(road.B, 0.11)
		strip(streets, road.Id, a, b, road.Width, 0.14, C.road, Enum.Material.Asphalt, true, 0.8)
		local d2 = v2(road.B) - v2(road.A)
		local normal = Vector2.new(-d2.Y, d2.X).Unit
		for _, side in { -1, 1 } do
			local offset = normal * (road.Width / 2 + road.SidewalkWidth / 2) * side
			for _, interval in walkIntervals(road, side) do
				local delta = d2.Unit
				local p = v2(road.A) + delta * interval[1] + offset
				local q = v2(road.A) + delta * interval[2] + offset
				strip(
					streets,
					road.Id .. "Walk",
					Vector3.new(p.X, 0.14, p.Y),
					Vector3.new(q.X, 0.14, q.Y),
					road.SidewalkWidth,
					0.16,
					C.paving,
					Enum.Material.Pavement,
					true,
					0.6
				)
			end
		end
		if road.Kind ~= "Service" and road.Width >= 28 then
			local length = d2.Magnitude
			local direction = (b - a).Unit
			for distance = 2, length - 2, 12 do
				local origin = a + direction * distance + Vector3.new(0, 0.079, 0)
				strip(
					streets,
					"CenterDash",
					origin,
					origin + direction * math.min(5, length - distance),
					0.22,
					0.012,
					C.paint,
					Enum.Material.SmoothPlastic,
					false
				)
			end
		end
		if index % 25 == 0 then
			task.wait()
		end
	end
	for _, parking in Layout.ParkingAreas do
		part(
			streets,
			parking.Id,
			Vector3.new(parking.W, 0.14, if parking.Job == "Construction" then 40 else parking.D),
			CFrame.new(parking.X, 0.11, parking.Z),
			C.road,
			Enum.Material.Asphalt
		)
		if parking.Job == "Construction" then
			-- 11 x 20 bays on the south edge, 20 stud manoeuvring apron to north.
			for x = -parking.W / 2 + 2, parking.W / 2 - 2, 11 do
				part(
					streets,
					"ConstructionParkingLine",
					Vector3.new(0.18, 0.012, 20),
					CFrame.new(parking.X + x, 0.189, parking.Z + 10),
					C.paint,
					Enum.Material.SmoothPlastic,
					false
				)
			end
			continue
		end
		local cell = if parking.Job == "Tram"
				or parking.Job == "Bus"
				or parking.Job == "Trolley"
			then 15
			else 10
		for x = -parking.W / 2 + cell, parking.W / 2 - 1, cell do
			part(
				streets,
				parking.Id .. "Paint",
				Vector3.new(0.18, 0.012, math.min(parking.D - 4, 36)),
				CFrame.new(parking.X + x, 0.189, parking.Z),
				C.paint,
				Enum.Material.SmoothPlastic,
				false
			)
		end
	end

	local assets, seen =
		{ "BusShelter", "UtilityCabinet", "CourtyardShed", "VolnaBody", "CarWheel", "RoadSign" }, {}
	for _, name in assets do
		seen[name] = true
	end
	for _, entry in Layout.Buildings do
		if not seen[entry.Asset] then
			table.insert(assets, entry.Asset)
			seen[entry.Asset] = true
		end
	end
	Meshes.prepareAll(assets)
	-- Crossings sit before the work access mouths, never across a depot driveway.
	for _, position in { Vector2.new(-690, 705), Vector2.new(730, 765), Vector2.new(-690, 995) } do
		local selected: any = nil
		local nearest, best = position, math.huge
		for _, road in Layout.Roads do
			if road.Kind ~= "Service" then
				local q = closest(position, v2(road.A), v2(road.B))
				local distance = (q - position).Magnitude
				if distance < best then
					selected, nearest, best = road, q, distance
				end
			end
		end
		assert(selected and best < 1, "Author crossing must lie on its street")
		local direction = (point(selected.B, 0) - point(selected.A, 0)).Unit
		local center = Vector3.new(nearest.X, 0.19, nearest.Y)
		local frame = CFrame.lookAt(center, center + direction)
		for x = -selected.Width / 2 + 2, selected.Width / 2 - 2, 3 do
			part(
				streets,
				"PedestrianCrossing",
				Vector3.new(1.5, 0.012, 6),
				frame * CFrame.new(x, 0, 0),
				C.paint,
				Enum.Material.SmoothPlastic,
				false
			)
		end
		for _, side in { -1, 1 } do
			local pose = frame * CFrame.new(side * (selected.Width / 2 + 5), 0.03, -side * 5)
			local sign = Meshes.place(
				"RoadSign",
				streets,
				pose * CFrame.Angles(0, if side > 0 then math.pi else 0, 0)
			)
			sign.Name = "WorkplaceCrossingSign"
			proxy(
				sign,
				"VisibleSignPost",
				Vector3.new(0.26, 8.8, 0.26),
				pose * CFrame.new(0, 4.4, 0)
			)
		end
	end
	for index, entry in Layout.Buildings do
		local minimum, maximum = Vector3.one * math.huge, Vector3.one * -math.huge
		for _, chunk in Meshes.prepare(entry.Asset) do
			local lo, hi = chunk.center - chunk.part.Size / 2, chunk.center + chunk.part.Size / 2
			minimum = Vector3.new(
				math.min(minimum.X, lo.X),
				math.min(minimum.Y, lo.Y),
				math.min(minimum.Z, lo.Z)
			)
			maximum = Vector3.new(
				math.max(maximum.X, hi.X),
				math.max(maximum.Y, hi.Y),
				math.max(maximum.Z, hi.Z)
			)
		end
		local sourceSize, center = maximum - minimum, (maximum + minimum) / 2
		-- Match the verified horizontal parcel; preserve original door heights.
		-- Chimneys are included in source height and must not squash the building.
		local scale = Vector3.new(entry.W / sourceSize.X, 1, entry.D / sourceSize.Z)
		local frame = CFrame.new(entry.X, 0.22, entry.Z) * CFrame.Angles(0, math.rad(entry.Yaw), 0)
		local artFrame = frame * CFrame.new(-center.X * scale.X, -minimum.Y, -center.Z * scale.Z)
		-- The existing proxy floor is 0.7 high in this same art frame; the
		-- authored visual floor tops at 0.8. Shift only the art, never the proxy.
		local visualFrame = if entry.Asset == "FactoryHall"
			then artFrame * CFrame.new(0, -0.1, 0)
			else artFrame
		local visual = Meshes.place(entry.Asset, buildings, visualFrame, scale)
		visual.Name = entry.Id
		visual:SetAttribute("District", entry.District)
		visual:SetAttribute("Usage", entry.Usage)
		visual:SetAttribute("ArtStatus", entry.ArtStatus)
		visual:SetAttribute("OriginalAssetHeight", sourceSize.Y)
		if entry.Asset == "FactoryHall" then
			visual:SetAttribute("AccessibleInterior", "OpenFactoryHall")
			local function shell(name: string, position: Vector3, size: Vector3)
				proxy(visual, name, size * scale, artFrame * CFrame.new(position * scale))
			end
			shell("FactoryFloor", Vector3.new(0, 0.35, 0), Vector3.new(80, 0.7, 62))
			shell("FactoryBack", Vector3.new(0, 12, 31), Vector3.new(80, 24, 1))
			for _, side in { -1, 1 } do
				shell("FactorySide", Vector3.new(side * 40, 12, 0), Vector3.new(1, 24, 62))
			end
			-- Front bays remain genuinely open; there is no whole-footprint box.
		else
			visual:SetAttribute("ClosedScenery", true)
			visual:SetAttribute("AccessibleInterior", false)
			proxy(
				visual,
				"ClosedBuildingBody",
				Vector3.new(entry.W * 0.94, math.min(entry.H, sourceSize.Y), entry.D * 0.90),
				frame * CFrame.new(0, math.min(entry.H, sourceSize.Y) / 2, 0)
			)
		end
		if entry.Usage ~= "Residential" then
			plate(
				visual,
				"ServiceIdentity",
				entry.Title,
				frame * CFrame.new(0, math.min(entry.H - 2, 13), -entry.D / 2 - 0.35),
				math.min(entry.W - 8, 42),
				2.2
			)
		end
		if index % 10 == 0 then
			task.wait()
		end
	end
	-- All28 residential meshes/proxies exist before their authored exterior links.
	require(script.Parent.ResidentialLandscape).create(model, buildings)

	local function nearRailCrossing(p: Vector2): boolean
		for _, crossing in Layout.Crossings do
			if (p - v2(crossing.Position)).Magnitude < crossing.ClearWidth / 2 + 8 then
				return true
			end
		end
		return false
	end
	for index, track in Layout.TramTracks do
		local a, b = v2(track.A), v2(track.B)
		local normal = Vector2.new(-(b - a).Y, (b - a).X).Unit
		strip(
			transit,
			"TrackBed",
			point(track.A, 0.115),
			point(track.B, 0.115),
			9.2,
			0.13,
			Color3.fromRGB(127, 128, 118),
			Enum.Material.Pavement,
			true,
			0
		)
		local crossing = nearRailCrossing((a + b) / 2)
		local railTop = if crossing then 0.18 else track.RailTop
		for _, side in { -1, 1 } do
			local offset = normal * track.Gauge / 2 * side
			strip(
				transit,
				"TramRail",
				Vector3.new(a.X + offset.X, railTop - 0.06, a.Y + offset.Y),
				Vector3.new(b.X + offset.X, railTop - 0.06, b.Y + offset.Y),
				0.16,
				0.12,
				Color3.fromRGB(147, 155, 155),
				Enum.Material.Metal,
				false,
				0
			)
		end
		if not crossing and (b - a).Magnitude > 12 then
			local center = (a + b) / 2
			strip(
				transit,
				"RailSleeper",
				Vector3.new(center.X - normal.X * 3.5, 0.195, center.Y - normal.Y * 3.5),
				Vector3.new(center.X + normal.X * 3.5, 0.195, center.Y + normal.Y * 3.5),
				0.45,
				0.03,
				Color3.fromRGB(108, 92, 74),
				Enum.Material.Wood,
				false
			)
		end
		if index % 25 == 0 then
			task.wait()
		end
	end
	for index, wire in Layout.OverheadSegments do
		local a, b = v2(wire.A), v2(wire.B)
		local normal = Vector2.new(-(b - a).Y, (b - a).X).Unit
		for _, offset in wire.WireOffsets do
			strip(
				transit,
				wire.Id,
				Vector3.new(a.X + normal.X * offset, wire.Height, a.Y + normal.Y * offset),
				Vector3.new(b.X + normal.X * offset, wire.Height, b.Y + normal.Y * offset),
				0.055,
				0.055,
				C.metal,
				Enum.Material.Metal,
				false,
				0.08
			)
		end
		if index % 25 == 0 then
			task.wait()
		end
	end
	for index, pole in Layout.OverheadPoles do
		local origin = v3(pole.Position)
		local p = part(
			transit,
			pole.Id,
			Vector3.new(0.28, pole.Height, 0.28),
			CFrame.new(origin + Vector3.yAxis * pole.Height / 2),
			C.metal,
			Enum.Material.Metal
		)
		p:SetAttribute("VisiblePole", true)
		-- Find the actual nearest route wire; no decorative crossarm points into a facade.
		local nearest, distance = origin, math.huge
		for _, segment in Layout.OverheadSegments do
			if segment.Mode == pole.Mode then
				local q = closest(Vector2.new(origin.X, origin.Z), v2(segment.A), v2(segment.B))
				local d = (q - Vector2.new(origin.X, origin.Z)).Magnitude
				if d < distance then
					nearest, distance = Vector3.new(q.X, pole.WireHeight, q.Y), d
				end
			end
		end
		strip(
			transit,
			"WireCrossarm",
			origin + Vector3.yAxis * pole.WireHeight,
			nearest,
			0.12,
			0.14,
			C.metal,
			Enum.Material.Metal,
			false
		)
		if index % 25 == 0 then
			task.wait()
		end
	end
	for _, crossing in Layout.Crossings do
		local road = roadsById[crossing.RoadId]
		local center = point(crossing.Position, 0.19)
		local frame = CFrame.lookAt(center, center + (point(road.B, 0) - point(road.A, 0)).Unit)
		for _, side in { -1, 1 } do
			part(
				transit,
				"RailYieldLine",
				Vector3.new(road.Width - 3, 0.012, 0.35),
				frame * CFrame.new(0, 0, side * 22),
				C.paint,
				Enum.Material.SmoothPlastic,
				false
			)
		end
	end
	local sharedStopVisuals: { [string]: string } = {}
	for index, stop in Layout.Stops do
		local p = v3(stop.Position)
		local path = v3(stop.RoutePosition)
		local frame = CFrame.lookAt(Vector3.new(p.X, 0.14, p.Z), Vector3.new(path.X, 0.14, path.Z))
		local platform = part(
			transit,
			stop.Id .. "Platform",
			Vector3.new(stop.PlatformLength, 0.16, stop.PlatformWidth),
			frame,
			C.paving,
			Enum.Material.Pavement
		)
		platform:SetAttribute("StopId", stop.Id)
		local visualKey = string.format(
			"%.3f:%.3f:%.3f:%.3f:%.3f:%.3f",
			p.X,
			p.Z,
			frame.LookVector.X,
			frame.LookVector.Z,
			stop.PlatformLength,
			stop.PlatformWidth
		)
		local shared = sharedStopVisuals[visualKey]
		sharedStopVisuals[visualKey] = shared or stop.Id
		local pad = part(
			transit,
			stop.Id .. "ShelterPad",
			Vector3.new(23, 0.16, 8),
			frame * CFrame.new(0, 0, 4),
			C.paving,
			Enum.Material.Pavement
		)
		if shared then
			-- Keep the authored per-route support identities used by boarding checks,
			-- but render the coincident stop only once.
			platform.Transparency, pad.Transparency = 1, 1
			platform:SetAttribute("SharedStopVisual", shared)
			continue
		end
		local shelterFrame = frame * CFrame.new(0, 0.08, 4)
		local shelter = Meshes.place("BusShelter", transit, shelterFrame, 0.85)
		shelter.Name = stop.Id .. "Shelter"
		shelter:SetAttribute("StopId", stop.Id)
		proxy(
			shelter,
			"ShelterRearGlass",
			Vector3.new(14.45, 6.8, 0.12),
			shelterFrame * CFrame.new(0, 4.25, 2.295)
		)
		for _, side in { -1, 1 } do
			proxy(
				shelter,
				"ShelterSideGlass",
				Vector3.new(0.12, 6.8, 4.675),
				shelterFrame * CFrame.new(side * 7.65, 4.25, 0)
			)
		end
		proxy(
			shelter,
			"ShelterBench",
			Vector3.new(11.9, 0.24, 1.65),
			shelterFrame * CFrame.new(0, 1.87, 0.21)
		)
		plate(
			shelter,
			"StopIdentity",
			stop.Name .. "\n" .. Layout.Routes[stop.Route].Name,
			shelterFrame * CFrame.new(0, 7, -3.6),
			17,
			1.9
		)
		part(
			transit,
			"BoardingEdge",
			Vector3.new(stop.PlatformLength - 4, 0.012, 0.16),
			frame * CFrame.new(0, 0.087, -stop.PlatformWidth / 2 + 0.15),
			C.accent,
			Enum.Material.SmoothPlastic,
			false
		)
		if index % 10 == 0 then
			task.wait()
		end
	end

	local occupations, locations, prompts, servicePrompts = {}, {}, {}, {}
	for kind, row in Layout.Occupations do
		local converted: any = {}
		for name, raw in row do
			if name == "Entrances" then
				converted[name] = {}
				for i, position in raw do
					table.insert(converted[name], {
						Position = v3(position),
						Title = L10n.source("Text.ef64fe3f04a2") .. i,
					})
				end
			else
				converted[name] = v3(raw)
			end
		end
		occupations[kind] = converted
	end
	local active = { Construction = "construction", Postal = "postal", Mechanic = "mechanic" }
	for id, hub in Layout.JobHubs do
		if id == "MopedCourier" or id == "Factory" then
			continue
		end
		local pos = v3(hub.Position)
		locations[id] = pos
		local terminalOffset = if hub.TerminalOffset then v3(hub.TerminalOffset) else Vector3.zero
		local terminalFrame = CFrame.new(pos + terminalOffset + Vector3.new(0, -0.78, 0))
		local terminal = Meshes.place("UtilityCabinet", workplaces, terminalFrame, 0.65)
		terminal.Name = id .. "JobOffice"
		local anchor = proxy(
			terminal,
			"OfficeTerminal",
			Vector3.new(2.1, 3.05, 1.4),
			terminalFrame * CFrame.new(0, 1.52, 0)
		)
		plate(
			terminal,
			"OfficePlate",
			hub.Name .. L10n.source("Text.2c949358b730") .. hub.Level,
			terminalFrame * CFrame.new(0, 2.4, -0.8),
			2.0,
			0.85
		)
		if active[id] then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText =
				"OpenOccupations", L10n.source("Text.68e6b07ca2e1"), hub.Name
			prompt.KeyboardKeyCode, prompt.RequiresLineOfSight, prompt.MaxActivationDistance =
				Enum.KeyCode.F, false, 12
			prompt:SetAttribute("OccupationKind", active[id])
			prompt.Parent = anchor
			prompts[active[id]] = prompt
		elseif id == "Taxi" then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText =
				"Taxi", L10n.source("Text.307b27d52630"), L10n.source("Text.23f3b3936b83")
			prompt.KeyboardKeyCode, prompt.RequiresLineOfSight, prompt.MaxActivationDistance =
				Enum.KeyCode.F, false, 12
			prompt.Parent = anchor
			servicePrompts.Taxi = prompt
		end
	end
	local function cabinet(name: string, p: Vector3, label: string, scale: number?)
		local factor = scale or 0.8
		local frame = CFrame.new(p.X, 0.22, p.Z)
		local mesh = Meshes.place("UtilityCabinet", workplaces, frame, factor)
		mesh.Name = name
		proxy(
			mesh,
			name .. "Body",
			Vector3.new(3.4, 4.6, 2.2) * factor,
			frame * CFrame.new(0, 2.3 * factor, 0)
		)
		plate(
			mesh,
			name .. "Identity",
			label,
			frame * CFrame.new(0, 3.2 * factor, -1.18 * factor),
			3.1 * factor,
			0.9 * factor
		)
	end
	local function walk(name: string, a: Vector3, b: Vector3)
		strip(
			workplaces,
			name,
			Vector3.new(a.X, 0.14, a.Z),
			Vector3.new(b.X, 0.14, b.Z),
			8,
			0.16,
			C.paving,
			Enum.Material.Pavement,
			true,
			0.2
		)
	end
	local construction = occupations.construction
	walk("ConstructionEntry", construction.Hub, construction.Materials)
	walk("ConstructionWorkWalk", construction.Materials, construction.Inspection)
	local shedFrame = CFrame.new(construction.Materials.X - 8, 0.22, construction.Materials.Z)
	local shed = Meshes.place("CourtyardShed", workplaces, shedFrame)
	shed.Name = "ConstructionMaterialStore"
	proxy(shed, "MaterialStoreBody", Vector3.new(8.4, 7.6, 6.4), shedFrame * CFrame.new(0, 3.8, 0))
	plate(
		shed,
		"MaterialsIdentity",
		L10n.source("Text.7322ad88cedd"),
		shedFrame * CFrame.new(0, 5.6, -3.45),
		7.4,
		1.4
	)
	part(
		workplaces,
		"ConstructionAssemblyPad",
		Vector3.new(8, 0.02, 10),
		CFrame.new(construction.Assembly.X, 0.23, construction.Assembly.Z),
		C.accent,
		Enum.Material.SmoothPlastic,
		false
	)
	cabinet(
		"ConstructionInspection",
		construction.Inspection + Vector3.new(-6, 0, 0),
		L10n.source("Text.baf0643d049f")
	)
	local postal = occupations.postal
	walk("PostalEntry", postal.Hub, postal.Sorting)
	walk("PostalWorkWalk", postal.Sorting, postal.Registry)
	cabinet(
		"PostalSorting",
		postal.Sorting + Vector3.new(6, 0, 0),
		L10n.source("Text.4aea4a4be181")
	)
	cabinet(
		"PostalRegistry",
		postal.Registry + Vector3.new(6, 0, 0),
		L10n.source("Text.7395fed3d840")
	)
	for i, entrance in postal.Entrances do
		cabinet(
			"PostalEntrance" .. i,
			entrance.Position + Vector3.new(-2.8, 0, 0),
			L10n.source("Text.44adc47b4d2e"),
			0.35
		)
	end
	local mechanic = occupations.mechanic
	walk("MechanicEntry", mechanic.Hub, mechanic.Diagnostic)
	walk("MechanicWorkWalk", mechanic.Diagnostic, mechanic.Repair)
	cabinet(
		"MechanicDiagnostic",
		mechanic.Diagnostic + Vector3.new(-7, 0, 0),
		L10n.source("Text.ac43855928a2")
	)
	cabinet(
		"MechanicParts",
		mechanic.Parts + Vector3.new(-7, 0, 0),
		L10n.source("Text.d031d4e729c3")
	)
	local carFrame = CFrame.new(mechanic.Repair.X - 8, 2.9, mechanic.Repair.Z - 8)
	local car = Meshes.place("VolnaBody", workplaces, carFrame)
	car.Name = "MechanicStaticCustomerCar"
	car:SetAttribute("SceneryOnly", true)
	for _, side in { -1, 1 } do
		for _, axle in { -1, 1 } do
			Meshes.place("CarWheel", car, carFrame * CFrame.new(side * 3.6, -1.15, axle * 4))
		end
	end
	proxy(
		car,
		"StaticCustomerCarBody",
		Vector3.new(7.9, 3.8, 14.2),
		carFrame * CFrame.new(0, 0.7, 0)
	)

	model:SetAttribute("NewBuildings", #Layout.Buildings)
	model:SetAttribute("TransitStopCount", #Layout.Stops)
	model:SetAttribute("ActiveOccupationPrompts", 3)
	return {
		locations = locations,
		jobPrompts = prompts,
		occupations = occupations,
		occupationVisuals = visuals,
		servicePrompts = servicePrompts,
	}
end

return District
