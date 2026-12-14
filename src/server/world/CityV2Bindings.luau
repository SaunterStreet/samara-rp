--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Bind public registry geometry to the baked city, never run an old city generator.
local RS = game:GetService("ReplicatedStorage")
local Bindings = {}
function Bindings.prepareManual()
	assert(game:GetService("RunService"):IsStudio() and game.GameId == 0, "Isolated build only")
	local city = workspace:FindFirstChild("CityV2")
	local manual = city and city:FindFirstChild("Manual")
	local markers, duplicates = {}, {}
	if manual then
		for _, item in manual:GetDescendants() do
			if item.Name:match("^TODO_[%w]+_[%w_]+$") then
				local p = if item:IsA("BasePart")
					then item.Position
					elseif item:IsA("Attachment") then item.WorldPosition
					elseif item:IsA("Model") then item:GetPivot().Position
					else nil
				if p then
					if markers[item.Name] then
						duplicates[item.Name] = true
					end
					markers[item.Name] = { p.X, p.Y, p.Z }
				end
			end
		end
	end
	for name in duplicates do
		markers[name] = nil
		warn("[CityRegistry] Duplicate marker, using registry fallback: " .. name)
	end
	local value = RS:FindFirstChild("CityV2ManualOverrides") or Instance.new("StringValue")
	assert(value:IsA("StringValue"), "Invalid manual overrides container")
	value.Name, value.Value, value.Parent =
		"CityV2ManualOverrides", game:GetService("HttpService"):JSONEncode(markers), RS
