--!strict
-- Studio Edit. Preserve the deck, working crossings, bus stop IDs and the owner's yard.
local Collection = game:GetService("CollectionService")
local V = Vector3
local Finish = {}

local function part(
	m: Instance,
	name: string,
	size: Vector3,
	frame: CFrame,
	material: Enum.Material,
	color: Color3
): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Material, p.Color = name, size, frame, material, color
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide = true, false, false, false
	p.Parent = m
	return p
end

local function fitLamp(src: Model, m: Model, at: Vector3, side: number)
	local lamp = src:Clone()
	lamp.Name = "BridgeLantern"
	lamp:ScaleTo(lamp:GetScale() * 1.34)
	local box, size = lamp:GetBoundingBox()
	local frame = CFrame.new(at + V.yAxis * size.Y / 2)
		* CFrame.Angles(0, if side == 1 then math.pi else 0, 0)
	lamp:PivotTo(frame * box:ToObjectSpace(lamp:GetPivot()))
	for _, v in lamp:GetDescendants() do
		if v:IsA("BasePart") then
			v.Anchored, v.CanCollide, v.CanQuery, v.CanTouch = true, false, false, false
		end
	end
	lamp.Parent = m
	local light = part(
		lamp,
		"LanternLens",
		V.new(0.68, 0.15, 0.34),
		CFrame.new(at + V.new(-side * 0.8, size.Y - 0.32, 0)),
		Enum.Material.Glass,
		Color3.fromRGB(234, 223, 181)
	)
	light.CastShadow = false
	Collection:AddTag(light, "SamaraStreetlight")
end

function Finish.bridge(city: Instance, palette: Instance, layer: Instance): any
	local bridge = city.Roads.CityV3.VolgaBridge
	local src =
		assert(palette:FindFirstChild("street_lamp_01", true), "Palette street_lamp_01") :: Model
	local count = { spans = 0, balusters = 0, lamps = 0, regulatedHeads = 0 }
	local metal = Color3.fromRGB(75, 94, 98)
	local rp = RaycastParams.new()
	rp.FilterType, rp.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { bridge }
	-- A separate atomic model per span keeps the opposite shore out of the streaming radius.
	for _, p in bridge:GetChildren() do
		if p.Name == "Parapet" and p:IsA("BasePart") then
			local frame, old = p.CFrame, p.Size
			local segment = Instance.new("Model")
			segment.Name, segment.ModelStreamingMode, segment.Parent =
				"RailSpan", Enum.ModelStreamingMode.Atomic, layer
			local normal = frame.UpVector
			local lower = frame - normal * (old.Y - 0.91) / 2
			p.Size, p.CFrame = V.new(old.X, 0.91, old.Z), lower
			p.Color, p.Material = Color3.fromRGB(143, 143, 133), Enum.Material.Concrete
			local base = lower + normal * 0.455
			for _, h in { 0.74, 1.39 } do
				local rail = part(
					segment,
					"Rail",
					V.new(0.18, 0.16, old.Z),
					base * CFrame.new(0, h, 0),
					Enum.Material.Metal,
					metal
				)
				rail.CastShadow = false
			end
			local steps = math.max(1, math.ceil(old.Z / 7))
			for i = 1, steps do
				part(
					segment,
					"Baluster",
					V.new(0.23, 2.5, 0.23),
					base * CFrame.new(0, 1.25, ((i - 0.5) / steps - 0.5) * old.Z),
					Enum.Material.Metal,
					metal
				)
			end
			count.spans += 1
			count.balusters += steps
		elseif p.Name == "Handrail" and p:IsA("BasePart") then
			p.Material, p.Color, p.CanCollide = Enum.Material.Metal, metal, true
		elseif (p.Name == "RiverPier" or p.Name == "PierCap") and p:IsA("BasePart") then
			p.Material = Enum.Material.Concrete
			p.Color = if p.Name == "PierCap"
				then Color3.fromRGB(158, 155, 143)
				else Color3.fromRGB(135, 139, 131)
		end
	end
	for z = -1250, -2450, -74 do
		for _, side in { -1, 1 } do
			local x = 1026 + side * 34.9
			local hit =
				assert(workspace:Raycast(V.new(x, 65, z), V.new(0, -120, 0), rp), "Bridge footpath")
			local fixture = Instance.new("Model")
			fixture.Name, fixture.ModelStreamingMode, fixture.Parent =
				"LampStand", Enum.ModelStreamingMode.Atomic, layer
			fitLamp(src, fixture, hit.Position, side)
			count.lamps += 1
		end
	end
	for _, head in city.Roads.OrderEquipment.Heads:GetChildren() do
		if head:GetAttribute("JunctionId") == "J_1026_m1285" then
			count.regulatedHeads += 1
		end
	end
	assert(
		count.regulatedHeads >= 4 and count.spans == 18,
		"Bridge crossing or structural span missing"
	)
	return count
