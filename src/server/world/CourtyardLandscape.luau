--!strict

local Meshes = require(script.Parent.MeshLibrary)
local Boundary = require(script.Parent.UrbanBoundary)
local Landscape = {}
local THEMES = {
	FactoryHomes = "WorkshopGarden",
	RailHomes = "FamilySport",
	HistoricCourt = "OldTownGarden",
	CosmicCourt = "PocketSport",
	BoulevardCourt = "ContemporaryGarden",
	RiverGarden = "RiverTerrace",
	TheatreNeighbors = "TheatreWalk",
	CosmicNeighbors = "NeighbourWalk",
	MarketCourt = "MarketBackGarden",
	ArrivalCourt = "ArrivalReadingGarden",
}
-- Authored stops preserve the existing courier's 42-stud vehicle-distance rule.
-- These are physical service paving, not new rewards or interaction mechanics.
local SERVICE_STOPS = {
	RailHomes = Vector2.new(275, 400),
	HistoricCourt = Vector2.new(-270, 105),
	CosmicCourt = Vector2.new(300, -112),
	BoulevardCourt = Vector2.new(150, -138),
	TheatreNeighbors = Vector2.new(-432, -139),
}

local function separation(p: Vector2, a: Vector2, b: Vector2): number
	local d = b - a
	return (p - a - d * math.clamp((p - a):Dot(d) / math.max(d:Dot(d), 0.001), 0, 1)).Magnitude
end

