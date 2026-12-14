--!strict
-- Edit only. All placements are surveyed exterior frames, actual curb positions
-- or vertices of the built road/rail plan. No runtime spawning of scenery.
local Services = {}

local labels: { [string]: string } = {
	Station = "Самарский вокзал",
	Bank = "Банк «Сбор»",
	PhoneShop = "Связист",
	Dormitory = "Общежитие",
	Workshop = "Учебный цех",
	Pizzeria = "Дудо Пицца",
	Dealer = "Автосалон",
	School = "Автошкола",
	Mechanic = "Станция техобслуживания",
	Postal = "Почтовое отделение",
	Police = "Дежурная часть",
	Clinic = "Поликлиника",
	Grocery = "Шестёрочка",
	Cafe = "Кафе",
	ApartmentModern = "Квартира в новостройке",
	ApartmentKhrushchev = "Квартира в хрущёвке",
	ApartmentPanel = "Квартира в панельном доме",
	ApartmentNew = "Квартира в новостройке",
	Construction = "Строительная площадка",
	Fuel = "АЗС",
	Garage = "Гаражный кооператив",
	Impound = "Штрафстоянка",
	CarCourier = "Склад доставки",
	Sanitation = "Коммунальный двор",
	Taxi = "Таксопарк",
	Depot = "Депо",
	Tram = "Трамвайное депо",
	Bus = "Автобусный парк",
	Trolley = "Троллейбусный парк",
	Minibus = "Диспетчер маршруток",
}

local roomFor = {
	Station = "Station",
	Bank = "Bank",
	PhoneShop = "PhoneShop",
	Dormitory = "Dormitory",
	Workshop = "Workshop",
	Pizzeria = "Pizzeria",
	Dealer = "Dealer",
	School = "DrivingSchool",
	DrivingSchool = "DrivingSchool",
	Mechanic = "Mechanic",
	Postal = "PostOffice",
	PostOffice = "PostOffice",
	Police = "Police",
	Clinic = "Clinic",
	Grocery = "Grocery",
	ApartmentKhrushchev = "ApartmentKhrushchev",
	ApartmentPanel = "ApartmentPanel",
	ApartmentNew = "ApartmentModern",
	ApartmentModern = "ApartmentModern",
	Cafe = "Cafe",
}

