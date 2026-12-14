--!strict

-- Isolated Studio road prototype. Production city/bootstrap and TEST DataStore
-- never run here. Vehicles use the unmodified production service and kernels.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Server = script.Parent.Server
local config = require(ReplicatedStorage:WaitForChild("CityV2Config"))
local Access = require(Server.game.DevAccess)
if not RunService:IsStudio() or game.GameId ~= 0 or not Access.allowed(nil) then
	return
end
local Vehicles = require(Server.vehicle.VehicleService)
local Store = require(Server.data.ProfileStore).new(require(Server.data.MemoryAdapter).new())
while not workspace:GetAttribute("CityV2TerrainRestored") do
	task.wait()
end
Vehicles.start()
Vehicles.setPermissionValidator(function(player: Player): boolean
	return Access.allowed(player.UserId) and Store:get(player.UserId) ~= nil
end, function(_player: Player, message: string)
	warn("[CityV2Prototype] " .. message)
end)

local remote = Instance.new("RemoteEvent")
remote.Name, remote.Parent = "CityV2PrototypeDev", ReplicatedStorage
local busy: { [Player]: boolean } = {}
local selected: { [Player]: string } = {}
local choices: { [string]: any } = {}
for _, item in config.fixtures do
	choices[item.id] = item
end
local function provision(player: Player)
	-- Only the chosen vehicle; another test vehicle must not obstruct the lane.
	local item = choices[selected[player] or "Car"]
	local ok, message = Vehicles.spawn(player, item.kind, item.catalog, {
		ParkingFrame = CFrame.lookAt(
			Vector3.new(unpack(item.position)),
			Vector3.new(unpack(item.look))
		),
	})
	assert(ok, message)
	player:SetAttribute("CityV2PrototypeReady", true)
end
local function added(player: Player)
	local ok, message = Store:open(player.UserId)
	assert(ok, message)
	if not player.Character then
		player.CharacterAdded:Wait()
	end
	task.wait(0.5)
	provision(player)
end
Players.PlayerAdded:Connect(added)
for _, player in Players:GetPlayers() do
	task.spawn(added, player)
end
remote.OnServerEvent:Connect(function(player: Player, requestId: any, choice: any)
	if
		not Access.allowed(player.UserId)
		or busy[player]
		or type(choice) ~= "string"
		or not choices[choice]
	then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.SeatPart then
		remote:FireClient(player, false, "Сначала выйди из транспорта")
		return
	end
	busy[player] = true
	local ok, message = Store:replaceForDevelopment(player.UserId, requestId, false)
	if ok then
		selected[player] = choice
		player:SetAttribute("CityV2PrototypeReady", false)
		for _, kind in { "Personal", "Work", "Bus" } do
			Vehicles.finish(player, kind, if kind == "Personal" then "volna" else nil)
		end
		player:LoadCharacterAsync()
		provision(player)
		player:SetAttribute("CityV2FreshReset", (player:GetAttribute("CityV2FreshReset") or 0) + 1)
	end
	busy[player] = nil
	remote:FireClient(player, ok, message)
end)
Players.PlayerRemoving:Connect(function(player: Player)
	busy[player] = nil
	selected[player] = nil
	Store:close(player.UserId)
end)

-- Four heads, one shared clock; no local lights/particles or network broadcasts.
local last = ""
local lights: { BasePart } = {}
for _, object in workspace:WaitForChild(config.sceneName):GetDescendants() do
	if object:IsA("BasePart") and object:GetAttribute("Axis") then
		table.insert(lights, object)
	end
end
local renewal = 0
RunService.Heartbeat:Connect(function(dt: number)
	renewal += dt
	if renewal >= 30 then
		renewal = 0
		for _, player in Players:GetPlayers() do
			if not busy[player] then
				Store:apply(player.UserId, nil)
			end
		end
	end
	local now = workspace:GetServerTimeNow()
	local slot = math.floor(now / 15)
	local amber = now % 15 >= 12
	local phase = tostring(slot) .. tostring(amber)
	if phase == last then
		return
	end
	last = phase
	for _, object in lights do
		local group = object:GetAttribute("PhaseGroup")
			or (if object:GetAttribute("Axis") == "A0" then 0 else 1)
		local count = object:GetAttribute("PhaseCount") or 2
		local active = slot % count == group
		local lit = (object.Name == "SignalGreen" and active and not amber)
			or (object.Name == "SignalAmber" and active and amber)
			or (object.Name == "SignalRed" and not active)
		object.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
		object.Color = if not lit
			then Color3.fromRGB(37, 44, 44)
			elseif object.Name == "SignalRed" then Color3.fromRGB(242, 74, 58)
			elseif object.Name == "SignalAmber" then Color3.fromRGB(255, 189, 49)
			else Color3.fromRGB(72, 219, 114)
	end
end)