function Landscape.create(model: Model, court: any, index: number)
	local theme = THEMES[court.Name]
		or (
			if court.Name:find("RetailGarden")
				then "RetailServiceGarden"
				elseif index % 2 == 0 then "CycleGarden"
				else "QuietPocket"
		)
	model:SetAttribute("LandscapeTheme", theme)
	local function collider(name: string, frame: CFrame, size: Vector3)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Transparency = name, true, 1
		p.CanTouch, p.CanCollide, p.CanQuery = false, true, true
		p.CFrame, p.Size, p.Parent = frame, size, model
		p:SetAttribute("CollisionProxy", true)
	end
	local function planter(x: number, z: number, yaw: number?)
		local frame = CFrame.new(x, 0.2, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		Meshes.place("PlanterBarrier", model, frame)
		collider("PlanterContainer", frame * CFrame.new(0, 1, 0), Vector3.new(8, 2, 2.1))
	end
	local function walkOpening(p: Vector2): boolean
		for _, path in court.Paths do
			if
				separation(
					p,
					Vector2.new(path.From[1], path.From[2]),
					Vector2.new(path.To[1], path.To[2])
				) < 3.3
			then
				return true
			end
		end
		if court.Access then
			local gate = Vector2.new(court.Access[1][1], court.Access[1][2])
			if separation(p, Vector2.new(court.X, court.Z), gate) < 7 then
				return true
			end
		end
		return false
	end
	local stop = SERVICE_STOPS[court.Name]
	if stop and court.Access then
		local gate, street = court.Access[1], court.Access[2]
		local route = {
			Vector2.new(street[1], street[2]),
			Vector2.new(gate[1], gate[2]),
			Vector2.new(stop.X, court.Z + 5),
			stop,
		}
		local encoded = {}
		for i, p in route do
			table.insert(encoded, { p.X, p.Y })
			if i == 1 then
				continue
			end
			local a = route[i - 1]
			local delta, middle = p - a, (a + p) / 2
			if delta.Magnitude < 0.1 then
				continue
			end
			local lane = Instance.new("Part")
			lane.Name, lane.Anchored, lane.CanTouch = "ServiceArrivalLane", true, false
			lane.Size = Vector3.new(6, 0.14, delta.Magnitude + 1)
			lane.CFrame = CFrame.new(middle.X, 0.2, middle.Y)
				* CFrame.Angles(0, math.atan2(delta.X, delta.Y), 0)
			lane.Material, lane.Color, lane.Parent =
				Enum.Material.Concrete, Color3.fromRGB(153, 155, 143), model
		end
		model:SetAttribute(
			"ServiceArrivalRoute",
			game:GetService("HttpService"):JSONEncode(encoded)
		)
		local pad = Instance.new("Part")
		pad.Name, pad.Anchored, pad.CanTouch = "DeliveryStopPaving", true, false
		pad.Position, pad.Size = Vector3.new(stop.X, 0.22, stop.Y), Vector3.new(7, 0.14, 9)
		pad.Material, pad.Color, pad.Parent =
			Enum.Material.Pavement, Color3.fromRGB(168, 165, 144), model
	end
	if court.Access and court.Kind == "Play" and court.W > 100 and court.D > 55 then
		local gate, sidewalk = court.Access[1], court.Access[2]
		-- The middle parking bay contains a decorative resident car. Approach the
		-- right-hand free bay; keep the bend clear of the playground gate planter.
		local parking = Vector2.new(court.X + court.W * 0.24 + 10, court.Z + court.D * 0.25)
		local route = {
			Vector2.new(sidewalk[1], sidewalk[2]),
			Vector2.new(gate[1], gate[2]),
			Vector2.new(parking.X, court.Z + 5),
			parking,
		}
		local encoded = {}
		for i, p in route do
			table.insert(encoded, { p.X, p.Y })
			if i == 1 then
				continue
			end
			local a = route[i - 1]
			local delta = p - a
			if delta.Magnitude < 0.1 then
				continue
			end
			local middle = (a + p) / 2
			local lane = Instance.new("Part")
			lane.Name, lane.Anchored, lane.CanTouch = "CourtDriveway", true, false
			lane.Size = Vector3.new(12, 0.18, delta.Magnitude + 1)
			lane.CFrame = CFrame.new(middle.X, 0.09, middle.Y)
				* CFrame.Angles(0, math.atan2(delta.X, delta.Y), 0)
			lane.Material, lane.Color, lane.Parent =
				Enum.Material.Asphalt, Color3.fromRGB(94, 101, 100), model
		end
		model:SetAttribute("DrivewayRoute", game:GetService("HttpService"):JSONEncode(encoded))
	end
	-- Long courts get a legible enclosing edge, interrupted by every actual doorway
	-- and the authored access. Pockets remain open to the walking frontage.
	if court.Kind ~= "Pocket" then
		local corners = {
			Vector2.new(court.X - court.W / 2, court.Z - court.D / 2),
			Vector2.new(court.X + court.W / 2, court.Z - court.D / 2),
			Vector2.new(court.X + court.W / 2, court.Z + court.D / 2),
			Vector2.new(court.X - court.W / 2, court.Z + court.D / 2),
		}
		for i, a in corners do
			local b = corners[i % 4 + 1]
			local delta = b - a
			local start: number? = nil
			local function flush(finish: number)
				if start then
					Boundary.fence(
						model,
						a + delta.Unit * start,
						a + delta.Unit * finish,
						"CourtPerimeterRail"
					)
				end
				start = nil
			end
			for d = 0, delta.Magnitude, 2 do
				if walkOpening(a + delta.Unit * d) then
					flush(math.max(0, d - 1))
				elseif not start then
					start = d
				elseif d - start >= 36 then
					flush(d)
				end
			end
			flush(delta.Magnitude)
		end
	end
	local play = model:FindFirstChild("PlaySurface")
	if play and play:IsA("BasePart") then
		local x, z, halfX, halfZ =
			play.Position.X, play.Position.Z, play.Size.X / 2 + 1, play.Size.Z / 2 + 1
		for _, side in { -1, 1 } do
			Boundary.fence(
				model,
				Vector2.new(x + side * halfX, z - halfZ),
				Vector2.new(x + side * halfX, z + halfZ),
				"PlaySideFence"
			)
			for _, endSide in { -1, 1 } do
				Boundary.fence(
					model,
					Vector2.new(x + endSide * 2, z + side * halfZ),
					Vector2.new(x + endSide * halfX, z + side * halfZ),
					"PlayGateFence"
				)
			end
			-- Offset a visible planter in front of the gate: walking takes a short dogleg.
			planter(x, z + side * (halfZ + 3.3))
		end
		play:SetAttribute("ProtectedPlayArea", true)
	end
	if theme == "FamilySport" or theme == "ContemporaryGarden" or theme == "PocketSport" then
		local x, z = court.X - court.W * 0.2, court.Z + court.D * 0.26
		local surface = Instance.new("Part")
		surface.Name, surface.Anchored, surface.CanTouch = "SportSurface", true, false
		surface.Size, surface.Position, surface.Color, surface.Material =
			Vector3.new(18, 0.18, 12),
			Vector3.new(x, 0.2, z),
			Color3.fromRGB(100, 126, 119),
			Enum.Material.Rubber
		surface.Parent = model
		Meshes.place("SportCourtKit", model, CFrame.new(x, 0.3, z))
	elseif theme == "WorkshopGarden" then
		local frame = CFrame.new(court.X - court.W * 0.32, 0.2, court.Z - court.D * 0.34)
		Meshes.place("CourtyardShed", model, frame)
		collider("ShedWalls", frame * CFrame.new(0, 3.3, 0), Vector3.new(8, 6.6, 6))
		local utility = CFrame.new(court.X - court.W * 0.4, 0.2, court.Z + court.D * 0.34)
		Meshes.place("UtilityCabinet", model, utility)
		collider("CabinetBody", utility * CFrame.new(0, 2.4, 0), Vector3.new(3, 4.2, 1.8))
	elseif theme == "TheatreWalk" or theme == "NeighbourWalk" then
		for _, side in { -1, 1 } do
			planter(court.X + side * court.W * 0.3, court.Z - side * court.D * 0.16, 90)
		end
	elseif theme == "RiverTerrace" or theme == "OldTownGarden" then
		for _, side in { -1, 1 } do
			planter(court.X + side * court.W * 0.3, court.Z + court.D * 0.28)
		end
	elseif theme == "RetailServiceGarden" then
		planter(court.X - court.W * 0.29, court.Z, 90)
	elseif theme == "CycleGarden" then
		-- Small shared bicycle parking, offset from the central through path.
		for _, side in { -1, 1 } do
			local frame = CFrame.new(court.X + court.W * 0.28, 0.2, court.Z + side * 5)
			Meshes.place("CycleRack", model, frame, 0.6)
		end
	else
		planter(court.X + court.W * 0.3, court.Z - court.D * 0.22, 90)
	end
	-- Small, deliberately located shared facilities outside the door/spine routes.
	if theme == "FamilySport" or theme == "ArrivalReadingGarden" then
		local frame = CFrame.new(court.X - court.W * 0.28, 0.2, court.Z - court.D * 0.32)
		Meshes.place("YardPingPong", model, frame)
		collider("TableTop", frame * CFrame.new(0, 3, 0), Vector3.new(8, 0.28, 4.5))
	elseif theme == "OldTownGarden" or theme == "MarketBackGarden" then
		local frame = CFrame.new(court.X + court.W * 0.3, 0.2, court.Z - court.D * 0.3)
		Meshes.place("DryingFrame", model, frame)
		for _, x in { -4, 4 } do
			collider("DryingPost", frame * CFrame.new(x, 3.1, 0), Vector3.new(0.24, 6.2, 0.24))
		end
	end
	-- Authored shade groups give the large yards a canopy and a quieter seating
	-- edge. Door links, play paving, the actual parking and service lanes win.
	if court.W >= 55 and court.D >= 25 then
		local groups = {
			FamilySport = { { -0.3, 0.36 }, { 0.35, 0.38 }, { -0.32, -0.34 } },
			OldTownGarden = { { -0.1, 0.33 }, { 0.32, -0.34 }, { -0.34, -0.31 } },
			ContemporaryGarden = { { -0.33, 0.33 }, { 0.34, 0.36 }, { -0.3, -0.34 } },
			WorkshopGarden = { { 0.3, -0.34 }, { -0.35, 0.25 }, { 0.35, 0.32 } },
		}
		local candidates = groups[theme] or { { -0.3, 0.28 }, { 0.3, -0.28 } }
		for _, uv in candidates do
			local p = Vector2.new(court.X + uv[1] * court.W, court.Z + uv[2] * court.D)
			local clear = not walkOpening(p)
			for _, child in model:GetChildren() do
				if child:IsA("BasePart") then
					if child.Name == "CourtyardParking" or child.Name == "PlaySurface" then
						if
							math.abs(p.X - child.Position.X) < child.Size.X / 2 + 4
							and math.abs(p.Y - child.Position.Z) < child.Size.Z / 2 + 4
						then
							clear = false
						end
					elseif child.Name == "ServiceArrivalLane" or child.Name == "CourtDriveway" then
						local localPoint =
							child.CFrame:PointToObjectSpace(Vector3.new(p.X, child.Position.Y, p.Y))
						if
							math.abs(localPoint.X) < child.Size.X / 2 + 3
							and math.abs(localPoint.Z) < child.Size.Z / 2 + 3
						then
							clear = false
						end
					end
				end
			end
			if clear then
				local tree = Meshes.place("LindenTree", model, CFrame.new(p.X, 0.16, p.Y), 0.72)
				tree.Name = "CourtyardShadeTree"
				collider("ShadeTreeTrunk", CFrame.new(p.X, 2.2, p.Y), Vector3.new(0.7, 4.2, 0.7))
			end
		end
	end
end

return Landscape