end
function Bindings.bind(registry: any): any
	local block = workspace:WaitForChild("CityV2Cluster") :: Model
	local root = workspace:WaitForChild("CityV2") :: Model
	assert(not root:FindFirstChild("Gameplay"), "City V2 already bound")
	local gameplay = Instance.new("Model")
	gameplay.Name, gameplay.Parent = "Gameplay", root
	local function part(name: string, position: Vector3, size: Vector3?): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position = name, size or Vector3.new(1.4, 2.5, 0.8), position
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
		p.Color, p.Material, p.Parent =
			Color3.fromRGB(47, 80, 112), Enum.Material.SmoothPlastic, gameplay
		return p
	end
	local function sign(name: string, position: Vector3, title: string): Part
		local p = part(name, position + Vector3.yAxis * 4, Vector3.new(16, 4, 0.15))
		local surface = Instance.new("SurfaceGui")
		surface.Face, surface.Active, surface.PixelsPerStud, surface.SizingMode, surface.Parent =
			Enum.NormalId.Front, false, 40, Enum.SurfaceGuiSizingMode.PixelsPerStud, p
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency, label.Text, label.TextScaled =
			UDim2.fromScale(1, 1), 1, title, true
		label.TextWrapped, label.TextColor3, label.Font, label.Parent =
			true, Color3.fromRGB(255, 252, 243), Enum.Font.GothamBold, surface
		return p
	end
	local function terminal(id: string, position: Vector3, title: string): ProximityPrompt
		local p = part(id .. "Terminal", position + Vector3.yAxis * 1.25)
		p:SetAttribute("PlaceId", id)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			id, L10n.source("Text.ea1f40824607"), title
		prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight =
			Enum.KeyCode.F, 12, false
		prompt.Parent = p
		return prompt
	end
	local function existing(id: string, name: string): ProximityPrompt
		local prompt = block[id]:FindFirstChild(name, true)
		assert(prompt and prompt:IsA("ProximityPrompt"), id .. "/" .. name)
		return prompt
	end
	local board = block.Bank:FindFirstChild("QueueBoard", true) :: BasePart
	local city: any = {
		model = root,
		registry = registry,
		arrival = registry.Spawn,
		locations = table.clone(registry.Locations),
		prompts = {},
		deliveries = registry.Addresses,
		deliveryPrompts = {},
		stations = registry.Stations,
		stationPrompts = {},
		course = {},
		jobPrompts = {},
		transportPrompts = {},
		occupations = registry.Occupations,
		occupationVisuals = Instance.new("Folder"),
		civicScene = {
			Platform = registry.Spawn,
			Exit = registry.Spawn,
			Photo = registry.Civic.Photo,
			Operator = registry.Civic.Operator,
			OperatorPrompt = existing("Bank", "BankOperator"),
			ATM = registry.Civic.ATM,
			ATMPrompt = existing("Bank", "ATM"),
			Board = board:FindFirstChildWhichIsA("TextLabel", true),
		},
	}
	city.occupationVisuals.Name, city.occupationVisuals.Parent = "OccupationVisuals", gameplay
	for _, row in
		{ { "OperatorPrompt", "Operator", "BankOperator" }, { "ATMPrompt", "ATM", "ATM" } }
	do
		local oldPrompt = city.civicScene[row[1]]
		local position = city.civicScene[row[2]]
		if ((oldPrompt.Parent :: BasePart).Position - position).Magnitude > 5 then
			oldPrompt.Enabled = false
			oldPrompt:SetAttribute("RetiredCityBinding", true)
			oldPrompt.Name = "Retired_" .. oldPrompt.Name
			city.civicScene[row[1]] = terminal(
				row[3],
				position,
				if row[3] == "ATM"
					then L10n.source("Text.04973c471dd5")
					else L10n.source("Text.2c833d2d48cf")
			)
		end
	end
	for _, id in { "Passport", "Bank", "PhoneShop", "Depot" } do
		local prompt = existing(id, id)
		if ((prompt.Parent :: BasePart).Position - registry.Places[id].Interact).Magnitude > 4 then
			prompt.Enabled = false
			prompt:SetAttribute("RetiredCityBinding", true)
			prompt.Name = "Retired_" .. prompt.Name
			prompt = terminal(id, registry.Places[id].Interact, registry.Places[id].Title)
		end
		city.prompts[id] = prompt
	end
	for id, place in registry.Places do
		if not place.Built and id ~= "RailStation" then
			sign("Future_" .. id, place.Entry, L10n.source("Text.36b44435d0c5") .. place.Title)
		end
	end
	for _, id in { "Factory", "School", "Dealer", "Garage", "Taxi" } do
		local position = if id == "Taxi" then registry.Places.Taxi.Interact else city.locations[id]
		city.locations[id] = position
		city.prompts[id] = terminal(
			id,
			position,
			if id == "Garage" then L10n.source("Text.d639e242fb78") else registry.Places[id].Title
		)
	end
	for id, position in registry.Stations do
		city.stationPrompts[id] = terminal("FactoryStation", position, id)
	end
	city.prompts.CourierLoading =
		terminal("Depot", registry.Locations.CourierLoading, L10n.source("Text.85eb2c6eb23f"))
	sign("CourierLoadingSign", registry.Locations.CourierLoading, L10n.source("Text.82807fd7b330"))
	for _, address in registry.Addresses do
		sign("Address_" .. address.Id, address.Position, address.Title)
		local prompt = terminal(address.Id, address.Position, address.Title)
		prompt.Parent.Name = "Delivery_" .. address.Id
		prompt.ActionText, prompt.HoldDuration = L10n.source("Text.a746d4e94436"), 0.5
		city.deliveryPrompts[address.Id] = prompt
	end
	for _, id in { "Construction", "Postal", "Mechanic" } do
		local prompt =
			terminal(id .. "Work", registry.Places[id].Interact, registry.Places[id].Title)
		for _, address in registry.Addresses do
			if (address.Position - registry.Places[id].Interact).Magnitude < 12 then
				prompt:SetAttribute("CourierPriorityAddress", address.Id)
			end
		end
		city.jobPrompts[id] = prompt
	end
	for kind, stations in registry.Occupations do
		for name, position in stations do
			if name ~= "Hub" and typeof(position) == "Vector3" then
				sign(kind .. name, position, ({
					Materials = L10n.source("Text.9de9ca80d40a"),
					Assembly = L10n.source("Text.8c39bb691b95"),
					Inspection = L10n.source("Text.e56a412d1285"),
					Sorting = L10n.source("Text.66d6d374ce92"),
					Registry = L10n.source("Text.9e3e55216166"),
					Diagnostic = L10n.source("Text.da4da4e3527c"),
					Parts = L10n.source("Text.02a511e0906f"),
					Repair = L10n.source("Text.0194a8b82f36"),
				})[name] or name)
			end
		end
	end
	local riderParent = Instance.new("Folder")
	riderParent.Name, riderParent.Parent = "WorkRiders", gameplay
	city.transportWork = {}
	for _, kind in { "CarCourier", "Sanitation", "Bus", "Tram", "Trolley", "Minibus" } do
		local hub, lot = registry.Places[kind].Interact, registry.BaysById[kind]
		local depot = if lot then lot[1].Position else hub
		city.transportPrompts[kind] = terminal(kind .. "Work", hub, registry.Places[kind].Title)
		local workStation = registry.WorkStations[kind]
		local definition: any = {
			Hub = hub,
			RiderParent = riderParent,
			Depot = depot,
			Loading = if workStation then workStation.Loading else depot,
		}
		if kind == "CarCourier" then
			definition.Deliveries = registry.ServiceAddresses.CarCourier
		elseif kind == "Sanitation" then
			definition.Bins = registry.ServiceAddresses.Sanitation
		else
			definition.RouteId = kind
		end
		definition.Route = if kind == "CarCourier" or kind == "Sanitation"
			then require(RS.Shared.world.TransitRoutes).drivingPath
			else nil
		city.transportWork[kind] = definition
	end
	for kind, rows in registry.ServiceAddresses do
		for _, row in rows do
			sign(
				row.Id,
				row.Position,
				if kind == "Sanitation" then L10n.source("Text.b643cd9f8a84") else row.Title
			)
		end
	end
	city.taxi = require(script.Parent.TaxiSpaces).configure(root)
	local dealer: any = { Model = gameplay, Displays = {}, Prompts = {} }
	for i, car in require(script.Parent.Parent.game.VehicleCatalog).list() do
		local position = registry.Dealer.DisplayPositions[i]
		dealer.Displays[car.Id], dealer.Prompts[car.Id] =
			position, terminal("DisplayCar", position, car.Name)
	end
	dealer.FuelPrompt = terminal("Fuel", registry.Dealer.FuelPump, L10n.source("Text.9b47732749c4"))
	local socket = Instance.new("Attachment")
	socket.Name, socket.Parent = "HoseSocket", dealer.FuelPrompt.Parent
	dealer.HoseSocket, city.dealer = socket, dealer
	require(script.Parent.DrivingSchoolScene).create(root, registry.School)
	registry.BoardingSupports = {}
	-- A moved dwell keeps its noncolliding stop signs at the same authored bay.
	local movedPosts = {}
	for _, stop in registry.Transit.Stops do
		if stop.AuthoredBoard and stop.Route ~= "Tram" then
			local target = Vector3.new(table.unpack(stop.RoutePosition))
				+ stop.Direction:Cross(Vector3.yAxis) * 6.5
			local delta = target - stop.AuthoredBoard
			for _, object in workspace.CityV2Roads:GetDescendants() do
				if
					object:IsA("BasePart")
					and (object.Name == "StopPost" or object.Name == "StopPlate")
					and not movedPosts[object]
				then
					local flat = Vector3.new(object.Position.X, 0, object.Position.Z)
					if (flat - stop.AuthoredBoard).Magnitude < 0.01 then
						object.Position += delta
						movedPosts[object] = true
					end
				end
			end
		end
	end
	local pads = Instance.new("Folder")
	pads.Name, pads.Parent = "MinibusStops", workspace.CityV2Roads
	for _, stop in registry.Minibus.Stops do
		if stop.Temporary then
			local p = Instance.new("Part")
			p.Name, p.Size, p.CFrame =
				stop.Id .. "Platform",
				Vector3.new(stop.PlatformLength, 0.8, stop.PlatformWidth),
				stop.PlatformFrame - Vector3.yAxis * 0.4
			p.Anchored, p.Material, p.Color, p.Parent =
				true, Enum.Material.Pavement, Color3.fromRGB(132, 137, 134), pads
			sign(
				stop.Id,
				stop.PlatformFrame.Position,
				L10n.source("Text.36b44435d0c5") .. stop.Name
			)
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, { workspace.CityV2Roads }
	for _, stop in registry.Transit.Stops do
		local center = Vector3.new(table.unpack(stop.Position))
		local hits, surface = {}, nil
		for x = -10, 10, 5 do
			for z = -4, 4 do
				local point = (stop.PlatformFrame * CFrame.new(x, 0, z)).Position
				local hit = workspace:Raycast(point + Vector3.yAxis * 8, -Vector3.yAxis * 16, ray)
				if hit and hit.Normal.Y >= 0.98 and math.abs(hit.Position.Y - center.Y) < 0.25 then
					hits[hit.Instance] = true
					if x == 0 and z == 0 then
						surface = hit.Instance
					end
				end
			end
		end
		if surface then
			local anchor = Instance.new("Attachment")
			anchor.Name, anchor.Position, anchor.Parent =
				"Board_" .. stop.Id,
				(surface :: BasePart).CFrame:PointToObjectSpace(center + Vector3.yAxis * 2),
				surface
			registry.BoardingSupports[stop.Id] = { Part = surface, Parts = hits, Anchor = anchor }
		else
			warn("[CityV2] No baked boarding surface: " .. stop.Id)
		end
	end
	for _, v in workspace.CityV2Roads:GetDescendants() do
		if v:IsA("SpawnLocation") then
			v.Enabled = false
		end
	end
	local spawn = block:FindFirstChildWhichIsA("SpawnLocation", true)
	if spawn then
		spawn.CFrame = CFrame.lookAt(registry.Spawn, registry.LookAt)
	end
	if not RS:FindFirstChild("CivicPhoneModels") then
		game.ServerStorage.CivicPhoneModels:Clone().Parent = RS
	end
	root:SetAttribute("WorldRevision", registry.Revision)
	local boundStops = 0
	for _ in registry.BoardingSupports do
		boundStops += 1
	end
	root:SetAttribute("CityRegistryBoundStops", boundStops)
	return city
end
return Bindings
