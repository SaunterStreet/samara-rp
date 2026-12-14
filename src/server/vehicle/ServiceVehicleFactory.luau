--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Factory/controller boundary only. The owning service must authorize drivers,
-- rate-limit Drive, validate shifts/fares, and call physics from one server clock.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Default = require(ReplicatedStorage.Shared.vehicle.VehicleConfig)
local Routes = require(ReplicatedStorage.Shared.world.TransitRoutes)
local PublicLines = require(ReplicatedStorage.Shared.world.TransitLineRegistry)
local World = require(ReplicatedStorage.Shared.world.ProductionLayout)
local Definitions = require(script.Parent.ServiceVehicleConfig)
local Catalog = require(script.Parent.Parent.game.VehicleCatalog)
local CarFactory = require(script.Parent.VehicleFactory)
local AcceptedPhysics = require(script.Parent.VehiclePhysics)
local Meshes = require(script.Parent.Parent.world.MeshLibrary)
local Factory = {}
local CityRegistry = require(ReplicatedStorage.Shared.world.CityRegistry).active()
local active = 0

local function finite(x: any): boolean
	return type(x) == "number" and x == x and math.abs(x) < 1e8
end

local function bounded(v: Vector3): boolean
	return finite(v.X)
		and finite(v.Y)
		and finite(v.Z)
		and v.X >= World.Min[1]
		and v.X <= World.Max[1]
		and v.Z >= World.Min[2]
		and v.Z <= World.Max[2]
		and v.Y > -30
		and v.Y < 300
end

local function validFrame(frame: CFrame): boolean
	for _, value in { frame:GetComponents() } do
		if not finite(value) then
			return false
		end
	end
	return bounded(frame.Position)
end

-- Only authored scheduled NPC stops grant platform boarding. A client never
-- supplies this context: all IDs, geometry and the live vehicle are re-read.
local function unique(parent: Instance?, name: string): Instance?
	if not parent then
		return nil
	end
	local result = nil
	for _, child in parent:GetChildren() do
		if child.Name == name then
			if result then
				return nil
			end
			result = child
		end
	end
	return result
end

local function sameFrame(a: CFrame, b: CFrame): boolean
	local aa, bb = { a:GetComponents() }, { b:GetComponents() }
	for i, value in aa do
		if not finite(value) or math.abs(value - bb[i]) > 0.0001 then
			return false
		end
	end
	return true
end

local function platformGeometry(stop: any): (CFrame, Vector3)
	if CityRegistry then
		return stop.PlatformFrame, Vector3.new(stop.PlatformLength, 0.16, stop.PlatformWidth)
	end
	local p, r = stop.Position, stop.RoutePosition
	return CFrame.lookAt(Vector3.new(p[1], 0.14, p[3]), Vector3.new(r[1], 0.14, r[3])),
		Vector3.new(stop.PlatformLength, 0.16, stop.PlatformWidth)
end

function Factory.authoredPlatform(infrastructure: Instance?, stop: any): BasePart?
	if CityRegistry then
		local support = CityRegistry.BoardingSupports and CityRegistry.BoardingSupports[stop.Id]
		local part = support and support.Part
		return if part
				and part:IsDescendantOf(
					if CityRegistry.Manual then workspace.City else workspace.CityV2Roads
				)
				and part.Anchored
				and part.CanCollide
				and part.CanQuery
			then part
			else nil
	end
	local frame, size = platformGeometry(stop)
	local part = unique(infrastructure, stop.Id .. "Platform")
	if
		not part
		or not part:IsA("BasePart")
		or part:GetAttribute("StopId") ~= stop.Id
		or not part.Anchored
		or not part.CanCollide
		or not part.CanQuery
		or part.Material ~= Enum.Material.Pavement
		or (part.Size - size).Magnitude > 0.0001
		or not sameFrame(part.CFrame, frame)
	then
		return nil
	end
	return part
end

-- ShelterPad is a second authored surface over the platform's rear half.
-- This validates geometry only; it never grants a stop/boarding capability.
function Factory.authoredShelterPad(infrastructure: Instance?, stop: any): BasePart?
	local frame = platformGeometry(stop)
	local part = unique(infrastructure, stop.Id .. "ShelterPad")
	if
		not part
		or not part:IsA("BasePart")
		or not part.Anchored
		or not part.CanCollide
		or not part.CanQuery
		or part.Material ~= Enum.Material.Pavement
		or (part.Size - Vector3.new(23, 0.16, 8)).Magnitude > 0.0001
		or not sameFrame(part.CFrame, frame * CFrame.new(0, 0, 4))
	then
		return nil
	end
	return part
end

-- Exact geometry produced by ProductionDistrict.walkIntervals/strip. Names
-- repeat intentionally across sides/intervals, so a WHOLE name group must
-- match its complete authored descriptor set one-to-one.
local sidewalkRegistry: any = nil
local function walkV2(raw: any): Vector2
	return Vector2.new(raw[1], raw[2])
end
local function walkCross(a: Vector2, b: Vector2): number
	return a.X * b.Y - a.Y * b.X
end
local function walkIntersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2): Vector2?
	local u, v = b - a, d - c
	local determinant = walkCross(u, v)
	if math.abs(determinant) < 0.0001 then
		return nil
	end
	local t, q = walkCross(c - a, v) / determinant, walkCross(c - a, u) / determinant
	if t < -0.001 or t > 1.001 or q < -0.001 or q > 1.001 then
		return nil
	end
	return a + u * t
