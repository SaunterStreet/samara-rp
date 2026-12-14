--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Map = require(ReplicatedStorage.Shared.world.DistrictMap)
local Brands = require(ReplicatedStorage.Shared.world.Brands)
local Meshes = require(script.Parent.MeshLibrary)
local Traffic = require(script.Parent.TrafficService)
local Quay = require(script.Parent.QuayFactory)
local Courtyards = require(script.Parent.CourtyardFactory)
local Spaces = require(script.Parent.LandmarkSpaces)
local Commercial = require(script.Parent.CommercialSpaces)
local Retail = require(script.Parent.RetailSpaces)
local Residential = require(script.Parent.ResidentialSpaces)
local StreetVehicles = require(script.Parent.StreetVehicles)
local Pedestrians = require(script.Parent.PedestrianService)
local ArrivalDetails = require(script.Parent.ArrivalDetails)
local City = {}

local function distanceToSegment(point: Vector2, a: Vector2, b: Vector2): number
	local delta = b - a
	return (point - (a + delta * math.clamp(
		(point - a):Dot(delta) / math.max(delta:Dot(delta), 0.001),
		0,
		1
	))).Magnitude
end

function City.create(parent: Instance): any
	local started = os.clock()
	local dealership: any
	workspace:SetAttribute("VisualsReady", false)
	local model = Instance.new("Model")
	model.Name, model.Parent = "SamaraDistrict", parent
	local colors = {
		road = Color3.fromRGB(86, 91, 94),
		paving = Color3.fromRGB(187, 183, 166),
		grass = Color3.fromRGB(129, 144, 105),
		white = Color3.fromRGB(229, 224, 203),
		ink = Color3.fromRGB(44, 60, 65),
	}
	local function part(
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material?,
		collision: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
		p.Material, p.Anchored, p.CanTouch = material or Enum.Material.SmoothPlastic, true, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide, p.CanQuery = collision ~= false, collision ~= false
		p.Parent = model
		return p
	end
	local function proxy(name: string, size: Vector3, frame: CFrame): Part
		local p = part(name, size, frame, colors.ink)
		p.Transparency = 1
		p:SetAttribute("CollisionProxy", true)
		return p
	end
	local function label(
		name: string,
		value: string,
		frame: CFrame,
		width: number,
		color: Color3?
	): Part
		local p = part(
			name,
			Vector3.new(width, math.min(2.3, width * 0.08), 0.12),
			frame,
			color or colors.ink,
			nil,
			false
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.Parent =
			Enum.NormalId.Front, Vector2.new(p.Size.X * 80, p.Size.Y * 80), p
		local text = Instance.new("TextLabel")
		text.Size, text.BackgroundTransparency, text.Font =
			UDim2.fromScale(1, 1), 1, Enum.Font.GothamBold
		text.Text, text.TextColor3, text.TextScaled, text.Parent = value, colors.white, true, gui
		if name == "VolgaName" or name == "ExamParking" or string.sub(name, -5) == "Label" then
			local supportHeight = math.max(0.1, frame.Position.Y - math.min(2.3, width * 0.08) / 2)
			for _, side in { -1, 1 } do
				part(
					name .. "Mount",
					Vector3.new(0.12, supportHeight, 0.12),
					frame
						* CFrame.new(
							side * width * 0.34,
							-frame.Position.Y + supportHeight / 2,
							0.18
						),
					colors.ink,
					Enum.Material.Metal,
					false
				)
			end
		end
		return p
	end
	local function shore(x: number): number
		for i = 2, #Map.Coast do
			local a, b = Map.Coast[i - 1], Map.Coast[i]
			if x <= b.X then
				return a.Y + (b.Y - a.Y) * math.clamp((x - a.X) / (b.X - a.X), 0, 1)
			end
		end
		return Map.Coast[#Map.Coast].Y
	end
	-- Low-cost collidable land blocks under a continuous waterfront treatment.
	for x = Map.Min.X, Map.Max.X, 20 do
		local north = math.max(shore(x - 10), shore(x + 10)) + 31
		part(
			"Land",
			Vector3.new(20, 6, Map.Max.Y - north),
			CFrame.new(x, -3, (Map.Max.Y + north) / 2),
			colors.grass,
			Enum.Material.Grass
		)
	end
	workspace.Terrain:FillBlock(
		CFrame.new(0, -19, -1250),
		Vector3.new(3000, 16, 1800),
		Enum.Material.Water
	)
	workspace.Terrain.WaterColor, workspace.Terrain.WaterTransparency =
		Color3.fromRGB(58, 101, 119), 0.3
	workspace.Terrain.WaterWaveSize, workspace.Terrain.WaterWaveSpeed = 0.12, 8
	local spawn = Instance.new("SpawnLocation")
	spawn.Name, spawn.Anchored, spawn.Neutral, spawn.Duration = "CitySpawn", true, true, 0
	spawn.Size, spawn.Position, spawn.Transparency = Vector3.new(8, 0.6, 8), Map.Spawn, 1
	-- Invisible spawn marker must not lift feet above the visible station paving.
	spawn.CanCollide, spawn.CanTouch, spawn.CanQuery = false, false, false
	spawn.CFrame =
		CFrame.lookAt(Map.Spawn, Vector3.new(Map.SpawnLookAt.X, Map.Spawn.Y, Map.SpawnLookAt.Z))
	spawn.Parent = model

	local segments = {}
	for _, road in Map.Roads do
		for i = 2, #road.Points do
			local a, b = road.Points[i - 1], road.Points[i]
			local av, bv = Vector2.new(a[1], a[2]), Vector2.new(b[1], b[2])
			if (av - bv).Magnitude < 0.3 then
				continue
			end
			table.insert(segments, { a = av, b = bv, road = road })
		end
	end
	local function strip(
		name: string,
		a: Vector2,
		b: Vector2,
		width: number,
		height: number,
		color: Color3,
		material: Enum.Material?,
		top: number?,
		collision: boolean?
	): Part
		local center = (a + b) / 2
		local angle = math.atan2(b.X - a.X, b.Y - a.Y)
		return part(
			name,
			Vector3.new(width, height, (b - a).Magnitude + 0.6),
			CFrame.new(center.X, (top or height) - height / 2, center.Y)
				* CFrame.Angles(0, angle, 0),
			color,
			material,
			collision
		)
	end
	for _, segment in segments do
		local a, b, road = segment.a, segment.b, segment.road
		strip("Sidewalk", a, b, road.Width + 20, 0.18, colors.paving, Enum.Material.Concrete)
		strip(
			if road.Pedestrian then "LeningradskayaPromenade" else "Road",
			a,
			b,
			road.Width,
			0.22,
			if road.Pedestrian then Color3.fromRGB(176, 166, 145) else colors.road,
			if road.Pedestrian then Enum.Material.Cobblestone else Enum.Material.Asphalt
		)
		local delta = b - a
		local right = Vector2.new(delta.Y, -delta.X).Unit
		if not road.Pedestrian and not road.Service then
			for d = 6, delta.Magnitude - 6, 30 do
				local point = a + delta.Unit * d
				local crossing = false
				for _, other in segments do
					if
						other.road.Name ~= road.Name
						and distanceToSegment(point, other.a, other.b) < 24
					then
						crossing = true
						break
					end
				end
				if not crossing then
					strip(
						"LaneDash",
						point,
						point + delta.Unit * 10,
						0.35,
						0.025,
						colors.white,
						nil,
						0.245,
						false
					)
				end
			end
		end
		for _, side in { -1, 1 } do
			local runStart: number? = nil
			local function flush(finish: number)
				if runStart then
					strip(
						"Curb",
						a + delta.Unit * runStart + right * (side * (road.Width / 2 + 0.25)),
						a + delta.Unit * finish + right * (side * (road.Width / 2 + 0.25)),
						0.45,
						0.4,
						colors.paving,
						Enum.Material.Concrete
					)
					runStart = nil
				end
			end
			for d = 4, delta.Magnitude - 4, 12 do
				local point = a + delta.Unit * d
				local curb = point + right * (side * (road.Width / 2 + 0.25))
				local clear = true
				for _, other in segments do
					if
						(
							other.road.Name ~= road.Name
							and distanceToSegment(point, other.a, other.b)
								< other.road.Width / 2 + 8
						)
						or (
							other ~= segment
							and distanceToSegment(curb, other.a, other.b)
								< other.road.Width / 2 - 0.25
						)
					then
						clear = false
						break
					end
				end
				-- A 26-stud driveway connects the school lot to the street; no curb to climb.
				if math.abs(curb.X - 430) < 13 and curb.Y > 283 and curb.Y < 286 then
					clear = false
				end
				-- Dealer parking has a continuous turning aisle across its service driveway.
				if road.Name == "Service3" and curb.Y >= 42 and curb.Y <= 88 then
					clear = false
				end
				if clear then
					if not runStart then
						runStart = math.max(0, d - 5.8)
					end
				else
					flush(math.max(0, d - 6))
				end
			end
			flush(delta.Magnitude)
		end
	end
	for _, area in Map.ParkingAreas do
		part(
			area.Name,
			Vector3.new(area.W, 0.25, area.D),
			CFrame.new(area.X, 0.125, area.Z),
			colors.road,
			Enum.Material.Asphalt
		)
		if area.Name == "SchoolYard" then
			-- 12 x 20 stud bays clear the measured 8.86 x 14.58 stud body by >=30%.
			-- North-facing bays occupy the south edge; the course/aisle stays open.
			for x = 362, 494, 12 do
				part(
					"SchoolParkingLine",
					Vector3.new(0.18, 0.025, 20),
					CFrame.new(x, 0.28, 371),
					colors.white,
					nil,
					false
				)
			end
		else
			for offset = -area.W / 2 + 6, area.W / 2 - 6, 15 do
				part(
					"ParkingLine",
					Vector3.new(0.2, 0.025, math.min(area.D - 3, 13)),
					CFrame.new(area.X + offset, 0.265, area.Z),
					colors.white,
					nil,
					false
				)
			end
		end
	end
	require(script.Parent.DrivingSchoolScene).create(model)

	-- Authoring assets are cached as static shared content, then instanced throughout the district.
	local names, seen =
		{
			"Kiosk",
			"SamaraRailStationUpper",
			"VolnaBody",
			"CarWheel",
			"DeliveryMopedBody",
			"MopedWheel",
			"Railing",
			"LindenTree",
			"CourtyardSet",
			"StreetLantern",
			"RoadSign",
			"BusShelter",
			"Playground",
			"WasteShelter",
			"BushCluster",
			"TrafficMast",
			"RetailShelf",
			"RetailFridge",
			"RetailCheckout",
			"RetailCart",
			"YardPingPong",
			"DryingFrame",
			"UtilityCabinet",
		}, {}
	for _, name in names do
		seen[name] = true
	end
	for _, entry in Map.Buildings do
		if not seen[entry.Asset] then
			table.insert(names, entry.Asset)
			seen[entry.Asset] = true
		end
	end
	Meshes.prepareAll(names)

	for _, entry in Map.Buildings do
		local frame = CFrame.new(entry.X, 0, entry.Z)
			* CFrame.Angles(0, math.rad(entry.Yaw or 0), 0)
		if entry.Asset == "CarShowroom" then
			dealership = require(script.Parent.DealerScene).create(model)
			continue
		end
		-- Factory art has a 0.8-high floor; the established walkable proxy tops at 0.3.
		local artFrame = if entry.Asset == "FactoryHall"
			then frame * CFrame.new(0, -0.5, 0)
			else frame
		local visual = Meshes.place(entry.Asset, model, artFrame, entry.Scale)
		if entry.Asset == "SamaraRailStation" then
			-- Two authored assets share one station/streaming boundary and frame.
			-- The split preserves every face while keeping each asset below 24k.
			Meshes.place("SamaraRailStationUpper", visual, frame, entry.Scale)
		end
		visual.Name = entry.Id
		visual:SetAttribute("BuildingId", entry.Id)
		visual:SetAttribute("CourtyardId", entry.CourtyardId)
		visual:SetAttribute("Residential", entry.Residential == true)
		require(script.Parent.InstitutionDetails).create(entry, frame, visual)
		if Commercial.supports(entry) then
			Commercial.create(entry, frame, visual, part, proxy)
		elseif Retail.supports(entry) then
			Retail.create(entry, frame, visual, part, proxy)
		elseif entry.Id == "Leningrad1_4" then
			Spaces.bankInterior(visual, frame, part)
		elseif Residential.supports(entry) then
			Residential.create(entry, frame, visual, part, proxy)
		elseif entry.Collision then
			Spaces.collisions(entry, frame, proxy)
			if entry.Collision == "Station" then
				Spaces.stationInterior(visual, frame, part)
			end
		elseif entry.Open then
			proxy(
				"FactoryBack",
				Vector3.new(entry.W, 22, 1),
				frame * CFrame.new(0, 11, entry.D / 2)
			)
			for _, side in { -1, 1 } do
				proxy(
					"FactorySide",
					Vector3.new(1, 22, entry.D),
					frame * CFrame.new(side * entry.W / 2, 11, 0)
				)
			end
			proxy("FactoryRoof", Vector3.new(entry.W, 1, entry.D), frame * CFrame.new(0, 25, 0))
			part(
				"FactoryFloor",
				Vector3.new(entry.W, 0.3, entry.D),
				frame * CFrame.new(0, 0.15, 0),
				colors.paving,
				Enum.Material.Concrete
			)
		elseif entry.Passage then
			local sideWidth = (entry.W - 10) / 2
			for _, side in { -1, 1 } do
				proxy(
					"PassageSide",
					Vector3.new(sideWidth, entry.H, entry.D),
					frame * CFrame.new(side * (5 + sideWidth / 2), entry.H / 2, 0)
				)
			end
			proxy(
				"PassageCeiling",
				Vector3.new(10, entry.H - 12.2, entry.D),
				frame * CFrame.new(0, (entry.H + 12.2) / 2, 0)
			)
		else
			proxy(
				"Building_" .. entry.Asset,
				Vector3.new(entry.W, entry.H, entry.D),
				frame * CFrame.new(0, entry.H / 2, 0)
			)
		end
		if not Commercial.supports(entry) and not Retail.supports(entry) then
			Spaces.shopfronts(model, entry, frame, part, label)
		end
		if entry.Brand then
			Spaces.brandSign(
				entry.Brand,
				frame
					* CFrame.new(
						0,
						entry.SignY or math.min(entry.H - 2, 13),
						-entry.D / 2 - (if entry.Shops then 2.3 else 0.55)
					),
				math.min(entry.W - 6, 55),
				part
			)
		end
	end
	Quay.create(model, Map, shore)
	Courtyards.create(model, Map.Courtyards)
	require(script.Parent.UrbanBoundary).create(model, Map)
	require(script.Parent.PedestrianStreet).create(model)
	StreetVehicles.create(model, Map)
	if require(script.Parent.CityActivityConfig).BackgroundPedestrians then
		Pedestrians.start(model)
	end

	Spaces.create(model, Map, part, label, strip)
	ArrivalDetails.create(model, part)
	require(script.Parent.ImpoundLot).create(model)

	local prompts, deliveryPrompts, stationPrompts = {}, {}, {}
	for name, position in Map.Locations do
		local terminal = part(
			name .. "Terminal",
			Vector3.new(1.4, 2.5, 0.8),
			CFrame.new(position + Vector3.new(0, 1.25, 0)),
			if name == "Depot" then Brands.Courier.Color else colors.ink
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.KeyboardKeyCode, prompt.RequiresLineOfSight =
			name, Enum.KeyCode.F, false
		prompt.ActionText = if name == "Depot"
			then L10n.source("Text.bbd199cbea50")
			elseif name == "Dealer" then L10n.source("Text.f698657835c5")
			elseif name == "Garage" then L10n.source("Text.7294d5d1ae13")
			elseif name == "Factory" then L10n.source("Text.1781eebc8969")
			else L10n.source("Text.ea505559c89a")
		prompt.ObjectText, prompt.MaxActivationDistance = L10n.source("Text.457cffb1b42d"), 12
		prompt.Parent = terminal
		prompts[name] = prompt
	end
	local locations = table.clone(Map.Locations)
	locations.Fuel = require(script.Parent.Parent.game.DealerConfig).FuelPump
	require(script.Parent.CivicSpaces).create(part, label, prompts, locations)
	local stationNames =
		require(game:GetService("ReplicatedStorage").Shared.localization.FactoryStationNames)
	for name, pos in Map.Stations do
		local bench = part(
			"Station_" .. name,
			Vector3.new(6, 2, 3),
			CFrame.new(pos + Vector3.new(0, 1, 0)),
			Color3.fromRGB(137, 147, 144),
			Enum.Material.Metal
		)
		for side = -1, 1, 2 do
			part(
				"BenchLeg",
				Vector3.new(0.3, 1.5, 2.5),
				CFrame.new(pos + Vector3.new(side * 2.5, 0.3, 0)),
				colors.ink,
				Enum.Material.Metal,
				false
			)
		end
		label(
			name .. "Label",
			L10n.source(stationNames[name]),
			CFrame.new(pos + Vector3.new(0, 3.5, 0)),
			6
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"FactoryStation", L10n.source("Text.43f6f62a3ae6"), L10n.source(stationNames[name])
		prompt.KeyboardKeyCode, prompt.RequiresLineOfSight, prompt.MaxActivationDistance =
			Enum.KeyCode.F, false, 8
		prompt.Parent = bench
		stationPrompts[name] = prompt
	end
	for _, address in Map.Deliveries do
		local anchor = part(
			"Delivery_" .. address.Id,
			Vector3.new(0.8, 1.3, 0.15),
			CFrame.new(address.Position + Vector3.new(0, 1.8, 0)),
			Brands.Courier.Color,
			nil,
			false
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			address.Id, L10n.source("Text.a746d4e94436"), address.Title
		prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.HoldDuration =
			Enum.KeyCode.F, 10, false, 0.5
		prompt.Parent = anchor
		deliveryPrompts[address.Id] = prompt
	end
	Traffic.start(model, Map.TrafficJunctions, Map.TrafficApproaches)

	Lighting.ClockTime, Lighting.Brightness, Lighting.GlobalShadows = 14.6, 2.2, true
	Lighting.Ambient, Lighting.OutdoorAmbient =
		Color3.fromRGB(74, 79, 84), Color3.fromRGB(135, 139, 140)
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale, Lighting.ExposureCompensation =
		0.65, 0.75, 0.05
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Density, atmosphere.Offset, atmosphere.Haze, atmosphere.Glare = 0.22, 0.12, 1.1, 0.05
	atmosphere.Color, atmosphere.Decay, atmosphere.Parent =
		Color3.fromRGB(211, 221, 220), Color3.fromRGB(151, 160, 159), Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name, grade.Contrast, grade.Saturation, grade.TintColor, grade.Parent =
		"SamaraDaylight", 0.04, -0.06, Color3.fromRGB(255, 251, 242), Lighting
	local production = require(script.Parent.ProductionDistrict).create(model)
	require(script.Parent.ProductionWaterfront).create(model)
	for name, position in production.locations do
		locations[name] = position
	end
	for name, prompt in production.servicePrompts do
		prompts[name] = prompt
	end
	local taxi = require(script.Parent.TaxiSpaces).configure(model)
	local transport = require(script.Parent.TransportWorkSpaces).configure(model)
	require(script.Parent.CreatorWorld).create(model)
	workspace:SetAttribute("SceneBuildSeconds", os.clock() - started)
	workspace:SetAttribute("VisualsReady", true)
	return {
		model = model,
		dealer = dealership,
		locations = locations,
		prompts = prompts,
		deliveries = Map.Deliveries,
		deliveryPrompts = deliveryPrompts,
		stations = Map.Stations,
		stationPrompts = stationPrompts,
		course = Map.Course,
		jobPrompts = production.jobPrompts,
		occupations = production.occupations,
		occupationVisuals = production.occupationVisuals,
		taxi = taxi,
		transportWork = transport.definitions,
		transportPrompts = transport.prompts,
	}
end

return City
