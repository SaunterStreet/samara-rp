--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Content only: original counters on existing land, no income or hidden collider.
local Shared = game:GetService("ReplicatedStorage").Shared.world
local World = require(Shared.ProductionLayout)
local Routes = require(Shared.TransitRoutes)
local Meshes = require(script.Parent.MeshLibrary)
local Identity = require(script.Parent.CommercialIdentity)
local Spaces = {}
local kinds = { "CarCourier", "Sanitation", "Bus", "Tram", "Trolley" }
local function v3(raw: { number }): Vector3
	return Vector3.new(raw[1], raw[2], raw[3])
end
local function depot(kind: string): Vector3?
	for _, area in World.ParkingAreas do
		if area.Job == kind then
			return Vector3.new(area.X, 1, area.Z)
		end
	end
	return nil
end
local function curb(target: Vector3): (Vector3?, string?, number)
	local best, selected, gap = nil, nil, math.huge
	local p = Vector2.new(target.X, target.Z)
	for _, road in World.Roads do
		if road.Kind == "Pedestrian" then
			continue
		end
		local a, b = Vector2.new(road.A[1], road.A[2]), Vector2.new(road.B[1], road.B[2])
		local d = b - a
		if d.Magnitude < 1 then
			continue
		end
		local q = a + d * math.clamp((p - a):Dot(d) / d:Dot(d), 0, 1)
		local normal = Vector2.new(-d.Y, d.X).Unit
		local side = if (p - q):Dot(normal) >= 0 then 1 else -1
		local stop = q + normal * math.max(0, road.Width / 2 - 5) * side
		local distance = (p - stop).Magnitude
		if distance < gap then
			best, selected, gap = Vector3.new(stop.X, 1, stop.Y), road.Id, distance
		end
	end
	return best, selected, gap
end
local function insideBuilding(p: Vector3, padding: number): boolean
	for _, building in World.Buildings do
		local frame = CFrame.new(building.X, 0, building.Z)
			* CFrame.Angles(0, math.rad(building.Yaw or 0), 0)
		local q = frame:PointToObjectSpace(Vector3.new(p.X, 0, p.Z))
		if
			math.abs(q.X) < building.W / 2 + padding
			and math.abs(q.Z) < building.D / 2 + padding
		then
			return true
		end
	end
	return false
