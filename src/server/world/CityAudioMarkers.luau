--!strict
-- Run once on a hand-built city. Marker volumes remain available across streaming boundaries.
local Markers = {}
local REVISION = 3
local GRID = 420
local neighborhoods = {
	Business = "Center",
	Historic = "Center",
	Residential = "Residential",
	Private = "Private",
	Village = "Private",
	Industrial = "Industrial",
}

local function marker(
	parent: Instance,
	kind: string,
	frame: CFrame,
	size: Vector3,
	source: string
): BasePart
	local p = Instance.new("Part")
	p.Name, p.CFrame, p.Size = kind, frame, size
	p.Transparency, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
		1, true, false, false, false, false
	p:SetAttribute("Source", source)
	p.Parent = parent
	return p
end

local function stationCaption(): string?
	local rooms = game:GetService("ServerStorage"):FindFirstChild("Interiors")
	local station = rooms and rooms:FindFirstChild("Station")
	if station then
		for _, p in station:GetChildren() do
			if p.Name:match("^SignFace_Departures_") then
				local caption = p:FindFirstChildWhichIsA("TextLabel", true)
				return if caption then caption.Text else nil
			end
		end
	end
	return nil
end

local function shore(city: Instance, zones: Instance, reference: BasePart)
	local front = city:FindFirstChild("Embankment")
	local lots = front and front:FindFirstChild("CityV3")
	if not lots then
		return
	end
	local minX, maxX = math.huge, -math.huge
	for _, lot in lots:GetChildren() do
		if lot:IsA("Model") and lot:GetAttribute("CityBuilding") then
			local x = lot:GetPivot().X
			minX, maxX = math.min(minX, x), math.max(maxX, x)
		end
	end
	if minX > maxX then
		return
	end
	local filter = RaycastParams.new()
	filter.FilterType = Enum.RaycastFilterType.Include
	filter.FilterDescendantsInstances = { workspace.Terrain }
	filter.IgnoreWater = false
	local function water(x: number, z: number): boolean
		local result = workspace:Raycast(Vector3.new(x, 100, z), Vector3.new(0, -220, 0), filter)
		return result ~= nil and result.Material == Enum.Material.Water
	end
	-- Find the real water surface on both shores. The bridge is excluded by the Terrain filter.
	for _, sign in { -1, 1 } do
		local previous: Vector3? = nil
		local width = math.ceil((maxX - minX) / 320)
		for i = 0, width do
			local x = minX + i * (maxX - minX) / math.max(1, width)
			local start = reference.Position.Z + (if sign == -1 then 330 else -1850)
			local found: Vector3? = nil
			for j = 1, 38 do
				local z = start + sign * j * 42
				if water(x, z) then
					local dry = z - sign * 42
					for _ = 1, 5 do
						local mid = (dry + z) * 0.5
						if water(x, mid) then
							z = mid
						else
							dry = mid
						end
					end
					found = Vector3.new(x, 2, z)
					break
				end
			end
			if found and previous then
				local mid = (previous + found) / 2
				local line = CFrame.lookAt(mid, found)
				local length = (found - previous).Magnitude
				marker(zones, "River", line, Vector3.new(12, 30, length), "Terrain.Water")
			end
			previous = found
		end
	end
end