end
local function walkIntervals(road: any, side: number): { any }
	local a, b = walkV2(road.A), walkV2(road.B)
	local direction, length = (b - a).Unit, (b - a).Magnitude
	local normal = Vector2.new(-direction.Y, direction.X) * side
	local cuts = {}
	for _, other in World.Roads do
		if other.Id == road.Id then
			continue
		end
		local c, d = walkV2(other.A), walkV2(other.B)
		if math.abs(direction:Dot((d - c).Unit)) > 0.97 then
			continue
		end
		local point = walkIntersect(a, b, c, d)
		if point then
			local midpoint = (c + d) / 2
			local junction = (c - point).Magnitude < 0.1 or (d - point).Magnitude < 0.1
			if junction and (midpoint - point):Dot(normal) < -0.1 then
				continue
			end
			local along = (point - a):Dot(direction)
			local half = other.Width / 2 + 2
			table.insert(cuts, { math.max(0, along - half), math.min(length, along + half) })
		end
	end
	table.sort(cuts, function(aCut, bCut)
		return aCut[1] < bCut[1]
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
local function overlapsPlatform(frame: CFrame, size: Vector3, other: any): boolean
	local delta = other.Frame.Position - frame.Position
	for _, axis in
		{ frame.RightVector, frame.LookVector, other.Frame.RightVector, other.Frame.LookVector }
	do
		local a = math.abs(axis:Dot(frame.RightVector)) * size.X / 2
			+ math.abs(axis:Dot(frame.LookVector)) * size.Z / 2
		local b = math.abs(axis:Dot(other.Frame.RightVector)) * other.Size.X / 2
			+ math.abs(axis:Dot(other.Frame.LookVector)) * other.Size.Z / 2
		if math.abs(delta:Dot(axis)) > a + b + 0.0001 then
			return false
		end
	end
	return true
end
local function walks(): any?
	if sidewalkRegistry then
		return sidewalkRegistry
	end
	if #World.Roads > 256 or #World.Stops > 32 then
		return nil
	end
	local registry: any = { Groups = {}, Stops = {}, Total = 0 }
	for _, road in World.Roads do
		if registry.Groups[road.Id] then
			return nil
		end
		local group = { Name = road.Id .. "Walk", Members = {} }
		local a, b = walkV2(road.A), walkV2(road.B)
		local delta = b - a
		local normal = Vector2.new(-delta.Y, delta.X).Unit
		for _, side in { -1, 1 } do
			local offset = normal * (road.Width / 2 + road.SidewalkWidth / 2) * side
			for index, interval in walkIntervals(road, side) do
				local p = a + delta.Unit * interval[1] + offset
				local q = a + delta.Unit * interval[2] + offset
				local start, finish = Vector3.new(p.X, 0.14, p.Y), Vector3.new(q.X, 0.14, q.Y)
				local distance = (finish - start).Magnitude
				if distance >= 0.01 then
					registry.Total += 1
					if registry.Total > 2048 then
						return nil
					end
					table.insert(
						group.Members,
						table.freeze({
							Name = group.Name,
							RoadId = road.Id,
							Side = side,
							Interval = index,
							Frame = CFrame.lookAt((start + finish) / 2, finish),
							Size = Vector3.new(road.SidewalkWidth, 0.16, distance + 0.6),
						})
					)
				end
			end
		end
		table.freeze(group.Members)
		registry.Groups[road.Id] = table.freeze(group)
	end
	for _, stop in World.Stops do
		local frame, size = platformGeometry(stop)
		local relevant = {}
		for roadId, group in registry.Groups do
			local indices = {}
			for index, descriptor in group.Members do
				if overlapsPlatform(frame, size, descriptor) then
					table.insert(indices, index)
				end
			end
			if #indices > 0 then
				relevant[roadId] = table.freeze(indices)
			end
		end
		registry.Stops[stop.Id] = table.freeze(relevant)
	end
	table.freeze(registry.Groups)
	table.freeze(registry.Stops)
	sidewalkRegistry = table.freeze(registry)
	return sidewalkRegistry
end

function Factory.sidewalkDescriptors(roadId: string): any?
	local registry = walks()
	local group = registry and registry.Groups[roadId]
	return group and group.Members
end

local function sidewalkGroup(group: any, members: { Instance }, streets: Instance): any?
	if #members ~= #group.Members then
		return nil
	end
	local matched = {}
	for _, part in members do
		if
			not part:IsA("Part")
			or part.Shape ~= Enum.PartType.Block
			or part.Parent ~= streets
			or not part.Anchored
			or not part.CanCollide
			or not part.CanQuery
			or part.CanTouch
			or part.Material ~= Enum.Material.Pavement
		then
			return nil
		end
		local index = nil
		for i, descriptor in group.Members do
			if
				(part.Size - descriptor.Size).Magnitude <= 0.0001
				and sameFrame(part.CFrame, descriptor.Frame)
			then
				if index ~= nil then
					return nil
				end
				index = i
			end
		end
		if not index or matched[index] then
			return nil
		end
		matched[index] = part
	end
	return matched
end

function Factory.authoredSidewalks(streets: Instance?, roadId: string): any?
	local registry = walks()
	local group = registry and registry.Groups[roadId]
	if not streets or not group then
		return nil
	end
	local members = {}
	for _, child in streets:GetChildren() do
		if child.Name == group.Name then
			table.insert(members, child)
		end
	end
	return sidewalkGroup(group, members, streets)
end

local function sidewalkSupports(infrastructure: Instance, stop: any): any
	local registry = walks()
	local relevant = registry and registry.Stops[stop.Id]
	local streets = unique(infrastructure.Parent, "Streets")
	local supported = {}
	if not streets or not relevant then
		return supported
	end
	local names, members = {}, {}
	for roadId in relevant do
		local name = registry.Groups[roadId].Name
		names[name], members[roadId] = roadId, {}
	end
	-- One bounded traversal of the canonical parent, not a broad name allowlist.
	local children = streets:GetChildren()
	if #children > 12000 then
		return supported
	end
	for _, child in children do
		local roadId = names[child.Name]
		if roadId then
			table.insert(members[roadId], child)
		end
	end
	for roadId, indices in relevant do
		local matched = sidewalkGroup(registry.Groups[roadId], members[roadId], streets)
		if matched then
			for _, index in indices do
				supported[matched[index]] = true
			end
		end
	end
	return supported
end

local coincidentPads = {
	Bus_Station = "Trolley_Station",
	Trolley_Station = "Bus_Station",
	Bus_NewBank = "Trolley_East",
	Trolley_East = "Bus_NewBank",
}

function Factory.platformSupports(
	infrastructure: Instance?,
	authored: any,
	platform: BasePart
): any?
	if CityRegistry then
		local support = CityRegistry.BoardingSupports and CityRegistry.BoardingSupports[authored.Id]
		return support and support.Parts
	end
	if Factory.authoredPlatform(infrastructure, authored) ~= platform then
		return nil
	end
	local frame, size = platformGeometry(authored)
	local supports = { [platform] = true }
	local pad = Factory.authoredShelterPad(infrastructure, authored)
	if pad then
		supports[pad] = true
	end
	for _, stop in World.Stops do
		local otherFrame, otherSize = platformGeometry(stop)
		if
			stop.Id ~= authored.Id
			and sameFrame(frame, otherFrame)
			and (size - otherSize).Magnitude <= 0.0001
		then
			local sibling = Factory.authoredPlatform(infrastructure, stop)
			if sibling then
				supports[sibling] = true
			end
			-- Only the two explicit, authored pairs have overlapping pads.
			-- The sibling is separately validated, including its canonical name.
			if sibling and pad and coincidentPads[authored.Id] == stop.Id then
				local siblingPad = Factory.authoredShelterPad(infrastructure, stop)
				if
					siblingPad
					and sameFrame(pad.CFrame, siblingPad.CFrame)
					and (pad.Size - siblingPad.Size).Magnitude <= 0.0001
				then
					supports[siblingPad] = true
				end
			end
		end
	end
	for part in sidewalkSupports(infrastructure, authored) do
		supports[part] = true
	end
	return supports
end

-- Local longitudinal extent is deliberately limited to the middle boarding
-- area, rather than granting access from either end of a 70-stud platform.
function Factory.platformContains(frame: CFrame, size: Vector3, position: Vector3): boolean
	if not finite(position.X) or not finite(position.Y) or not finite(position.Z) then
		return false
	end
	local p = frame:PointToObjectSpace(position)
	-- B-009: игрок у навеса/скамьи за полосой платформы (до 4 stud) тоже у остановки.
	return math.abs(p.X) <= math.min(14, size.X / 2 - 1.4)
		and math.abs(p.Z) <= size.Z / 2 + 4
		and p.Y >= 1
		and p.Y <= 6
end

function Factory.withinPlatformStop(
	position: Vector3,
	stop: any,
	playerDriven: boolean,
	length: number
): boolean
	local r = stop.RoutePosition
	local delta = position - Vector3.new(r[1], r[2], r[3])
	if
		not finite(delta.X)
		or not finite(delta.Y)
		or not finite(delta.Z)
		or math.abs(delta.Y) > 8
	then
		return false
	end
	local flat = delta * Vector3.new(1, 0, 1)
	if not playerDriven then
		return flat.Magnitude <= 8
	end
	if not finite(length) or length <= 0 or length > stop.PlatformLength then
		return false
	end
	if stop.Lines then
		return PublicLines.containsVehicle(stop, position)
	end
	local direction = stop.Direction or stop.PlatformFrame.RightVector
	direction = direction * Vector3.new(1, 0, 1)
	if direction.Magnitude < 0.99 then
		return false
	end
	direction = direction.Unit
	return math.abs(flat:Dot(direction)) <= math.max(8, (stop.PlatformLength - length) / 2)
		and math.abs(flat:Dot(direction:Cross(Vector3.yAxis))) <= 10
end

function Factory.platformContext(record: any, stopId: string?, sequence: number?): any?
	local driver = record and record.PlayerDriver
	local playerDriven = typeof(driver) == "Instance"
		and driver:IsA("Player")
		and driver.Parent == Players
		and record.Source ~= nil
		and record.Source.car == record.car
		and record.car.model:GetAttribute("OwnerUserId") == driver.UserId
	if
		not record
		or record.destroyed
		or (record.NPC ~= true and not playerDriven)
		or (record.kind ~= "Bus" and record.kind ~= "Minibus" and record.kind ~= "Tram" and record.kind ~= "Trolley")
		or (not playerDriven and record.Id ~= "NPC" .. record.kind and not (CityRegistry and record.Id == "NPC" .. record.kind .. ":" .. tostring(
			record.FleetIndex
		)))
		or record.status ~= "Dwell"
		or type(record.currentStop) ~= "string"
		or not finite(record.stopIndex)
		or record.stopIndex % 1 ~= 0
		or not finite(record.stopSequence)
		or record.stopSequence < 1
		or record.stopSequence % 1 ~= 0
		or (stopId ~= nil and stopId ~= record.currentStop)
		or (sequence ~= nil and sequence ~= record.stopSequence)
	then
		return nil
	end
	local car = record.car
	local city = unique(
		workspace,
		if CityRegistry and CityRegistry.Manual
			then "City"
			elseif CityRegistry then "CityV2"
			else "SamaraDistrict"
	)
	local district = unique(city, "ProductionDistrict")
	local infrastructure = unique(district, "TransitInfrastructure")
	local vehicles = if playerDriven
		then workspace:FindFirstChild("Vehicles")
		else unique(
			if CityRegistry and CityRegistry.Manual then unique(city, "HandBuiltGameplay") else city,
			"NPCTransit"
		)
	if
		not car
		or not car.model
		or car.model.Parent ~= vehicles
		or not vehicles
		or (not playerDriven and car.model:GetAttribute("NPCTransit") ~= true)
		or not car.chassis
		or not car.chassis:IsA("BasePart")
		or car.chassis.Parent ~= car.model
		or (car.chassis.Anchored and not playerDriven)
		or car.chassis.CFrame.UpVector.Y < 0.98
		or not car.model:GetAttribute("DoorsOpen")
		or not validFrame(car.chassis.CFrame)
		or not finite(car.chassis.AssemblyLinearVelocity.Magnitude)
		or car.chassis.AssemblyLinearVelocity.Magnitude > 1.2
	then
		return nil
	end
	local authored = nil
	for _, stop in World.Stops do
		if
			stop.Id == record.currentStop
			and (
				stop.Route == record.kind
				or (record.LineId and stop.Lines and stop.Lines[record.LineId])
			)
		then
			if authored then
				return nil
			end
			authored = stop
		end
	end
	local scheduled = record.stops and record.stops[record.stopIndex]
	if not authored or not scheduled or scheduled.Id ~= authored.Id then
		return nil
	end
	local frame, size = platformGeometry(authored)
	local platform = Factory.authoredPlatform(infrastructure, authored)
	if not platform then
		return nil
	end
	local supports = Factory.platformSupports(infrastructure, authored, platform)
	if not supports then
		return nil
	end
	local root = car.chassis.Position
	if not Factory.withinPlatformStop(root, authored, playerDriven, record.config.Envelope.Z) then
		return nil
	end
	return {
		Record = record,
		PromptParent = if CityRegistry
			then CityRegistry.BoardingSupports[authored.Id].Anchor
			else nil,
		StopId = authored.Id,
		Sequence = record.stopSequence,
		Platform = platform,
		Supports = supports,
		Frame = frame,
		Size = size,
		SurfaceHeight = if CityRegistry then frame.Position.Y else frame.Position.Y + size.Y / 2,
	}
end

function Factory.platformAccess(
	record: any,
	human: Humanoid,
	stopId: string?,
	sequence: number?
): any?
	local context = Factory.platformContext(record, stopId, sequence)
	local character = human.Parent
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not context
		or not character
		or not character:IsDescendantOf(workspace)
		or human.Health <= 0
		or human.SeatPart ~= nil
		or not root
		or not root:IsA("BasePart")
	then
		return nil
	end
	if not Factory.platformContains(context.Frame, context.Size, root.Position) then
		return nil
	end
	local query = RaycastParams.new()
	query.FilterType, query.FilterDescendantsInstances =
		Enum.RaycastFilterType.Exclude, { character, record.car.model }
	local hit = workspace:Raycast(root.Position, -Vector3.yAxis * 8, query)
	if CityRegistry then
		return if hit
				and context.Supports[hit.Instance]
				and hit.Normal.Y >= 0.98
				and math.abs(hit.Position.Y - context.Frame.Position.Y) <= 0.25
			then context
			else nil
	end
	-- B-009: скамья/навес/урна на платформе (поверхность ниже 4 stud) не должны
	-- отменять посадку: пропускаем их и берём поверхность платформы под ними.
	for _ = 1, 4 do
		if
			hit
			and not context.Supports[hit.Instance]
			and hit.Position.Y > 0.3
			and hit.Position.Y < 4
		then
			local skipped = query.FilterDescendantsInstances
			table.insert(skipped, hit.Instance)
			query.FilterDescendantsInstances = skipped
			hit = workspace:Raycast(root.Position, -Vector3.yAxis * 8, query)
		else
			break
		end
	end
	return if hit
			-- B-009: полотно дороги копланарно платформе (верх Y=0.22) и часто
			-- возвращается лучом вместо самой платформы; оно тоже допустимо.
			and (context.Supports[hit.Instance] or hit.Instance.Name == "Road")
			and hit.Normal.Y >= 0.98
			and math.abs(hit.Position.Y - 0.22) <= 0.001
		then context
		else nil
end

local function description(kind: string): (any?, any?)
	local cfg = Definitions.get(kind)
	local appearance = if cfg and cfg.Mode == "AcceptedCar" then Catalog.get(cfg.CatalogId) else nil
	return cfg, appearance
end

function Factory.availability(kind: string): (boolean, string)
	local cfg, appearance = description(kind)
	if not cfg then
		return false, "UnknownServiceKind"
	end
	local asset = if appearance then appearance.Asset else cfg.Asset
	if not Meshes.has(asset) then
		return false, "MissingOriginalShell:" .. tostring(asset)
	end
	return true, "Available"
end

function Factory.prepare(kind: string): (boolean, string)
	local available, reason = Factory.availability(kind)
	if not available then
		return false, reason
	end
	local cfg, appearance = description(kind)
	local ok, problem = pcall(function()
		Meshes.prepareAll({ if appearance then appearance.Asset else cfg.Asset, "CarWheel" })
	end)
	return ok, if ok then "Prepared" else "MeshPreparation:" .. tostring(problem)
end

function Factory.spawnFrame(kind: string, progress: number?): CFrame?
	local cfg = Definitions.get(kind)
	if not cfg then
		return nil
	end
	if cfg.RouteId then
		local p, direction = Routes.sample(Routes.get(cfg.RouteId), progress or 0)
		local height = cfg.WheelRadius + cfg.SuspensionRestLength - cfg.SuspensionSag + 0.18
		return CFrame.lookAt(p + Vector3.yAxis * height, p + Vector3.yAxis * height + direction)
	end
	return Factory.parkingFrame(kind)
end

function Factory.parkingFrame(kind: string, slot: number?): CFrame?
	local cfg = Definitions.get(kind)
	local index = slot or 0
	if not cfg or cfg.Mode == "GuidedTram" or not finite(index) or index < 0 or index % 1 ~= 0 then
		return nil -- The staging pavement is not a rail spur.
	end
	local height = if cfg.Mode == "AcceptedCar"
		then 2.83
		else cfg.WheelRadius + cfg.SuspensionRestLength - cfg.SuspensionSag + 0.18
	if CityRegistry then
		local id = if kind == "Bus"
			then "BusDepot"
			elseif kind == "Trolley" then "TrolleyDepot"
			else kind
		local bays = CityRegistry.BaysById[id]
		local bay = bays and bays[index + 1]
		return if bay then bay + Vector3.yAxis * (height - bay.Position.Y + 0.8) else nil
	end
	for _, parking in World.ParkingAreas do
		local service = Definitions.get(parking.Job)
		if service and service.Id == cfg.Id then
			local p = Vector3.new(parking.X, height, parking.Z)
			local entrance = parking.Access[1]
			local frame = CFrame.lookAt(p, Vector3.new(entrance[1], height, entrance[2]))
			-- Current authored bays face ±X. Refuse diagonal bays until their
			-- exact rectangle packing is authored rather than overestimate room.
			if math.abs(frame.LookVector.Z) > 0.001 then
				return nil
			end
			local envelope = cfg.Envelope or Vector3.new(8, 5, 16)
			local pitchX, pitchZ = envelope.X + 4, envelope.Z + 4
			local columns = math.floor((parking.D - 4) / pitchX)
			local rows = math.floor((parking.W - 4) / pitchZ)
			if columns < 1 or rows < 1 or index >= columns * rows then
				return nil
			end
			local right = ((index % columns) - (columns - 1) / 2) * pitchX
			local longitudinal = (math.floor(index / columns) - (rows - 1) / 2) * pitchZ
			return frame * CFrame.new(right, 0, longitudinal)
		end
	end
	return nil
end

local function weld(root: BasePart, child: BasePart)
	local joint = Instance.new("WeldConstraint")
	joint.Part0, joint.Part1, joint.Parent = root, child, child
end

local function detail(
	model: Model,
	root: BasePart,
	name: string,
	size: Vector3,
	pose: CFrame,
	collide: boolean?
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, pose
	p.Massless, p.CanCollide, p.CanQuery, p.CanTouch = true, collide == true, collide == true, false
	p.Transparency = 1
	p.CollisionGroup = if collide then "RPServiceInterior" else "RPVehicle"
	p.Parent = model
	weld(root, p)
	return p
end

-- Front destination blinds on the authored shells; the minibus uses a roof sign.
-- Positions are in the chassis frame, with the front of the body facing -Z.
local routeBoards = {
	Bus = { Width = 8.45, Height = 0.8, At = Vector3.new(0, 5.3, -15.59) },
	Trolley = { Width = 6.2, Height = 0.64, At = Vector3.new(0, 6.53, -15.32) },
	Tram = { Width = 6.2, Height = 0.64, At = Vector3.new(0, 6.53, -16.13) },
	Minibus = { Width = 4.9, Height = 0.82, At = Vector3.new(0, 5.09, -2.5) },
}

local function mountDestinationBoard(car: any, line: any)
	local spec = routeBoards[line.Kind]
	local center = spec.At
	if line.Kind == "Minibus" then
		local shell = car.model:FindFirstChild("KurganVanBody")
		if shell and shell:IsA("Model") then
			-- The two approved van shells have different roof heights. Only this
			-- lightweight sign follows the visual bounds of the selected shell.
			local frame, size = shell:GetBoundingBox()
			local chassis = car.chassis.CFrame
			local box = chassis:ToObjectSpace(frame)
			local top = box.Position.Y
				+ (
						math.abs(box.XVector.Y) * size.X
						+ math.abs(box.YVector.Y) * size.Y
						+ math.abs(box.ZVector.Y) * size.Z
					)
					/ 2
			-- At Z=-2.5 the installed van's front roof crown is 0.28 stud
			-- below its rear high point. The fallback body has a flat roof.
			local recess = if shell:GetAttribute("CreatorStoreArt") then 0.28 else 0.025
			center = Vector3.new(center.X, top + spec.Height / 2 - recess, center.Z)
		end
	end
	local board = detail(
		car.model,
		car.chassis,
		"DestinationBoard",
		Vector3.new(spec.Width, spec.Height, 0.14),
		car.chassis.CFrame * CFrame.new(center)
	)
	board.Transparency, board.CastShadow, board.Color = 0, false, Color3.fromRGB(22, 27, 27)
	local surface = Instance.new("SurfaceGui")
	surface.Name, surface.Face = "LineDisplay", Enum.NormalId.Front
	surface.CanvasSize = Vector2.new(750, 100)
	surface.LightInfluence, surface.MaxDistance, surface.Parent = 0.2, 115, board
	local function row(name: string, text: string, x: number, y: number, w: number, h: number)
		local label = Instance.new("TextLabel")
		label.Name, label.Text, label.AutoLocalize = name, text, false
		label.Position, label.Size = UDim2.fromScale(x, y), UDim2.fromScale(w, h)
		label.BackgroundTransparency, label.Font, label.TextScaled = 1, Enum.Font.GothamBold, true
		label.TextColor3, label.Parent = Color3.fromRGB(255, 200, 98), surface
	end
	row("Number", "№" .. line.Number, 0.015, 0.05, 0.22, 0.9)
	row("From", line.From, 0.25, 0, 0.73, 0.49)
	row("To", line.To, 0.25, 0.5, 0.73, 0.49)
end

local function heavyCar(parent: Instance, origin: CFrame, cfg: any, name: string): any
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	local root = Instance.new("Part")
	root.Name, root.Size, root.CFrame = "Chassis", cfg.ChassisSize, origin
	root.Anchored, root.Transparency, root.RootPriority = true, 1, 127
	root.CollisionGroup, root.CanTouch = "RPVehicle", false
	root.CustomPhysicalProperties = PhysicalProperties.new(
		cfg.Mass * (1 - cfg.BallastFraction) / (root.Size.X * root.Size.Y * root.Size.Z),
		0.4,
		0,
		100,
		100
	)
	root.Parent, model.PrimaryPart = model, root
	local ballast = Instance.new("Part")
	ballast.Name, ballast.Size = "Ballast", Vector3.new(root.Size.X * 0.8, 0.4, root.Size.Z * 0.8)
	ballast.CFrame, ballast.Transparency, ballast.CanCollide, ballast.CanQuery, ballast.CanTouch =
		origin * CFrame.new(cfg.CenterOfMassOffset), 1, false, false, false
	ballast.CustomPhysicalProperties = PhysicalProperties.new(
		cfg.Mass * cfg.BallastFraction / (ballast.Size.X * ballast.Size.Y * ballast.Size.Z),
		0.4,
		0
	)
	ballast.Parent = model
	weld(root, ballast)
	local driver = Instance.new("VehicleSeat")
	driver.Name, driver.Size, driver.CFrame =
		"DriverSeat", Vector3.new(2, 0.5, 2), origin * CFrame.new(cfg.DriverOffset)
	driver.Massless, driver.CanCollide, driver.CanTouch, driver.CanQuery, driver.Transparency =
		true, false, false, false, 1
	driver.HeadsUpDisplay, driver.Disabled, driver.Torque, driver.MaxSpeed, driver.TurnSpeed =
		false, true, 0, 0, 0
	driver.Parent = model
	weld(root, driver)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.KeyboardKeyCode, prompt.RequiresLineOfSight =
		"EnterServiceDriver", Enum.KeyCode.F, false
	prompt.ActionText, prompt.ObjectText, prompt.MaxActivationDistance, prompt.Enabled =
		L10n.source("Text.c9f9f04f1028"), cfg.Name, 12, false
	prompt.Parent = driver
	local wheels = {}
	for _, axle in
		{
			{ Name = "Front", Z = -cfg.Wheelbase / 2, Front = true },
			{ Name = "Rear", Z = cfg.Wheelbase / 2, Front = false },
		}
	do
		for _, side in { -1, 1 } do
			local mount = Vector3.new(side * cfg.TrackWidth / 2, 0, axle.Z)
			local pose =
				CFrame.new(mount - Vector3.yAxis * (cfg.SuspensionRestLength - cfg.SuspensionSag))
			local visual = Instance.new("Part")
			visual.Name, visual.Size, visual.CFrame =
				axle.Name .. (if side < 0 then "Left" else "Right"),
				Vector3.new(cfg.WheelWidth, cfg.WheelRadius * 2, cfg.WheelRadius * 2),
				origin * pose
			visual.Massless, visual.CanCollide, visual.CanTouch, visual.CanQuery, visual.Transparency =
				true, false, false, false, 1
			visual.Parent = model
			local motor = Instance.new("Motor6D")
			motor.Name, motor.Part0, motor.Part1, motor.C0, motor.Parent =
				"WheelVisual", root, visual, pose, visual
			local attachment = Instance.new("Attachment")
			attachment.Name, attachment.Position, attachment.Parent =
				visual.Name .. "Contact", mount, root
			local force = Instance.new("VectorForce")
			force.Attachment0, force.RelativeTo, force.ApplyAtCenterOfMass, force.Force =
				attachment, Enum.ActuatorRelativeTo.World, false, Vector3.zero
			force.Parent = root
			local wheelModel = Meshes.place("CarWheel", model, visual.CFrame, cfg.WheelRadius / 1.5)
			for _, object in wheelModel:GetChildren() do
				if object:IsA("BasePart") then
					object.Anchored, object.Massless, object.CanCollide, object.CanQuery, object.CanTouch =
						false, true, false, false, false
					weld(visual, object)
				end
			end
			table.insert(wheels, {
				mount = mount,
				front = axle.Front,
				visual = visual,
				joint = motor,
				attachment = attachment,
				force = force,
				spin = 0,
			})
		end
	end
	local body = Meshes.attach(cfg.Asset, model, root)
	Meshes.tint(body, "VehiclePaint", cfg.Color)
	local floorOffset = cfg.FloorOffset or Vector3.zero
	detail(
		model,
		root,
		"PassengerFloor",
		Vector3.new(cfg.FloorWidth, 0.25, cfg.FloorLength),
		origin * CFrame.new(floorOffset + Vector3.new(0, cfg.FloorY, 0)),
		true
	)
	if cfg.Id == "sanitation" then
		detail(
			model,
			root,
			"RefuseContainerCollision",
			Vector3.new(9.5, 5.8, 11),
			origin * CFrame.new(0, 2.4, 3.8),
			true
		)
		for label, position in { ContainerLift = cfg.LiftPosition, DumpPoint = cfg.DumpPosition } do
			local anchor = Instance.new("Attachment")
			anchor.Name, anchor.Position, anchor.Parent = label, position, root
		end
	end
	if cfg.Id == "trolley" then
		for i, base in cfg.PoleBases do
			local tip = cfg.PoleTips[i]
			local a, b = origin:PointToWorldSpace(base), origin:PointToWorldSpace(tip)
			local pole = detail(
				model,
				root,
				"TrolleyPole" .. i,
				Vector3.new(0.11, 0.11, (b - a).Magnitude),
				CFrame.lookAt((a + b) / 2, b),
				false
			)
			pole.Transparency, pole.Material, pole.Color =
				0, Enum.Material.Metal, Color3.fromRGB(71, 81, 83)
		end
	end
	if cfg.Id == "tram" then
		local base, tip = cfg.PantographBase, cfg.PantographTip
		local middleY = (base.Y + tip.Y) / 2
		local function rod(a: Vector3, b: Vector3)
			local first, last = origin:PointToWorldSpace(a), origin:PointToWorldSpace(b)
			local p = detail(
				model,
				root,
				"Pantograph",
				Vector3.new(0.1, 0.1, (last - first).Magnitude),
				CFrame.lookAt((first + last) / 2, last),
				false
			)
			p.Transparency, p.Material, p.Color = 0, Enum.Material.Metal, Color3.fromRGB(75, 78, 78)
		end
		for _, x in { -1.7, 1.7 } do
			local foot, head = Vector3.new(x, base.Y, base.Z), Vector3.new(x, tip.Y, tip.Z)
			for _, z in { base.Z - 2.8, base.Z + 2.8 } do
				local elbow = Vector3.new(x, middleY, z)
				rod(foot, elbow)
				rod(elbow, head)
			end
		end
		rod(tip - Vector3.xAxis * 2.2, tip + Vector3.xAxis * 2.2)
	end
	if cfg.Id == "bus" or cfg.Id == "tram" or cfg.Id == "trolley" then
		for _, z in { -7, 7 } do
			local anchor = Instance.new("Attachment")
			anchor.Name, anchor.Position, anchor.Parent = "CabinLight", Vector3.new(0, 5.7, z), root
			local light = Instance.new("PointLight")
			light.Brightness, light.Range, light.Shadows, light.Color =
				0.45, 10, false, Color3.fromRGB(245, 231, 201)
			light.Parent = anchor
		end
	end
	model:SetAttribute(
		"VehicleKernel",
		if cfg.Mode == "GuidedTram" then "ServiceTramForcesV1" else "ServiceHeavyRaycastV1"
	)
	model.Parent = parent
	return { model = model, chassis = root, seat = driver, prompt = prompt, wheels = wheels }
end

local function implicitMassFraction(cfg: any): number
	-- ModalImplicitV1: exact two-box authored inertia plus parallel-axis COM.
	-- The actual assembly mass scales this fraction each step (including riders).
	local box, b = cfg.ChassisSize, cfg.BallastFraction
	local ballast = Vector3.new(box.X * 0.8, 0.4, box.Z * 0.8)
	local com = cfg.CenterOfMassOffset * b
	local d0, d1 = -com, cfg.CenterOfMassOffset - com
	local roll = (1 - b) * (box.X ^ 2 + box.Y ^ 2) / 12
		+ b * (ballast.X ^ 2 + ballast.Y ^ 2) / 12
		+ (1 - b) * (d0.X ^ 2 + d0.Y ^ 2)
		+ b * (d1.X ^ 2 + d1.Y ^ 2)
	local pitch = (1 - b) * (box.Y ^ 2 + box.Z ^ 2) / 12
		+ b * (ballast.Y ^ 2 + ballast.Z ^ 2) / 12
		+ (1 - b) * (d0.Y ^ 2 + d0.Z ^ 2)
		+ b * (d1.Y ^ 2 + d1.Z ^ 2)
	return math.min(
		0.25,
		roll / (4 * (cfg.TrackWidth / 2) ^ 2),
		pitch / (4 * (cfg.Wheelbase / 2) ^ 2)
	)
end

local function heavyPhysics(car: any, cfg: any, route: any?, lineId: string?): any
	local signals = if lineId and route
		then require(script.Parent.TramInterlocking).new(car.model, lineId, route)
		else nil
	local root, steering, direction, dwell, visualTime = car.chassis, 0, 1, 0, 0
	local modalFraction = implicitMassFraction(cfg)
	car.model:SetAttribute("ServiceSuspensionVersion", "ModalImplicitV1")
	car.model:SetAttribute("SuspensionImplicitMassFraction", modalFraction)
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.RespectCanCollide =
		Enum.RaycastFilterType.Exclude, { car.model }, true
	params.CollisionGroup = "RPVehicle"
	local guide, align, progress = nil, nil, nil
	if route then
		local attachment = Instance.new("Attachment")
		attachment.Name, attachment.Parent = "RouteGuide", root
		guide = Instance.new("VectorForce")
		guide.Name, guide.Attachment0, guide.RelativeTo, guide.ApplyAtCenterOfMass =
			"TrackGuideForce", attachment, Enum.ActuatorRelativeTo.World, true
		guide.Parent = root
		align = Instance.new("AlignOrientation")
		align.Name, align.Mode, align.Attachment0, align.RigidityEnabled =
			"TrackOrientation", Enum.OrientationAlignmentMode.OneAttachment, attachment, false
		align.MaxTorque, align.MaxAngularVelocity, align.Responsiveness =
			cfg.Mass * cfg.MaxTorquePerMass, cfg.MaxAngularVelocity, cfg.OrientationResponse
		align.Parent = root
	end
	local function clear()
		steering, direction, dwell, visualTime, progress = 0, 1, 0, 0, nil
		for _, wheel in car.wheels do
			wheel.force.Force = Vector3.zero
		end
		if guide then
			guide.Force = Vector3.zero
		end
		if align then
			align.Enabled = false
		end
	end
	local function step(throttle: number, steer: number, parked: boolean, dt: number): number
		if root.Anchored or not finite(throttle) or not finite(steer) or not finite(dt) then
			clear()
			return 0
		end
		throttle, steer, dt =
			math.clamp(throttle, -1, 1), math.clamp(steer, -1, 1), math.clamp(dt, 1 / 240, 1 / 20)
		local fault = if bounded(root.Position) then nil else "OutsideExpandedWorld"
		local mass = root.AssemblyMass
		local forward = root.CFrame.LookVector
		local projection = if route
			then Routes.project(route, root.Position, progress, cfg.RouteSearchWindow)
			else nil
		if route then
			if not projection or projection.Distance > cfg.RouteCorridor then
				fault = fault or "TrackCorridorExceeded"
			else
				progress = projection.Progress
				local _, look = Routes.sample(route, progress + cfg.RouteLookAhead)
				forward = look
			end
		end
		local speed = root.AssemblyLinearVelocity:Dot(forward)
		local brake = parked or fault ~= nil
		if route then
			brake = brake
				or throttle < 0
				or (signals ~= nil and progress ~= nil and signals(progress, speed))
			throttle, steer = math.max(0, throttle), 0
		else
			local requested = if throttle < 0 then -1 elseif throttle > 0 then 1 else direction
			if requested ~= direction then
				brake = true
				if math.abs(speed) < 0.6 then
					dwell += dt
					if dwell >= cfg.DirectionSwitchDelay then
						direction, dwell = requested, 0
						brake = parked or fault ~= nil
					end
				else
					dwell = 0
				end
			else
				dwell = 0
			end
		end
		local maxSpeed = if direction < 0 then cfg.ReverseSpeed else cfg.ForwardSpeed
		local target = steer * cfg.MaxSteeringDegrees / (1 + math.abs(speed) / 45)
		local rate = if steer == 0 then cfg.CenteringRate else cfg.SteeringRate
		steering += math.clamp(target - steering, -rate * dt, rate * dt)
		local quarter = mass / #car.wheels
		local load = quarter * workspace.Gravity
		local stiffness = load / cfg.SuspensionSag
		local damping = 2 * cfg.DampingRatio * math.sqrt(stiffness * quarter)
		local implicitMass = mass * modalFraction
		local combined = damping + stiffness * dt
		local supportDenominator = 1 + combined * dt / implicitMass
		local grounded = 0
		visualTime += dt
		for _, wheel in car.wheels do
			local angle = if wheel.front and not route then steering else 0
			local heading = if route
				then forward
				else (root.CFrame * CFrame.Angles(0, -math.rad(angle), 0)).LookVector
			local origin = root.CFrame:PointToWorldSpace(wheel.mount)
			local reach = cfg.WheelRadius + cfg.SuspensionRestLength + cfg.SuspensionDroop
			local weight, lengthSum, position, normal, surfaceVelocity =
				0, 0, Vector3.zero, Vector3.zero, Vector3.zero
			if root.CFrame.UpVector.Y > 0.2 then
				for i = -1, 1 do
					local hit = workspace:Raycast(
						origin + heading * (i * 0.75),
						-root.CFrame.UpVector * reach,
						params
					)
					if hit and hit.Normal.Y > 0.4 then
						local w = if i == 0 then 2 else 1
						weight += w
						lengthSum += hit.Distance * w
						position += hit.Position * w
						normal += hit.Normal * w
						surfaceVelocity += hit.Instance:GetVelocityAtPosition(hit.Position) * w
					end
				end
			end
			local force, suspensionLength =
				Vector3.zero, cfg.SuspensionRestLength + cfg.SuspensionDroop
			if weight > 0 then
				grounded += 1
				position, normal, surfaceVelocity =
					position / weight, normal.Unit, surfaceVelocity / weight
				suspensionLength = math.clamp(
					lengthSum / weight - cfg.WheelRadius,
					0.1,
					cfg.SuspensionRestLength + cfg.SuspensionDroop
				)
				local velocity = root:GetVelocityAtPosition(position) - surfaceVelocity
				local support = math.clamp(
					(
						stiffness * (cfg.SuspensionRestLength - suspensionLength)
						- combined * velocity:Dot(normal)
						+ combined * dt * load * normal.Y / implicitMass
					) / supportDenominator,
					0,
					load * cfg.MaxSuspensionLoad
				)
				local tangentForward = heading - normal * heading:Dot(normal)
				tangentForward = tangentForward.Unit
				local lateral = tangentForward:Cross(normal)
				local longitudinal = velocity:Dot(tangentForward)
				local gravity = Vector3.new(0, -workspace.Gravity, 0) * quarter
				local resistance = if math.abs(throttle) > 0.01
					then cfg.DriveResistance
					else cfg.CoastResponse
				local longitudinalForce = if brake
					then math.clamp(
						-longitudinal * quarter * cfg.BrakeResponse - gravity:Dot(tangentForward),
						-quarter * cfg.BrakeDeceleration,
						quarter * cfg.BrakeDeceleration
					)
					else throttle * quarter * cfg.Acceleration * math.clamp(
						(maxSpeed - math.abs(speed)) / 4,
						0,
						1
					) - longitudinal * quarter * resistance - gravity:Dot(tangentForward)
				local sideForce = if route
					then 0
					else math.clamp(
						-velocity:Dot(lateral) * quarter * cfg.LateralResponse
							- gravity:Dot(lateral),
						-quarter * cfg.MaxLateralAcceleration,
						quarter * cfg.MaxLateralAcceleration
					)
				local tangent = tangentForward * longitudinalForce + lateral * sideForce
				local grip = support * cfg.TireFriction
				if tangent.Magnitude > grip then
					tangent *= grip / tangent.Magnitude
				end
				force = normal * support + tangent
				wheel.attachment.Position = root.CFrame:PointToObjectSpace(position)
				wheel.spin = (wheel.spin - longitudinal / cfg.WheelRadius * dt) % (2 * math.pi)
			end
			wheel.force.Force = force
			if visualTime >= cfg.VisualInterval then
				wheel.joint.C0 = CFrame.new(wheel.mount - Vector3.yAxis * suspensionLength)
					* CFrame.Angles(0, -math.rad(angle), 0)
					* CFrame.Angles(wheel.spin, 0, 0)
			end
		end
		if guide and align then
			align.Enabled = projection ~= nil and fault == nil and grounded >= 2
			if align.Enabled then
				align.CFrame = CFrame.lookAt(Vector3.zero, forward)
				local correction = projection.Position
					- Vector3.new(root.Position.X, 0, root.Position.Z)
				local sideways = root.AssemblyLinearVelocity
					- forward * root.AssemblyLinearVelocity:Dot(forward)
				local acceleration = correction * cfg.RouteGuideGain
					- Vector3.new(sideways.X, 0, sideways.Z) * cfg.RouteGuideDamping
				if acceleration.Magnitude > cfg.MaxGuideAcceleration then
					acceleration = acceleration.Unit * cfg.MaxGuideAcceleration
				end
				guide.Force = acceleration * mass
			else
				guide.Force = Vector3.zero
			end
		end
		if visualTime >= cfg.VisualInterval then
			visualTime = 0
			car.model:SetAttribute("GroundedWheels", grounded)
			car.model:SetAttribute("ServiceSteeringDegrees", steering)
			car.model:SetAttribute("ServiceFault", fault)
			car.model:SetAttribute("RouteProgress", progress)
			car.model:SetAttribute("RouteError", projection and projection.Distance or nil)
		end
		return speed
	end
	return { step = step, clear = clear }
end

function Factory.create(
	parent: Instance,
	origin: CFrame,
	kind: string,
	options: any?
): (any?, string)
	local cfg, appearance = description(kind)
	if not cfg or not validFrame(origin) then
		return nil, "InvalidServiceSpawn"
	end
	if active >= Definitions.MaximumActive then
		return nil, "ServiceFleetFull"
	end
	local prepared, problem = Factory.prepare(kind)
	if not prepared then
		return nil, problem
	end
	-- Preparation can yield. Reserve after it and before any assembly bake yields.
	if active >= Definitions.MaximumActive then
		return nil, "ServiceFleetFull"
	end
	local lineId = options and options.TransitLineId
	local line = lineId and CityRegistry and CityRegistry.Transit.Lines[lineId]
	if lineId and (not line or line.Kind ~= kind) then
		return nil, "InvalidRequest"
	end
	local displayName = if line then PublicLines.title(line) else cfg.Name
	local route = if cfg.Mode == "GuidedTram"
		then Routes.get((options and options.TransitLineId) or cfg.RouteId)
		else nil
	if route then
		local projection = Routes.project(route, origin.Position)
		if not projection or projection.Distance > cfg.RouteCorridor then
			return nil, "TramSpawnOutsideTrack"
		end
	end
	for _, group in { "RPVehicle", "RPCharacter", "RPServiceInterior" } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable("RPServiceInterior", "RPCharacter", true)
	active += 1
	local reserved = true
	local function releaseSlot()
		if reserved then
			reserved = false
			active -= 1
		end
	end
	local car: any = nil
	local ok, result = pcall(function()
		local name = if options and type(options.Name) == "string"
			then string.sub(options.Name, 1, 70)
			else "Service_" .. cfg.Id
		local definition: any = cfg
		if appearance then
			local art = table.clone(appearance)
			if cfg.Id == "taxi" then
				art.Paint = Color3.fromRGB(210, 174, 73)
			end
			definition = table.clone(Default)
			definition.DriverOffset =
				Vector3.new(Default.DriverOffset.X, appearance.SeatY, Default.DriverOffset.Z)
			definition.ModelName = name
			car = CarFactory.create(parent, origin, definition, art)
			-- The accepted factory can yield while baking paint. This single spawn
			-- placement restores the requested pose before the controller is exposed.
			car.chassis.Anchored = true
			car.model:PivotTo(origin)
			car.chassis.AssemblyLinearVelocity, car.chassis.AssemblyAngularVelocity =
				Vector3.zero, Vector3.zero
		else
			car = heavyCar(parent, origin, cfg, name)
		end
		car.prompt.Enabled, car.prompt.ObjectText = false, displayName
		if line then
			mountDestinationBoard(car, line)
		end
		car.model:SetAttribute("VehicleKind", kind)
		if kind == "Tram" then
			game:GetService("CollectionService"):AddTag(car.model, "SamaraServiceTram")
		end
		car.model:SetAttribute("ServiceKind", cfg.Id)
		car.model:SetAttribute("DoorsOpen", true)
		if options and finite(options.OwnerUserId) then
			car.model:SetAttribute("OwnerUserId", options.OwnerUserId)
		end
		local record: any = {
			car = car,
			kind = kind,
			definition = definition,
			config = cfg,
			displayName = displayName,
			passengerSeats = {},
			destroyed = false,
		}
		local connections = {}
		for index, offset in cfg.Passengers do
			local seat = Instance.new("Seat")
			seat.Name, seat.Size, seat.CFrame =
				"PassengerSeat" .. index, Vector3.new(1.8, 0.25, 1.8), origin * CFrame.new(offset)
			seat.Massless, seat.Transparency, seat.CanCollide, seat.CanTouch, seat.CanQuery, seat.Disabled =
				true, 1, false, false, false, true
			seat.Parent = car.model
			weld(car.chassis, seat)
			table.insert(record.passengerSeats, seat)
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name, prompt.ActionText, prompt.ObjectText =
				"EnterServicePassenger", L10n.source("Text.bf88b1e6c05a"), displayName
			prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Enabled =
				Enum.KeyCode.F, 10, false, false
			prompt.Parent = seat
		end
		car.passengerSeats, car.passengerSeat = record.passengerSeats, record.passengerSeats[1]
		record.passengerSeat = car.passengerSeat
		record.physics = if appearance
			then AcceptedPhysics.new(car, Default)
			else heavyPhysics(car, cfg, route, options and options.TransitLineId)
		local function ownership()
			if not car.chassis.Anchored and car.chassis.Parent then
				car.chassis:SetNetworkOwner(nil)
			end
		end
		function record.wake()
			if record.destroyed then
				return
			end
			car.chassis.Anchored = false
			record.physics.clear()
			ownership()
		end
		function record.inBounds(): boolean
			return bounded(car.chassis.Position)
		end
		function record.setDoorsOpen(value: boolean): boolean
			if
				record.destroyed
				or car.chassis.AssemblyLinearVelocity.Magnitude > cfg.BoardingSpeed
			then
				return false
			end
			car.model:SetAttribute("DoorsOpen", value == true)
			return true
		end
		function record.canBoardPassenger(human: Humanoid, index: number?): (boolean, string)
			if record.destroyed or (index ~= nil and (not finite(index) or index % 1 ~= 0)) then
				return false, "PassengerUnavailable"
			end
			local seat = record.passengerSeats[index or 1]
			local character = human.Parent
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if
				not seat
				or seat.Occupant
				or human.Health <= 0
				or human.SeatPart ~= nil
				or not root
				or not root:IsA("BasePart")
				or not bounded(root.Position)
			then
				return false, "PassengerUnavailable"
			end
			if
				car.chassis.AssemblyLinearVelocity.Magnitude > cfg.BoardingSpeed
				or not car.model:GetAttribute("DoorsOpen")
			then
				return false, "StopAndOpenDoors"
			end
			if
				(root.Position - seat.Position).Magnitude > cfg.BoardingRadius
				and not Factory.platformAccess(record, human)
			then
				return false, "PassengerTooFar"
			end
			return true, "PassengerEligible"
		end
		function record.boardPassenger(human: Humanoid, index: number?): (boolean, string)
			local allowed, reason = record.canBoardPassenger(human, index)
			if not allowed then
				return false, reason
			end
			local seat = record.passengerSeats[index or 1]
			seat:Sit(human)
			ownership()
			task.defer(ownership) -- SeatWeld creation can occur after Sit returns.
			return true, "PassengerSeatingRequested"
		end
		local function eject(seat: Seat | VehicleSeat)
			local human = seat.Occupant
			if human then
				human.Sit = false
				local joint = seat:FindFirstChild("SeatWeld")
				if joint then
					joint:Destroy()
				end
			end
		end
		function record.ejectPassengers()
			for _, seat in record.passengerSeats do
				eject(seat)
			end
		end
		function record.ejectAll()
			record.ejectPassengers()
			eject(car.seat)
		end
		function record.reset(frame: CFrame, emergency: boolean?): (boolean, string)
			if record.destroyed or not validFrame(frame) then
				return false, "InvalidResetPose"
			end
			if route then
				local projection = Routes.project(route, frame.Position)
				if not projection or projection.Distance > cfg.RouteCorridor then
					return false, "TramResetOutsideTrack"
				end
			end
			if
				not emergency
				and car.chassis.AssemblyLinearVelocity.Magnitude > cfg.BoardingSpeed
			then
				return false, "StopBeforeReset"
			end
			record.ejectAll()
			task.wait()
			car.chassis.Anchored = true
			car.model:PivotTo(frame)
			car.chassis.AssemblyLinearVelocity, car.chassis.AssemblyAngularVelocity =
				Vector3.zero, Vector3.zero
			record.physics.clear()
			car.model:SetAttribute("DoorsOpen", true)
			return true, "ResetParked"
		end
		local released = false
		local function release()
			if released then
				return
			end
			released, record.destroyed = true, true
			releaseSlot()
			for _, connection in connections do
				connection:Disconnect()
			end
		end
		function record.destroy(force: boolean?): (boolean, string)
			if record.destroyed then
				return true, "AlreadyDestroyed"
			end
			local occupied = car.seat.Occupant ~= nil
			for _, seat in record.passengerSeats do
				occupied = occupied or seat.Occupant ~= nil
			end
			if occupied and not force then
				return false, "OccupantsMustExit"
			end
			record.ejectAll()
			record.physics.clear()
			release()
			car.model:Destroy()
			return true, "Destroyed"
		end
		for _, seat in { car.seat, table.unpack(record.passengerSeats) } do
			table.insert(
				connections,
				seat:GetPropertyChangedSignal("Occupant"):Connect(function()
					ownership()
					local human = car.seat.Occupant
					local player = if human and human.Parent
						then Players:GetPlayerFromCharacter(human.Parent)
						else nil
					car.model:SetAttribute("DriverUserId", if player then player.UserId else 0)
				end)
			)
		end
		table.insert(
			connections,
			car.model.Destroying:Connect(function()
				record.ejectAll()
				release()
			end)
		)
		return record
	end)
	if not ok then
		releaseSlot()
		if car and car.model then
			car.model:Destroy()
		end
		return nil, "ServiceFactoryFailure:" .. tostring(result)
	end
	return result, "CreatedParked"
end

return Factory
