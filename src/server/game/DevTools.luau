--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Server-only developer tools; policy lives in DevAccess.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Access = require(script.Parent.DevAccess)
local Career = require(script.Parent.CareerRules)
local ProfileRules = require(script.Parent.Parent.data.DevProfileRules)
local DevTools = {}

local function enabled(): boolean
	return Access.canRegister()
end

local function finite(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local PROFESSIONS = {
	{ Id = "School", Name = L10n.source("Text.2a471af47c12") },
	{ Id = "Dealer", Name = L10n.source("Text.56097a08aa93") },
	{ Id = "Fuel", Name = L10n.source("Text.8e46e0b534e0") },
	{ Id = "Factory", Name = L10n.source("Text.375a930de738") },
	{ Id = "Courier", Name = L10n.source("Text.2cf0d3903511") },
	{ Id = "Construction", Name = L10n.source("Text.76528d25af5a") },
	{ Id = "Postal", Name = L10n.source("Text.47cabe21c5a4") },
	{ Id = "Mechanic", Name = L10n.source("Text.047ea51dd809") },
	{ Id = "CarCourier", Name = L10n.source("Text.6e6be42c9d97") },
	{ Id = "Sanitation", Name = L10n.source("Text.fb8b35adae1d") },
	{ Id = "Taxi", Name = L10n.source("Text.d9368186be17") },
	{ Id = "Bus", Name = L10n.source("Text.7210c3bccbad") },
	{ Id = "Minibus", Name = L10n.source("Text.50c0f977920b") },
	{ Id = "Trolley", Name = L10n.source("Text.4945dacba4c7") },
	{ Id = "Tram", Name = L10n.source("Text.0f3896cbf7b0") },
}

local function stopList(): { { Name: string, Position: Vector3 } }
	local list = {}
	local registry = require(ReplicatedStorage.Shared.world.CityRegistry).active()
	if registry then
		for _, stop in registry.Transit.Stops do
			table.insert(list, {
				Name = stop.Id .. " · " .. stop.Name,
				Position = Vector3.new(table.unpack(stop.Position)),
			})
		end
		table.sort(list, function(a, b)
			return a.Name < b.Name
		end)
		return list
	end
	for _, part in workspace:GetDescendants() do
		if part:IsA("BasePart") and string.match(part.Name, "^%u%a+_.+Platform$") then
			table.insert(list, { Name = part.Name, Position = part.Position })
		end
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	return list
end

function DevTools.start(deps: any)
	if not enabled() then
		return
	end
	local city, profiles, sessions = deps.city, deps.profiles, deps.sessions
	local remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = "DevAction", ReplicatedStorage
	local stops = stopList()

	local function hirePoint(id: string): Vector3?
		local locations = city.locations
		if id == "Dealer" or id == "Fuel" then
			return locations[id]
		elseif id == "School" then
			return locations.School
		elseif id == "Factory" then
			return locations.Factory
		elseif id == "Courier" then
			return locations.Depot
		end
		local prompt = (city.jobPrompts and city.jobPrompts[string.lower(id)])
			or (city.transportPrompts and city.transportPrompts[id])
			or (id == "Taxi" and city.prompts and city.prompts.Taxi)
		if prompt and prompt.Parent and prompt.Parent:IsA("BasePart") then
			return prompt.Parent.Position
		end
		return nil
	end

	local function teleport(player: Player, target: Vector3?)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if target and root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(target + Vector3.new(0, 4, 4))
		end
	end

	local function say(player: Player, text: string)
		remote:FireClient(player, "Notice", text)
	end

	remote.OnServerEvent:Connect(function(player: Player, command: any, value: any, requestId: any)
		local session = sessions[player]
		if
			not Access.allowed(player.UserId)
			or type(command) ~= "string"
			or #command > 32
			or not session
		then
			return
		end
		local now = os.clock()
		if now < (session.devNextRequest or 0) then
			return
		end
		session.devNextRequest = now + 0.1
		if command == "List" then
			local names = {}
			for _, s in stops do
				table.insert(names, s.Name)
			end
			remote:FireClient(player, "List", PROFESSIONS, names, { ProfileTools = true })
			return
		end
		local profileCommand = command == "ResetProfile" or command == "RestoreProfile"
		if session.busy or not profiles:get(player.UserId) then
			say(player, L10n.source("Text.f226c53dd29c"))
			if profileCommand and ProfileRules.requestId(requestId) then
				remote:FireClient(
					player,
					"ProfileResult",
					requestId,
					false,
					L10n.source("Text.c9f5348517b8")
				)
			end
			return
		end
		if
			(
				command == "Level"
				or command == "XP"
				or command == "Money"
				or command == "TeleportStop"
			) and not finite(value)
		then
			say(player, L10n.source("Text.8f8ca2f41967"))
			return
		end
		if type(value) == "string" and #value > 64 then
			return
		end
		local operationId: string? = nil
		if profileCommand and value ~= nil then
			return
		end -- never accept a target user ID
		if
			command == "Level"
			or command == "XP"
			or command == "Money"
			or command == "Grant"
			or profileCommand
		then
			if
				type(requestId) ~= "string"
				or #requestId ~= 36
				or not string.match(requestId, "^[%x%-]+$")
			then
				say(player, L10n.source("Text.e303d0365282"))
				return
			end
			operationId = "dev:" .. requestId
		end
		local userId = player.UserId
		if profileCommand then
			if not ProfileRules.requestId(requestId) then
				return
			end
			local restore = command == "RestoreProfile"
			local ok, reason = true, "Replayed"
			if not profiles:devReplayed(userId, requestId, restore) then
				local safe, ready, message = pcall(deps.beginProfileChange, player, session)
				ok, reason =
					safe and ready == true,
					if safe then message else L10n.source("Text.70acb657116a")
				if ok then
					ok, reason = profiles:replaceForDevelopment(userId, requestId, restore)
				end
				if ok and reason ~= "Replayed" then
					local restarted = pcall(deps.finishProfileChange, player, session)
					if not restarted then
						reason = L10n.source("Text.cd6ee21f9dd2")
					end
				else
					deps.cancelProfileChange(player, session)
				end
			end
			local messages = {
				ProfileReset = L10n.source("Text.b1eff63c5711"),
				ProfileRestored = L10n.source("Text.1b3685f2a4a0"),
				Replayed = L10n.source("Text.4ccc31295ab2"),
				InvalidBackup = L10n.source("Text.f5eec5d1efec"),
				BackupUnavailable = L10n.source("Text.26098ba7cc29"),
				OutcomeUnknown = L10n.source("Text.4ef706b80069"),
				PendingSettlement = L10n.source("Text.709345310f71"),
				ProfileBusy = L10n.source("Text.47e4b7e816d7"),
			}
			remote:FireClient(player, "ProfileResult", requestId, ok, messages[reason] or reason)
			deps.refresh(player)
			return
		end
		local function apply(change: any): (boolean, string)
			session.busy = true
			local success, accepted, result = pcall(function()
				return profiles:apply(userId, operationId, change)
			end)
			session.busy = false
			if not success then
				return false, "ProfileBusy"
			end
			return accepted == true, tostring(result or "OK")
		end
		local ok, reason = true, "OK"
		if command == "Level" and type(value) == "number" then
			local level = math.clamp(math.floor(value), 1, Career.MaximumLevel)
			ok, reason = apply(function(data)
				data.Career.XP = Career.threshold(level)
				data.Career.LevelSeen = math.min(data.Career.LevelSeen, level)
				return true, "Level " .. level
			end)
			if ok then
				reason = L10n.source("Text.929d8757b6d0") .. level
			end
		elseif command == "XP" and type(value) == "number" then
			local amount = math.clamp(math.floor(value), 1, 100000)
			ok, reason = apply(function(data)
				Career.addXP(data, math.min(amount, Career.MaximumCounter - data.Career.XP))
				return true, "XPGranted"
			end)
			if ok then
				reason = "+" .. amount .. " XP (DEV)"
			end
		elseif command == "PayQuote" and type(value) == "string" then
			local definition = require(script.Parent.EconomyConfig).Operations[value]
			if definition then
				local data = profiles:get(userId)
				local level = Career.level(data.Career.XP)
				local pay = Career.quote(
					data.Career.XP,
					value,
					data.Career.PayRemainder,
					data.Career.Operations
				)
				reason = string.format(
					"%s: %d x %.1f = %d RUB",
					value,
					definition.BasePay,
					Career.multiplier(level),
					pay
				)
			else
				ok, reason = false, "UnknownOperation"
			end
		elseif command == "MigrateV3" then
			local Schema = require(script.Parent.Parent.data.ProfileSchema)
			local adapter = require(script.Parent.Parent.data.MemoryAdapter).new()
			local store = require(script.Parent.Parent.data.ProfileStore).new(adapter)
			local fixture = Schema.new()
			fixture.Version = 3
			fixture.Career = { XP = 3360, PayRemainder = 17, Earned = 500, WorkSeconds = 600 }
			fixture.Balance = profiles:get(userId).Balance
			fixture.Owned.volna = true
			fixture.Civic.Passport = true
			fixture.Quests.Completed.Passport = true
			adapter.records.Player_90333 = fixture
			local opened = store:open(90333)
			local migrated = store:get(90333)
			ok = opened
				and migrated.Version == 5
				and Career.level(migrated.Career.XP) == 5
				and migrated.Balance == fixture.Balance
				and migrated.Owned.volna
				and migrated.Civic.Passport
				and migrated.Quests.Completed.Passport
			reason = if ok
				then "Memory v3 -> v4: L5 retained; balance/car/passport/quests retained"
				else "Migration fixture failed"
			store:close(90333)
		elseif command == "Money" and type(value) == "number" then
			local amount = math.clamp(math.floor(value), 1, 1000000)
			ok, reason = apply(function(data)
				data.Balance = math.min(1e9, data.Balance + amount)
				return true, "Money"
			end)
			if ok then
				reason = "+" .. amount .. L10n.source("Text.c991d316e18c")
			end
		elseif command == "Grant" and type(value) == "string" then
			ok, reason = apply(function(data)
				if value == "B" then
					data.LicenseB = true
				elseif value == "Passport" or value == "Bank" or value == "Phone" then
					data.Civic[value] = true
					if value == "Phone" then
						data.Immersion.PhoneModel = data.Immersion.PhoneModel or "Onsong"
					end
				elseif value == "Moped" then
					data.Owned.moped = true
					require(script.Parent.Parent.data.GarageSchema).migrate(data)
				elseif value == "All" then
					data.LicenseB = true
					data.Civic.Passport, data.Civic.Bank, data.Civic.Phone = true, true, true
					data.Immersion.PhoneModel = data.Immersion.PhoneModel or "Onsong"
				else
					return false, "UnknownGrant"
				end
				return true, "Granted"
			end)
			if ok then
				reason = L10n.source("Text.3a1a1aa8f76a") .. value
			end
		elseif command == "FlipPersonal" then
			ok, reason = require(script.Parent.Parent.vehicle.VehicleService).devFlip(player)
		elseif command == "TeleportJob" and type(value) == "string" then
			local target = hirePoint(value)
			if target then
				teleport(player, target)
				reason = L10n.source("Text.8fa6e5a3ada3") .. value
			else
				ok, reason = false, L10n.source("Text.de0aa867238f") .. value
			end
		elseif command == "TeleportStop" and type(value) == "number" then
			local stop = stops[math.floor(value)]
			if stop then
				teleport(player, stop.Position)
				reason = L10n.source("Text.1d0c5beaccd9") .. stop.Name
			else
				ok, reason = false, L10n.source("Text.375af069dd76")
			end
		elseif command == "EndShift" then
			local action = if session.factoryJob
				then "FactoryQuit"
				elseif session.occupation then "JobEnd"
				elseif session.transportWork then "TransportEnd"
				elseif session.job then "JobQuit"
				elseif session.taxiShift then "TaxiEnd"
				else nil
			reason = if action
				then deps.handle(player, action, nil)
				else L10n.source("Text.3a724f9090b3")
		else
			ok, reason = false, L10n.source("Text.90582bc5910b")
		end
		say(
			player,
			if ok then tostring(reason) else L10n.source("Text.37eceb9f52a5") .. tostring(reason)
		)
		deps.refresh(player)
	end)
end

return DevTools
