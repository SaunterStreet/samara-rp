--!strict
local Tags = game:GetService("CollectionService")
local Calendar = require(game.ReplicatedStorage.Shared.world.WeekendCalendar)
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Rules = require(script.Parent.Parent.game.NightTramRules)
local Service = {}
local current: any = nil
local tag = "SamaraServiceTram"
local function outline(tram: Instance): { Instance }
	local parts: { Instance } = {}
	if not tram:IsA("Model") then
		return parts
	end
	local frame = tram:FindFirstChild("Chassis")
	if not frame or not frame:IsA("BasePart") then
		return parts
	end
	local box, size = tram:GetBoundingBox()
	local amber = Color3.fromRGB(255, 204, 134)
	local teal = Color3.fromRGB(123, 213, 209)
	for _, side in { -1, 1 } do
		local ends = {}
		for _, edge in { -1, 1 } do
			local a = Instance.new("Attachment")
			a.Name = "NightTramLamp"
			a.Position = frame.CFrame:PointToObjectSpace(
				box:PointToWorldSpace(
					Vector3.new(side * (size.X * 0.5 + 0.04), size.Y * 0.20, edge * size.Z * 0.43)
				)
			)
			a.Parent = frame
			table.insert(parts, a)
			table.insert(ends, a)
			local lamp = Instance.new("PointLight")
			lamp.Name = "NightPlatformLight"
			lamp.Brightness, lamp.Range, lamp.Color, lamp.Shadows = 0.85, 15, amber, false
			lamp.Parent = a
		end
		local beam = Instance.new("Beam")
		beam.Name, beam.Attachment0, beam.Attachment1 = "NightTramRibbon", ends[1], ends[2]
		beam.Width0, beam.Width1, beam.FaceCamera, beam.Segments = 0.16, 0.16, true, 1
		beam.Color = ColorSequence.new(amber, teal)
		beam.Transparency = NumberSequence.new(0.06)
		beam.LightEmission, beam.LightInfluence = 1, 0
		beam.Parent = frame
		table.insert(parts, beam)
	end
	tram:SetAttribute("NightTramLit", true)
	return parts
end
local function nearestPlatform(city: any): Vector3?
	local transit = city.registry and city.registry.Transit
	if not transit then
		return nil
	end
	local nearest, best = nil, math.huge
	for _, line in transit.Lines do
		if line.Kind ~= "Tram" then
			continue
		end
		for _, stop in line.Stops do
			local pos = if typeof(stop.Position) == "Vector3"
				then stop.Position
				else Vector3.new(table.unpack(stop.Position))
			local d = (pos - city.registry.Spawn).Magnitude
			if d < best then
				nearest, best = pos, d
			end
		end
	end
	return nearest
end
function Service.start(folder: Folder, city: any, profiles: any, publish: any, event: any): Vector3?
	local platform = nearestPlatform(city)
	if not platform then
		return nil
	end
	local state = { event = event, profiles = profiles, publish = publish }
	current = state
	local painted: { [Instance]: { Instance } } = {}
	local function add(model: Instance)
		if not painted[model] and model:IsDescendantOf(workspace) then
			painted[model] = outline(model)
		end
	end
	local function clear(model: Instance)
		local pieces = painted[model]
		if not pieces then
			return
		end
		painted[model] = nil
		for _, piece in pieces do
			piece:Destroy()
		end
		if model.Parent then
			model:SetAttribute("NightTramLit", nil)
		end
	end
	local joined = Tags:GetInstanceAddedSignal(tag):Connect(add)
	local left = Tags:GetInstanceRemovedSignal(tag):Connect(clear)
	for _, model in Tags:GetTagged(tag) do
		add(model)
	end
	folder.Destroying:Once(function()
		if current == state then
			current = nil
		end
		joined:Disconnect()
		left:Disconnect()
		for model in painted do
			clear(model)
		end
	end)
	return platform
end
function Service.depart(ride: any)
	if current then
		Rules.depart(ride, current.event, Calendar.now())
	end
end
function Service.observe(ride: any)
	if current and Rules.observe(ride, current.event, Calendar.now()) then
		ride.nightSource = current
	end
end
function Service.settled(ride: any, why: string)
	local start, state = ride.nightEarned, ride.nightSource
	if not start or not state then
		return
	end
	ride.nightPaid = start
	local p = ride.player
	if p.Parent and state == current then
		p:SetAttribute("WeekendSteps", 3)
	end
	if p.Parent and why == "NightTramBonus" and ride.nightAnnounced ~= start then
		ride.nightAnnounced = start
		state.publish(p, Text.format("WeekendRail.Paid", { amount = Text.money(Rules.Bonus) }))
	end
end
function Service.payPending(ride: any)
	local start, state = ride.nightEarned, ride.nightSource
	if
		not start
		or not state
		or ride.nightPaid == start
		or ride.phase ~= "Riding"
		or ride.nightPaying
		or (ride.nightRetry and os.clock() < ride.nightRetry)
	then
		return
	end
	ride.nightPaying = true
	task.spawn(function()
		local ok, accepted, why = pcall(function()
			return state.profiles:apply(ride.player.UserId, "night-tram:" .. start, function(data)
				return Rules.payTicket(data, ride.id, start)
			end)
		end)
		ride.nightPaying = nil
		if ok and accepted then
			Service.settled(ride, why)
		else
			ride.nightRetry = os.clock() + 4
		end
	end)
end
return Service
