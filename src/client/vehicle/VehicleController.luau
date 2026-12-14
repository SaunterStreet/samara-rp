--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Config = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("vehicle"):WaitForChild("VehicleConfig")
)

local Steering = require(ReplicatedStorage.Shared.vehicle.VehicleSteering)
local Controls = require(script.Parent.DrivingControls)
local DriverSimulation = require(script.Parent.DriverSimulation)
local ModalState = require(script.Parent.Parent.ui.ModalState)
local VehicleController = {}
local BINDINGS = {
	PrototypeAccelerate = { Enum.KeyCode.W, Enum.KeyCode.Up },
	PrototypeBrake = { Enum.KeyCode.S, Enum.KeyCode.Down },
	PrototypeLeft = { Enum.KeyCode.A, Enum.KeyCode.Left },
	PrototypeRight = { Enum.KeyCode.D, Enum.KeyCode.Right },
	PrototypeExit = { Enum.KeyCode.F },
	PrototypeReset = { Enum.KeyCode.R },
	PrototypeLights = { Enum.KeyCode.L },
	PrototypeBelt = { Enum.KeyCode.B },
	PrototypeHorn = { Enum.KeyCode.H },
	PrototypeSignalLeft = { Enum.KeyCode.Q },
	PrototypeSignalRight = { Enum.KeyCode.E },
	PrototypeHandbrake = { Enum.KeyCode.Space, Enum.KeyCode.ButtonR1 },
}