function Markers.install(city: Instance): Model
	local existing = city:FindFirstChild("Audio")
	local old = if existing and existing:GetAttribute("LayoutRevision") ~= nil
		then existing
		else existing and existing:FindFirstChild("Soundscape")
	if old and old:IsA("Model") and old:GetAttribute("LayoutRevision") == REVISION then
		return old
	end
	local parent = if old then old.Parent or city else existing or city
	local root = Instance.new("Model")
	root.Name = if parent == city then "Audio" else "Soundscape"
	root.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local zones, points = Instance.new("Folder"), Instance.new("Folder")
	zones.Name, points.Name = "Zones", "Sources"
	zones.Parent, points.Parent = root, root
	for district, kind in neighborhoods do
		local group = city:FindFirstChild(district)
		local lots = group and group:FindFirstChild("CityV3")
		local cells: { [string]: { n: number, sum: Vector3 } } = {}
		if lots then
			for _, m in lots:GetChildren() do
				if m:IsA("Model") and m:GetAttribute("CityBuilding") == true then
					local at = m:GetPivot().Position
					local key = tostring(math.floor(at.X / GRID))
						.. "/"
						.. tostring(math.floor(at.Z / GRID))
					local cell = cells[key] or { n = 0, sum = Vector3.zero }
					cell.n += 1
					cell.sum += at
					cells[key] = cell
				end
			end
		end
		for _, cell in cells do
			local center = cell.sum / cell.n
			local width = if cell.n == 1 then 160 else 260
			marker(
				zones,
				kind,
				CFrame.new(center.X, 5, center.Z),
				Vector3.new(width, 30, width),
				district
			)
		end
	end
	local markers = city:FindFirstChild("Markers")
	local labels = markers and markers:FindFirstChild("MapLabel")
	local areas = {
		Hall = { "Center", 260 },
		OldMarket = { "Market", 145 },
		Construction = { "Construction", 195 },
		Tram = { "Industrial", 300 },
		SouthBank = { "Residential", 280 },
		QuayWalk = { "River", 90 },
	}
	if labels then
		for _, part in labels:GetChildren() do
			local id = part:GetAttribute("Id")
			local area = (areas :: any)[id]
			if part:IsA("BasePart") and area then
				marker(
					zones,
					area[1],
					part.CFrame,
					Vector3.new(area[2], 40, area[2]),
					part:GetFullName()
				)
				if id == "QuayWalk" then
					shore(city, zones, part)
				end
			end
		end
	end
	local roads = city:FindFirstChild("Roads")
	local streets = roads and roads:FindFirstChild("CityV3")
	local avenue = streets and streets:FindFirstChild("TramAvenue")
	if avenue then
		local west, east = math.huge, -math.huge
		local z, n = 0, 0
		for _, rail in avenue:GetChildren() do
			if rail:IsA("BasePart") and rail.Name == "Rail" then
				west, east = math.min(west, rail.Position.X), math.max(east, rail.Position.X)
				z += rail.Position.Z
				n += 1
			end
		end
		if n > 1 and east > west then
			marker(
				zones,
				"Center",
				CFrame.new((east + west) * 0.5, 3, z / n),
				Vector3.new(east - west, 35, 50),
				avenue:GetFullName()
			)
		end
	end
	local doors = city:FindFirstChild("Doors")
	local caption = stationCaption()
	if doors then
		for _, door in doors:GetChildren() do
			if door:IsA("BasePart") then
				local id, source = door:GetAttribute("InteriorId"), door:GetFullName()
				if id == "Station" then
					marker(zones, "Station", door.CFrame, Vector3.new(175, 36, 135), source)
					local pa = marker(
						points,
						"StationBoard",
						door.CFrame + Vector3.yAxis * 5,
						Vector3.one,
						source
					)
					pa:SetAttribute("Caption", caption)
				elseif
					id == "Grocery"
					or id == "PhoneShop"
					or id == "Cafe"
					or id == "Pizzeria"
					or id == "FuelShop"
				then
					marker(
						points,
						"VentFan",
						door.CFrame * CFrame.new(8, 7, 0),
						Vector3.one,
						source
					)
				end
			end
		end
	end
	local claude = city:FindFirstChild("ClaudeFix")
	local vokzal = claude and claude:FindFirstChild("Vokzal")
	local fountain = vokzal and vokzal:FindFirstChild("Fountain")
	local basin = fountain and fountain:FindFirstChild("Water")
	if basin and basin:IsA("BasePart") then
		marker(points, "FountainWater", basin.CFrame, Vector3.one, basin:GetFullName())
	end
	local impound = claude and claude:FindFirstChild("Impound")
	local gate = impound and impound:FindFirstChild("large_iron_gate")
	if gate and gate:IsA("Model") then
		marker(points, "ImpoundGate", gate:GetPivot(), Vector3.one, gate:GetFullName())
	end
	local retail = city:FindFirstChild("StreetRetail")
	local canopy = retail and retail:FindFirstChild("MarketAwnings")
	if canopy and canopy:IsA("Model") then
		marker(zones, "Market", canopy:GetPivot(), Vector3.new(108, 30, 82), canopy:GetFullName())
		marker(points, "Awning", canopy:GetPivot(), Vector3.one, canopy:GetFullName())
	end
	local industrial = city:FindFirstChild("Industrial")
	local lots = industrial and industrial:FindFirstChild("CityV3")
	if lots then
		for _, m in lots:GetChildren() do
			local name = m.Name:lower()
			if
				m:IsA("Model")
				and (name:find("transformer", 1, true) or name:find("substation", 1, true))
			then
				marker(points, "ElectricHum", m:GetPivot(), Vector3.one, m:GetFullName())
			end
		end
	end
	root:SetAttribute("LayoutRevision", REVISION)
	if old and old:IsA("Model") and old:GetAttribute("LayoutRevision") ~= nil then
		local storage = game:GetService("ServerStorage")
		local archive = storage:FindFirstChild("_archive") or Instance.new("Folder")
		archive.Name, archive.Parent = "_archive", storage
		old.Name = "CityAudioLayout_r" .. tostring(old:GetAttribute("LayoutRevision"))
		old.Parent = archive
	end
	root.Parent = parent
	return root
end
function Markers.start(city: Instance)
	local audio = Markers.install(city)
	if city:GetAttribute("DayLengthMinutes") == nil then
		city:SetAttribute("DayLengthMinutes", 48)
	end
	local lighting = game:GetService("Lighting")
	local now = workspace:GetServerTimeNow()
	local epoch, hour, minutes = now, lighting.ClockTime, 0
	local function configure()
		local t = workspace:GetServerTimeNow()
		if minutes > 0 then
			hour = (hour + (t - epoch) * 24 / (minutes * 60)) % 24
		end
		epoch = t
		local requested = city:GetAttribute("DayLengthMinutes")
		minutes = if typeof(requested) == "number" and requested >= 0 then requested else 48
		-- The epoch uses double precision so late-joining clients share the same sky.
		audio:SetAttribute("DayClock", string.format("%.8f,%.8f,%.6f", hour, minutes, epoch))
	end
	configure()
	city:GetAttributeChangedSignal("DayLengthMinutes"):Connect(configure)
end
return table.freeze(Markers)