end

local function routeText(p: BasePart, side: Enum.NormalId, title: string)
	local g = Instance.new("SurfaceGui")
	g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance =
		side, Enum.SurfaceGuiSizingMode.PixelsPerStud, 80, 0, 150
	g.Name, g.Parent = "Routes", p
	local t = Instance.new("TextLabel")
	t.Name, t.Text, t.TextColor3, t.Font =
		"LineNumbers", title, Color3.fromRGB(249, 243, 214), Enum.Font.GothamBold
	t.Size, t.TextScaled, t.BackgroundTransparency, t.Parent = UDim2.fromScale(1, 1), true, 1, g
end

function Finish.stops(city: Instance): any
	local count = { stops = 0, faces = 0 }
	for _, stop in city.TransitNetwork.Stops:GetChildren() do
		local board = assert(stop:FindFirstChild("Timetable"), stop.Name) :: BasePart
		local routes: string? = nil
		local found = {}
		for _, g in board:GetChildren() do
			if not g:IsA("SurfaceGui") then
				continue
			end
			local title = g:FindFirstChild("StopName") :: TextLabel?
			local lines = g:FindFirstChild("Lines") :: TextLabel?
			assert(title and title.Text ~= "" and lines and lines.Text ~= "", stop.Name)
			assert(not found[g.Face], stop.Name .. " duplicate schedule face")
			found[g.Face] = true
			routes = lines.Text
			g.MaxDistance, g.LightInfluence, g.ZOffset, g.Brightness = 180, 0, 0.04, 1.3
			title.Font, title.TextColor3 = Enum.Font.GothamBold, Color3.fromRGB(254, 250, 229)
			lines.Font, lines.TextColor3 = Enum.Font.GothamMedium, Color3.fromRGB(247, 221, 151)
			count.faces += 1
		end
		assert(routes and found[Enum.NormalId.Front] and found[Enum.NormalId.Back], stop.Name)
		if not stop:FindFirstChild("RoadFacingRoutes") then
			-- The timetable is parallel to the kerb. A smaller perpendicular blade can be read
			-- by someone approaching along the street even when the main board is edge-on.
			local blade = part(
				stop,
				"RoadFacingRoutes",
				V.new(4.6, 1.28, 0.13),
				board.CFrame * CFrame.new(0, 1.985, 0) * CFrame.Angles(0, math.pi / 2, 0),
				Enum.Material.Metal,
				Color3.fromRGB(31, 67, 77)
			)
			routeText(blade, Enum.NormalId.Front, routes)
			routeText(blade, Enum.NormalId.Back, routes)
		end
		count.stops += 1
	end
	return count
end

function Finish.parking(city: Instance, archive: Instance, parent: Instance): any
	local loose = city.Roads:FindFirstChild("In_Road_Module_02")
	if loose and loose:IsA("Model") then
		local pos = loose:GetBoundingBox().Position
		assert(
			(pos - V.new(-934.84, 1.16, 374.42)).Magnitude < 1,
			"Unexpected road module; inspect before moving"
		)
		loose.Parent = archive
	end
	-- These abutting edges were surveyed in Edit. The grade joins the existing parking and pavement.
	local a, b = V.new(-935, 0.4, 321), V.new(-935, 1.015625, 331)
	local direction = (b - a).Unit
	local up = direction:Cross(V.xAxis).Unit
	local cf = CFrame.lookAt((a + b) / 2 - up * 0.125, b - up * 0.125, up)
	local walk = part(
		parent,
		"ParkingFootpath",
		V.new(5.4, 0.25, (b - a).Magnitude),
		cf,
		Enum.Material.Pavement,
		Color3.fromRGB(147, 141, 128)
	)
	walk.CanCollide, walk.CanQuery = true, true
	return { detachedRoad = loose ~= nil, connection = (b - a).Magnitude }
end
return Finish