function VehicleController.start()
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild("VehicleControl") :: RemoteEvent
	local active = false
	local held: { [string]: { [any]: boolean } } = {}
	local elapsed = 0
	local displayCar: Model? = nil
	local simulator: any = nil
	local simulationLease: any = nil
	local displayResponse, displayAngle = 0, 0
	local displayTime, displayIntent = os.clock(), 0
	local controls: any
	local connections: { RBXScriptConnection } = {}
	local characterConnections: { RBXScriptConnection } = {}

	local function pressed(name: string): number
		return if held[name] and next(held[name]) ~= nil then 1 else 0
	end
	local function send()
		remote:FireServer(
			"Drive",
			pressed("PrototypeAccelerate") - pressed("PrototypeBrake"),
			pressed("PrototypeRight") - pressed("PrototypeLeft")
		)
	end
	local function advanceDisplay(now: number)
		local root = if displayCar then displayCar:FindFirstChild("Chassis") :: BasePart? else nil
		local remaining = math.clamp(now - displayTime, 0, 0.1)
		displayTime = now
		if not root then
			return
		end
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		while remaining > 0 do
			local dt = math.min(remaining, 1 / 60)
			displayResponse = Steering.response(displayResponse, displayIntent, speed, dt, Config)
			local target = Steering.angle(displayResponse, speed, Config)
			local rate = if displayIntent == 0
				then Config.CenteringRate
				else Steering.rate(speed, Config)
			displayAngle += math.clamp(target - displayAngle, -rate * dt, rate * dt)
			remaining -= dt
		end
	end
	local function clear()
		advanceDisplay(os.clock())
		displayIntent = 0
		table.clear(held)
		elapsed = 0
		if active then
			remote:FireServer("Drive", 0, 0)
		end
	end
	-- Touch and keyboard feed the same bounded intentions; physics is unchanged.
	local function action(
		name: string,
		state: Enum.UserInputState,
		input: any
	): Enum.ContextActionResult
		if not active then
			return Enum.ContextActionResult.Pass
		end
		if UserInputService:GetFocusedTextBox() or ModalState.blocked(player.PlayerGui) then
			clear()
			return Enum.ContextActionResult.Pass
		end
		advanceDisplay(os.clock())
		local sources = held[name] or {}
		held[name] = sources
		local source = if input.UserInputType == Enum.UserInputType.Touch
			then input
			else input.KeyCode
		if state == Enum.UserInputState.Begin then
			sources[source] = true
			if name == "PrototypeExit" then
				clear()
				remote:FireServer("Exit")
			elseif name == "PrototypeReset" then
				clear()
				remote:FireServer("Reset")
			elseif
				name == "PrototypeLights"
				or name == "PrototypeBelt"
				or name == "PrototypeHorn"
				or name == "PrototypeSignalLeft"
				or name == "PrototypeSignalRight"
			then
				remote:FireServer(string.sub(name, 10))
			end
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			sources[source] = nil
		end
		displayIntent = pressed("PrototypeRight") - pressed("PrototypeLeft")
		if
			name == "PrototypeAccelerate"
			or name == "PrototypeBrake"
			or name == "PrototypeLeft"
			or name == "PrototypeRight"
		then
			-- Edges must not wait for the keepalive timer, including short taps.
			send()
			elapsed = 0
		end
		return Enum.ContextActionResult.Sink
	end
	local function seated(enabled: boolean, seat: BasePart?)
		clear()
		active = enabled
			and seat ~= nil
			and seat.Name == "DriverSeat"
			and seat.Parent ~= nil
			and (
				seat.Parent:GetAttribute("VehicleKernel") == "ArcadeRaycastV1"
				or seat.Parent:GetAttribute("VehicleKernel") == "DeliveryBikeV1"
				or seat.Parent:GetAttribute("VehicleKernel") == "ServiceHeavyRaycastV1"
				or seat.Parent:GetAttribute("VehicleKernel") == "ServiceTramForcesV1"
			)
		player.PlayerGui:SetAttribute("DrivingActive", active)
		displayCar = if active and seat then seat.Parent :: Model else nil
		displayResponse, displayAngle = 0, 0
		displayTime, displayIntent = os.clock(), 0
		simulator, simulationLease = nil, nil
		controls.seated(active, displayCar)
		if active then
			for name, keys in BINDINGS do
				ContextActionService:BindActionAtPriority(
					name,
					action,
					false,
					3000,
					table.unpack(keys)
				)
			end
		else
			for name in BINDINGS do
				ContextActionService:UnbindAction(name)
			end
		end
	end
	controls = Controls.create(action, clear)

	local function characterAdded(character: Model)
		if player.Character ~= character or not character.Parent then
			return
		end
		for _, c in characterConnections do
			c:Disconnect()
		end
		table.clear(characterConnections)
		seated(false, nil)
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		if
			player.Character ~= character
			or humanoid.Parent ~= character
			or humanoid.Health <= 0
		then
			return
		end
		local function updateSeat(enabled: boolean, seat: BasePart?)
			if
				player.Character == character
				and humanoid.Parent == character
				and humanoid.Health > 0
			then
				seated(enabled, seat)
			end
		end
		table.insert(characterConnections, humanoid.Seated:Connect(updateSeat))
		table.insert(
			characterConnections,
			humanoid.Died:Connect(function()
				if player.Character == character then
					seated(false, nil)
				end
			end)
		)
		-- Starting/restoring Client while already seated produces no new Seated
		-- edge. Connect first, then reconcile the current real Humanoid state.
		updateSeat(humanoid.SeatPart ~= nil, humanoid.SeatPart)
	end
	table.insert(connections, player.CharacterAdded:Connect(characterAdded))
	if player.Character then
		task.spawn(characterAdded, player.Character)
	end
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(clear))
	table.insert(connections, UserInputService.TextBoxFocused:Connect(clear))
	RunService:BindToRenderStep(
		"VehicleWheelPrediction",
		Enum.RenderPriority.Camera.Value + 1,
		function()
			local car = displayCar
			if
				not (script.Parent.Parent :: LocalScript).Enabled
				or not active
				or not car
				or car:GetAttribute("VehicleKernel") ~= "ArcadeRaycastV1"
				or car:GetAttribute("SimulationDriver") == player.UserId
				or not Config.DriverWheelPrediction
			then
				return
			end
			local root = car:FindFirstChild("Chassis") :: BasePart?
			if not root then
				return
			end
			advanceDisplay(os.clock())
			for _, axle in Config.Axles do
				if not axle.Steering then
					continue
				end
				for _, side in { -1, 1 } do
					local name = axle.Name .. (if side < 0 then "Left" else "Right") .. "Wheel"
					local wheel = car:FindFirstChild(name)
					local joint = if wheel
						then wheel:FindFirstChild("WheelVisual") :: Motor6D?
						else nil
					if joint then
						local base = joint.C0
						local current = math.deg(math.atan2(base.RightVector.Z, base.RightVector.X))
						local desired = Steering.wheelAngle(displayAngle, side, Config)
						-- Local visual correction preserves suspension/spin; never touches the body.
						joint.C0 = CFrame.new(base.Position)
							* CFrame.Angles(0, -math.rad(desired - current), 0)
							* base.Rotation
					end
				end
			end
		end
	)
	local simulationConnection = RunService.PreSimulation:Connect(function(dt)
		local car = displayCar
		local lease = car and car:GetAttribute("SimulationLease")
		if not active or not car or car:GetAttribute("SimulationDriver") ~= player.UserId then
			simulator, simulationLease = nil, nil
			return
		end
		if lease ~= simulationLease then
			simulator = nil
			simulationLease = lease
		end
		if not simulator then
			simulator = DriverSimulation.bind(car)
		end
		if simulator then
			local blocked = ModalState.blocked(player.PlayerGui)
				or UserInputService:GetFocusedTextBox() ~= nil
			local throttle = if blocked
				then 0
				else pressed("PrototypeAccelerate") - pressed("PrototypeBrake")
			local steer = if blocked
				then 0
				else pressed("PrototypeRight") - pressed("PrototypeLeft")
			local root = car.PrimaryPart
			if
				root
				and car:GetAttribute("FuelEmpty") == true
				and throttle * root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector) >= 0
			then
				throttle = 0
			end
			local handbrake = not blocked and pressed("PrototypeHandbrake") == 1
			simulator.step(throttle, steer, blocked, dt, nil, handbrake)
		end
	end)
	local heartbeat = RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < Config.InputInterval then
			return
		end
		elapsed %= Config.InputInterval
		local fleet = workspace:FindFirstChild("Vehicles")
		if fleet then
			for _, model in fleet:GetChildren() do
				if
					model:IsA("Model")
					and (model ~= displayCar or model:GetAttribute("SimulationDriver") ~= player.UserId)
					and (model:GetAttribute("SimulationDriver") or 0) ~= 0
				then
					DriverSimulation.observe(model)
				end
			end
		end
		-- A newly spawned test car may replicate its seat before its kernel attributes.
		-- Reconcile on the existing input tick rather than losing the one Seated edge.
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local seat = human and human.SeatPart
		local model = seat and seat.Parent
		local kernel = model and model:GetAttribute("VehicleKernel")
		local ready = seat ~= nil
			and seat.Name == "DriverSeat"
			and human.Health > 0
			and (
				kernel == "ArcadeRaycastV1"
				or kernel == "DeliveryBikeV1"
				or kernel == "ServiceHeavyRaycastV1"
				or kernel == "ServiceTramForcesV1"
			)
		if ready ~= active or (ready and model ~= displayCar) then
			seated(ready, seat)
		end
		if active then
			send()
		end
	end)
	script.Destroying:Once(function()
		clear()
		for name in BINDINGS do
			ContextActionService:UnbindAction(name)
		end
		RunService:UnbindFromRenderStep("VehicleWheelPrediction")
		heartbeat:Disconnect()
		simulationConnection:Disconnect()
		for _, c in connections do
			c:Disconnect()
		end
		for _, c in characterConnections do
			c:Disconnect()
		end
		player.PlayerGui:SetAttribute("DrivingActive", false)
		controls.destroy()
	end)
end

return VehicleController
