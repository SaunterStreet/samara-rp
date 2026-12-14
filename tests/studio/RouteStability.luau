--!strict

-- Server companion for VehicleRoute. Requires the temporary tracing decorator.
-- Bounded recording; no force, input, ownership or transform writes.
local HttpService = game:GetService("HttpService")
local car = workspace:WaitForChild("PrototypeCar") :: Model
local event = Instance.new("BindableEvent")
event.Name = "SteeringTraceServer"
assert(not workspace:FindFirstChild(event.Name), "Recorder already running")
event.Parent = workspace
local start = os.clock()
local count, contactChanges = 0, 0
local minUp, maxSpeed, maxYaw, maxForceStep = 1, 0, 0, 0
local previous: { any }? = nil
local previousForce: Vector3? = nil
local path = {}
local recentCommands = {}
local recentEvents = {}
local peak = {}
local lastSample = -1
local connection = event.Event:Connect(function(kind, time, data)
	if kind ~= "physics" then
		table.insert(recentEvents, { kind, time, data })
		if #recentEvents > 100 then
			table.remove(recentEvents, 1)
		end
		if kind == "receive" then
			table.insert(recentCommands, { time, data })
			if #recentCommands > 100 then
				table.remove(recentCommands, 1)
			end
		end
		return
	end
	count += 1
	minUp = math.min(minUp, data[15])
	local speed = Vector3.new(data[11], data[12], data[13]).Magnitude
	maxSpeed, maxYaw = math.max(maxSpeed, speed), math.max(maxYaw, math.abs(data[14]))
	local force = Vector3.zero
	local contacts = 0
	for index, wheel in data[17] do
		force += Vector3.new(wheel[5], wheel[6], wheel[7])
		contacts += if wheel[2] then 1 else 0
		if previous and wheel[2] ~= previous[17][index][2] then
			contactChanges += 1
		end
	end
	if previousForce then
		local change = (force - previousForce).Magnitude / data[16]
		if change > maxForceStep then
			maxForceStep = change
			peak = { time = time, before = previous, after = data }
		end
	end
	previous, previousForce = data, force
	if os.clock() - lastSample >= 0.5 then
		lastSample = os.clock()
		table.insert(
			path,
			{ time, data[8], data[9], data[10], speed, data[15], data[14], contacts }
		)
	end
end)
task.delay(170, function()
	connection:Disconnect()
	car:SetAttribute(
		"RouteStabilitySummary",
		HttpService:JSONEncode({
			seconds = os.clock() - start,
			steps = count,
			contactChanges = contactChanges,
			minUp = minUp,
			maxSpeed = maxSpeed,
			maxYaw = maxYaw,
			maxForceStep = maxForceStep,
			path = path,
			recentCommands = recentCommands,
			recentEvents = recentEvents,
			peak = peak,
		})
	)
end)
return "Bounded route observer started for 170 seconds"
