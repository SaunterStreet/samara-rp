--!strict

-- Edit-only diagnostic source decoration. Never included in Rojo. Restore canonical
-- sources from the repository after Stop; do not save the decorated Place.
local function replace(source: string, needle: string, replacement: string): string
	local first, last = string.find(source, needle, 1, true)
	assert(first and last, "Instrumentation anchor missing: " .. needle)
	return string.sub(source, 1, first - 1) .. replacement .. string.sub(source, last + 1)
end

local prefix = [[
local function probe(kind, data)
	local event = workspace:FindFirstChild(if game:GetService("RunService"):IsClient() then "SteeringTraceClient" else "SteeringTraceServer")
	if event and event:IsA("BindableEvent") then
		event:Fire(kind, workspace:GetServerTimeNow(), data)
	end
end
]]
local server = game:GetService("ServerScriptService"):WaitForChild("Server")
local client = game:GetService("StarterPlayer").StarterPlayerScripts:WaitForChild("Client")
local controller = client:WaitForChild("vehicle"):WaitForChild("VehicleController") :: ModuleScript
local service = server:WaitForChild("vehicle"):WaitForChild("VehicleService") :: ModuleScript
local physics = server.vehicle:WaitForChild("VehiclePhysics") :: ModuleScript
assert(not string.find(controller.Source, "local function probe", 1, true), "Already decorated")

local source = controller.Source
source = replace(source, "local VehicleController = {}", prefix .. [[
local sequence = 0
local function traceDrive(remote, throttle, steer)
	sequence += 1
	probe("send", {sequence, throttle, steer})
	remote:FireServer("Drive", throttle, steer, sequence)
end
local VehicleController = {}]])
source = replace(source, 'remote:FireServer("Drive", 0, 0)', "traceDrive(remote, 0, 0)")
source = replace(source, 'remote:FireServer(\n\t\t\t"Drive",', "traceDrive(\n\t\t\tremote,")
source = replace(
	source,
	"\t\tlocal sources = held[name] or {}",
	[[
		probe("input", {name, state.Name, input.KeyCode.Name})
		local sources = held[name] or {}]]
)
controller.Source = source

source = service.Source
source = replace(source, "local VehicleService = {}", prefix .. "local VehicleService = {}")
source = replace(source, "inputSteer: any)", "inputSteer: any, traceSequence: any)")
source = replace(
	source,
	"\t\t\tlocal now = os.clock()",
	[[
			probe("receive", {traceSequence or 0, inputThrottle, inputSteer, action})
			local now = os.clock()]]
)
source = replace(
	source,
	"throttle, steer, lastInput = inputThrottle, inputSteer, now",
	[[
throttle, steer, lastInput = inputThrottle, inputSteer, now
				probe("accept", {traceSequence or 0, throttle, steer})]]
)
source = replace(
	source,
	"if tokens < 1 then",
	[[if tokens < 1 then
				probe("rateDrop", {action, tokens})]]
)
source = replace(
	source,
	'if action == "Exit" then\n\t\t\t\tleave()',
	[[if action == "Exit" then
				probe("exitStart", {tokens, car.seat.Occupant ~= nil})
				leave()
				probe("exitDone", {tokens, car.seat.Occupant ~= nil})]]
)
service.Source = source

source = physics.Source
source = replace(source, "local VehiclePhysics = {}", prefix .. "local VehiclePhysics = {}")
if string.find(source, "local function contact(", 1, true) then
	source = replace(source, "local weight = 0", "local contactSamples = {}\n\t\tlocal weight = 0")
	source = replace(
		source,
		"if hit and hit.Normal.Y > 0.25 then",
		[[if hit and hit.Normal.Y > 0.25 then
				table.insert(contactSamples, {index, hit.Instance.Name, hit.Distance,
					hit.Position.X, hit.Position.Y, hit.Position.Z})]]
	)
	source = replace(source, "Instance = surface,", "Instance = surface, Samples = contactSamples,")
end
source = replace(
	source,
	"\t\tdt = math.clamp(dt, 1 / 240, 1 / 20)",
	[[
		local rawDt = dt
		local traceWheels = {}
		dt = math.clamp(dt, 1 / 240, 1 / 20)]]
)
source = replace(
	source,
	"\t\t\twheel.force.Force = force",
	[[
			wheel.force.Force = force
			local normal = if hit then hit.Normal else Vector3.yAxis
			table.insert(traceWheels, {
				wheel.name, wheel.grounded, wheel.length, wheel.steering,
				force.X, force.Y, force.Z, force:Dot(normal),
				if hit then hit.Instance.Name else "none", normal.X, normal.Y, normal.Z,
				wheel.attachment.Position.X, wheel.attachment.Position.Y, wheel.attachment.Position.Z,
				if typeof(hit) == "table" then hit.Samples else nil,
			})]]
)
source = replace(
	source,
	"\t\treturn forwardSpeed",
	[[
		local v = root.AssemblyLinearVelocity
		probe("physics", {rawDt, dt, throttle, steerInput, steering, target, parked,
			root.Position.X, root.Position.Y, root.Position.Z,
			v.X, v.Y, v.Z, root.AssemblyAngularVelocity.Y, frame.UpVector.Y, mass,
			traceWheels, braking, direction, frame.LookVector.X, frame.LookVector.Z})
		return forwardSpeed]]
)
physics.Source = source
return "Three modules decorated for tracing; gameplay calculations unchanged"