end
function Spaces.configure(parent: Model): any
	assert(
		not parent:FindFirstChild("TransportWorkSpaces"),
		"Transport work spaces already configured"
	)
	local model = Instance.new("Model")
	model.Name, model.Parent = "TransportWorkSpaces", parent
	local riders = Instance.new("Folder")
	riders.Name, riders.Parent = "TransitWorkRiders", model
	local definitions, prompts, hirePoints = {}, {}, {}
	local production = parent:FindFirstChild("ProductionDistrict")
	local workplaces = production and production:FindFirstChild("Workplaces")
	local function counter(name: string, position: Vector3, title: string, loading: boolean?): Model
		local frame = CFrame.new(position.X, 0.22, position.Z) * CFrame.Angles(0, -math.pi / 2, 0)
		local visual = Meshes.place(
			"UtilityCabinet",
			model,
			frame,
			if loading then Vector3.new(1.2, 0.5, 0.85) else Vector3.new(1, 0.8, 1)
		)
		visual.Name = name
		visual:SetAttribute("TransportWorkPoint", true)
		visual:SetAttribute("ReceivingPoint", not loading)
		local sign = Instance.new("Part")
		sign.Name, sign.Size, sign.CFrame =
			"ServiceCaption",
			Vector3.new(5.2, 1.5, 0.06),
			frame * CFrame.new(0, if loading then 3.1 else 4.1, -1.5)
		sign.Color, sign.Material = Color3.fromRGB(43, 69, 77), Enum.Material.Metal
		sign.Anchored, sign.CanCollide, sign.CanTouch, sign.CanQuery = true, false, false, false
		sign.Parent = visual
		Identity.text(sign, title, Color3.fromRGB(245, 236, 213), Enum.Font.GothamMedium)
		return visual
	end
	local function passageClear(from: Vector3, to: Vector3): boolean
		local steps = math.max(1, math.ceil((to - from).Magnitude / 2))
		for i = 0, steps do
			if insideBuilding(from:Lerp(to, i / steps), 2.5) then
				return false
			end
		end
		if parent:IsDescendantOf(workspace) then
			local delta = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
			if delta.Magnitude > 1 then
				local parameters = OverlapParams.new()
				parameters.FilterType, parameters.FilterDescendantsInstances =
					Enum.RaycastFilterType.Exclude, { model }
				local center = Vector3.new((from.X + to.X) / 2, 3, (from.Z + to.Z) / 2)
				for _, obstacle in
					workspace:GetPartBoundsInBox(
						CFrame.lookAt(center, center + delta),
						Vector3.new(5, 4, delta.Magnitude),
						parameters
					)
				do
					if obstacle.Anchored and obstacle.CanCollide then
						return false
					end
				end
			end
		end
		return true
	end
	for _, kind in kinds do
		local hub = World.JobHubs[kind]
		local office = workplaces and workplaces:FindFirstChild(kind .. "JobOffice")
		local terminal = office and office:FindFirstChild("OfficeTerminal")
		if hub and terminal and terminal:IsA("BasePart") then
			local prompt = terminal:FindFirstChild("TransportWork")
			if not prompt then
				prompt = Instance.new("ProximityPrompt")
				prompt.Name, prompt.Parent = "TransportWork", terminal
			end
			if prompt:IsA("ProximityPrompt") then
				prompt.ActionText, prompt.ObjectText = L10n.source("Text.bfa1d0024cc0"), hub.Name
				prompt.KeyboardKeyCode, prompt.RequiresLineOfSight, prompt.MaxActivationDistance =
					Enum.KeyCode.F, false, 10
				prompt:SetAttribute("Kind", kind)
				prompts[kind] = prompt
				hirePoints[kind] = terminal.Position
			end
		else
			warn("[TransportWorkSpaces] Missing existing office terminal: " .. kind)
		end
	end
	local deliveryHub = v3(World.JobHubs.CarCourier.Position)
	local loading = deliveryHub + Vector3.new(0, 0, -16)
	counter("LoadingBench", loading, L10n.source("Text.25b964684b65"), true)
	local deliveries, deliveryReady =
		{},
		prompts.CarCourier ~= nil and depot("CarCourier") ~= nil and not insideBuilding(loading, 3)
	for i, position in
		{ Vector3.new(1001, 1, 730), Vector3.new(1001, 1, 380), Vector3.new(1001, 1, 210) }
	do
		local parking, roadId, gap = curb(position)
		local title = L10n.source("Text.5bfd7d1bee6e") .. i
		local visual =
			counter("ReceivingPoint" .. i, position, L10n.source("Text.0b0d5b9e6196") .. title)
		local clear = parking ~= nil and gap <= 45 and passageClear(parking, position)
		visual:SetAttribute("WalkFromCurbClear", clear)
		visual:SetAttribute("ParkingRoadId", roadId)
		visual:SetAttribute("ParkingGap", gap)
		if clear then
			table.insert(deliveries, { Position = position, Parking = parking, Title = title })
		else
			deliveryReady = false
			warn("[TransportWorkSpaces] Receiving point blocked or too far from road: " .. i)
		end
	end
	if deliveryReady and #deliveries == 3 then
		definitions.CarCourier = {
			Hub = hirePoints.CarCourier,
			Loading = loading,
			Depot = depot("CarCourier"),
			Deliveries = deliveries,
			Route = Routes.drivingPath,
			RiderParent = model,
		}
	end
	local bins, sanitationReady = {}, prompts.Sanitation ~= nil and depot("Sanitation") ~= nil
	for i, position in
		{ Vector3.new(-671, 1, 750), Vector3.new(-671, 1, 950), Vector3.new(-450, 1, 1162) }
	do
		local parking, _, gap = curb(position)
		if parking and gap <= 45 and passageClear(parking, position) then
			table.insert(bins, {
				Position = position,
				Parking = parking,
				Title = L10n.source("Text.bb0b425a9089") .. i,
			})
		else
			sanitationReady = false
			warn("[TransportWorkSpaces] Collection point blocked: " .. i)
		end
	end
	if sanitationReady and #bins == 3 then
		definitions.Sanitation = {
			Hub = hirePoints.Sanitation,
			Loading = depot("Sanitation"),
			Depot = depot("Sanitation"),
			Bins = bins,
			Route = Routes.drivingPath,
			RiderParent = model,
		}
	end
	for _, kind in { "Bus", "Tram", "Trolley" } do
		if prompts[kind] then
			definitions[kind] = { Hub = hirePoints[kind], RouteId = kind, RiderParent = riders }
		end
	end
	model:SetAttribute("TramDepotHasRailSpur", false)
	local tramRoute = Routes.get("Tram")
	local hubProjection = Routes.project(tramRoute, v3(World.JobHubs.Tram.Position))
	local depotDistance = if hubProjection then hubProjection.Distance else -1
	model:SetAttribute("TramHubToRailStuds", depotDistance)
	for _, building in World.Buildings do
		if building.Usage == "Tram" then
			local projection = Routes.project(tramRoute, Vector3.new(building.X, 0, building.Z))
			if projection then
				model:SetAttribute("TramDepotToRailStuds", projection.Distance)
			end
			break
		end
	end
	model:SetAttribute(
		"GeometryCheck",
		"Building AABB and existing anchored colliders; route driving not verified"
	)
	warn(
		"[TransportWorkSpaces] Tram depot has no rail spur; tram spawns on existing track. Hub nearest-track distance="
			.. string.format("%.1f", depotDistance)
			.. "studs; this is not a traversable depot connection."
	)
	return { definitions = definitions, prompts = prompts }
end
return Spaces