local function folder(parent: Instance, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing then
		assert(existing:IsA("Folder") or existing:IsA("Model"), existing:GetFullName())
		return existing
	end
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end

local function key(kind: string, a: any): string
	return table.concat(
		{ kind, a.Job or a.Kind or a.Route or "", tostring(a.Order or a.Id or "") },
		"/"
	)
end

local function authored(part: BasePart, cf: CFrame, size: Vector3, attributes: any)
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow =
		true, false, false, false, false
	part.Transparency, part.CFrame, part.Size = 1, cf, size
	part:SetAttribute("CityBuildV3", true)
	for id, value in attributes do
		part:SetAttribute(id, value)
	end
end

-- Raw routes use [x, z, Roblox yaw in degrees]. Rotating -Z by +90° points west.
-- Cooked CFrames already carry the exact Studio height and orientation.
local function asFrame(value: any, height: number): CFrame
	if typeof(value) == "CFrame" then
		return value
	elseif typeof(value) == "Vector3" then
		return CFrame.new(value)
	end
	local position = Vector3.new(value[1], height, value[2])
	local angle = math.rad(value[3] or 0)
	return CFrame.new(position) * CFrame.Angles(0, angle, 0)
end

-- Validate against the same collision representation (including MeshPart hulls)
-- used by the owner's command-bar validator.
function Services.validate(city: Instance): any
	local world = game:GetService("ReplicatedStorage").Shared.world
	-- Studio caches ModuleScript results when its Source is changed in Edit.
	local current = Instance.new("Folder")
	for _, name in { "MarkerSchema", "MarkerValidation", "MarkerReader" } do
		world[name]:Clone().Parent = current
	end
	current.Parent = game:GetService("ServerStorage")
	local reader = require(current.MarkerReader)
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.RespectCanCollide =
		Enum.RaycastFilterType.Include, { city }, true
	local probe = Instance.new("Part")
	probe.Shape, probe.Size = Enum.PartType.Ball, Vector3.one * 0.3
	probe.Anchored, probe.CanCollide, probe.CanTouch, probe.CanQuery = true, false, false, false
	probe.Transparency, probe.Parent = 1, workspace
	local function inside(part: BasePart): string?
		probe.Position = part.Position + Vector3.yAxis * 0.45
		for _, hit in workspace:GetPartsInPart(probe, params) do
			if hit.CanCollide then
				return "внутри коллизии " .. hit:GetFullName()
			end
		end
		return nil
	end
	local ok, result = pcall(reader.read, city, inside)
	probe:Destroy()
	current:Destroy()
	assert(ok, result)
	return result
end

function Services.apply(city: Instance, spec: any): any
	assert(
		not game:GetService("RunService"):IsRunning(),
		"Установите маркеры в Edit"
	)
	local markers, doors = folder(city, "Markers"), folder(city, "Doors")
	local surroundings = OverlapParams.new()
	surroundings.FilterType, surroundings.FilterDescendantsInstances, surroundings.RespectCanCollide =
		Enum.RaycastFilterType.Include, { city }, true
	local floorRay = RaycastParams.new()
	floorRay.FilterType, floorRay.FilterDescendantsInstances, floorRay.RespectCanCollide =
		Enum.RaycastFilterType.Include, { city, workspace.Terrain }, true
	local existing: { [string]: BasePart } = {}
	for _, group in markers:GetChildren() do
		for _, part in group:GetChildren() do
			if part:IsA("BasePart") then
				existing[key(group.Name, part:GetAttributes())] = part
			end
		end
	end
	local function add(kind: string, attrs: any, frame: CFrame, size: Vector3?)
		local k = key(kind, attrs)
		local part = existing[k]
		if part and not part:GetAttribute("CityBuildV3") then
			return
		end
		if not part then
			part = Instance.new("Part")
			part.Name = k:gsub("/+", "_")
			existing[k] = part
		end
		authored(part, frame, size or Vector3.one * 0.4, attrs)
		part.Parent = folder(markers, kind)
	end
	local sites = table.clone(spec.sites or {})
	local doorsByName = {}
	for _, part in city:GetDescendants() do
		if part:IsA("BasePart") and part.Name:match("^TODO_.+_Entrance$") then
			doorsByName[part.Name] = part
		end
	end
	for id in labels do
		local part = doorsByName["TODO_" .. id .. "_Entrance"]
		if part and not part:GetAttribute("CityBuildV3") then
			-- Preserve the owner's marker exactly, including manually rotated doors.
			sites[id] = part.CFrame - Vector3.yAxis * (part.Size.Y / 2)
		end
	end
	local function entrance(id: string, room: string, label: string, cf: CFrame)
		local name = "TODO_" .. id .. "_Entrance"
		local p = doorsByName[name]
		if p and not p:GetAttribute("CityBuildV3") then
			return
		end
		if not p then
			p = Instance.new("Part")
			p.Name = name
			doorsByName[name] = p
		end
		authored(
			p,
			cf + Vector3.yAxis * 2.45,
			Vector3.new(2.4, 4.5, 0.25),
			{ InteriorId = room, Label = label }
		)
		p.Parent = doors
	end
	for id, cf in sites do
		local room = (spec.rooms or {})[id] or (roomFor :: any)[id]
		local label = (spec.labels or {})[id] or labels[id] or id
		if room then
			entrance(id, room, label, (spec.doorFrames or {})[id] or cf)
		else
			add("MapLabel", { Id = id, Label = label }, cf * CFrame.new(0, 1, -1))
		end
	end
	if sites.Station then
		-- A player appears on the square looking back at the ticket hall.
		local f = sites.Station * CFrame.new(0, 0.3, -13)
		add("Spawn", {}, CFrame.lookAt(f.Position, f.Position - f.LookVector))
	end
	for _, id in { "Construction", "Fuel", "Garage", "Impound", "CarCourier", "Sanitation", "Taxi" } do
		if sites[id] then
			add("Desk", { Id = id, Label = labels[id] }, sites[id] * CFrame.new(0, 1.8, -2))
		end
	end
	local construction = sites.Construction
	if construction then
		for i, item in
			{
				{ "Materials", "Склад материалов" },
				{ "Assembly", "Монтажный пост" },
				{ "Inspection", "Контроль работ" },
			}
		do
			local at = (spec.construction or {})[item[1]]
				or construction * CFrame.new((i - 2) * 13, 1.8, -7 - (i % 2) * 4)
			add("Station", { Job = "Construction", Id = item[1], Label = item[2] }, at)
		end
	end
	for _, display in spec.displays or {} do
		add("Station", { Job = "Dealer", Id = display.id, Label = display.label }, display.frame)
	end
	local routeIndex = { Tram = -1.5, Trolley = -0.5, Bus = 0.5, Minibus = 1.5 }
	for route, plan in spec.routes or {} do
		for order, value in plan.points do
			local at = asFrame(value, 1.0)
			local other = plan.points[order + 1] or plan.points[order - 1]
			if other then
				local delta = asFrame(other, 1.0).Position - at.Position
				if order == #plan.points then
					delta = -delta
				end
				delta *= Vector3.new(1, 0, 1)
				if delta.Magnitude > 0.05 then
					at = CFrame.lookAt(at.Position, at.Position + delta)
				end
			end
			add("Waypoint", { Route = route, Order = order }, at)
		end
		for order, stop in plan.stops or {} do
			add("Stop", {
				Route = route,
				Order = order,
				Label = stop.label,
				PlatformLength = if route == "Tram" then 60 else nil,
			}, asFrame(stop.position, 1.4))
		end
		if route ~= "School" then
			local at = sites[route]
				or (sites.Depot and sites.Depot * CFrame.new((routeIndex :: any)[route] * 9, 0, 0))
			if at then
				add("Desk", { Id = route, Label = labels[route] }, at * CFrame.new(0, 1.8, -2))
			end
		end
		if
			plan.parking
			and not (spec.spaces or {})[if route == "School" then "Training" else route]
		then
			add(
				"Parking",
				{ Kind = if route == "School" then "Training" else route, Id = "Departure" },
				asFrame(plan.parking, 3.3)
			)
		end
	end
	for kind, group in spec.spaces or {} do
		if typeof(group) == "CFrame" then
			group = { group }
		end
		for i, frame in group do
			add("Parking", { Kind = kind, Id = string.format("Bay%02d", i) }, frame)
		end
	end
	for _, address in spec.addresses or {} do
		if address.room and address.door then
			entrance(address.id, address.room, address.label, address.door)
		end
		-- A van stops at the curb; the player carries the parcel to the entrance.
		local delivery = address.door and address.door * CFrame.new(0, 1.6, -3)
		if
			delivery
			and address.curb
			and (delivery.Position - address.curb.Position).Magnitude > 44
		then
			local delta = delivery.Position - address.curb.Position
			delivery = CFrame.new(address.curb.Position + delta.Unit * 43)
		end
		local positions = {
			Depot = address.door and address.door * CFrame.new(2.5, 1.8, -2),
			Postal = address.mail or (address.door and address.door * CFrame.new(-3.5, 1.6, -2)),
			Taxi = address.curb,
			CarCourier = delivery and address.curb and delivery,
			-- The task spawns its own movable collection bin. Leave room
			-- in front of the fixed row of bins for the moving container.
			Sanitation = address.bin and address.bin * CFrame.new(0, 0, -3),
		}
		for job, at in positions do
			if job == "Sanitation" then
				local floor = workspace:Raycast(
					at.Position + Vector3.yAxis * 3,
					-Vector3.yAxis * 10,
					floorRay
				)
				if floor and floor.Normal.Y > 0.8 then
					at = at + Vector3.yAxis * (floor.Position.Y + 0.1 - at.Y)
				end
			end
			local attrs: any = { Job = job, Id = address.id, Label = address.label }
			if address.curb and (job == "CarCourier" or job == "Sanitation") then
				attrs.ParkingPosition = address.curb.Position
			end
			add("Address", attrs, at)
		end
	end
	for _, zone in spec.zones or {} do
		add("PedestrianZone", { Id = zone.id }, zone.frame, zone.size)
	end
	for _, lamp in spec.lights or {} do
		local source = lamp.frame
		for _, hull in workspace:GetPartBoundsInBox(source, Vector3.one, surroundings) do
			local model = hull:FindFirstAncestorWhichIsA("Model")
			if not model or not model.Name:lower():find("lamp", 1, true) then
				continue
			end
			-- Some fixtures have one box enclosing the pole and arm. Put the
			-- point source just outside its top, beside the actual luminaire.
			local top = hull.Position.Y
				+ (
						math.abs(hull.CFrame.XVector.Y) * hull.Size.X
						+ math.abs(hull.CFrame.YVector.Y) * hull.Size.Y
						+ math.abs(hull.CFrame.ZVector.Y) * hull.Size.Z
					)
					/ 2
			source = source + Vector3.yAxis * (top + 0.25 - source.Y)
			break
		end
		add("Streetlight", { Id = lamp.id }, source)
	end
	for _, item in spec.mapLabels or {} do
		add("MapLabel", { Id = item.id, Label = item.label }, item.frame)
	end
	return Services.validate(city)
end

return Services
