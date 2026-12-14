--!strict
-- Isolated two-client StudioTestService fixture. MemoryAdapter; preapproved test name only.
local ST = game:GetService("StudioTestService")
local ok, result = xpcall(function()
	local Players = game.Players
	local root = game.ServerScriptService.Server
	local Store = require(root.data.ProfileStore)
	local profiles = Store.new(require(root.data.MemoryAdapter).new())
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Phase2ShareAudit"
	remote.Parent = game.ReplicatedStorage
	local ready, received = {}, {}
	remote.OnServerEvent:Connect(function(p, kind, value)
		if kind == "Ready" then
			ready[p] = true
		elseif kind == "Received" then
			received[p] = value
		end
	end)
	local sessions = {}
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.Position = Vector3.new(0, 10, 0)
	holder.Parent = workspace
	local op = Instance.new("ProximityPrompt")
	op.Parent = holder
	local atm = Instance.new("ProximityPrompt")
	atm.Parent = holder
	local scene = {
		Platform = Vector3.new(0, 10, 0),
		Exit = Vector3.zero,
		Photo = Vector3.zero,
		Operator = Vector3.zero,
		ATM = Vector3.zero,
		Board = { Text = "" },
		OperatorPrompt = op,
		ATMPrompt = atm,
	}
	local civic = require(root.game.CivicService).new({
		profiles = profiles,
		city = {
			locations = { Passport = Vector3.zero, Bank = Vector3.zero, PhoneShop = Vector3.zero },
		},
		sessions = sessions,
		scene = scene,
		publish = function() end,
		handle = function() end,
		filterName = function(a, b)
			return a .. " " .. b
		end,
	})
	local deadline = os.clock() + 45
	while #Players:GetPlayers() < 2 and os.clock() < deadline do
		task.wait(0.2)
	end
	local list = Players:GetPlayers()
	assert(#list == 2, "Two clients did not join")
	for i, p in list do
		assert(profiles:open(p.UserId))
		assert(profiles:apply(p.UserId, nil, function(d)
			d.Civic.Passport = true
			d.Immersion.ArrivalSeen = true
			d.Immersion.Passport = {
				First = "Артём",
				Last = "Волжский",
				Birth = { Day = 12, Month = 6, Year = 2000 },
				Series = "СР63",
				Number = "90222",
				OwnerUserId = 90222,
				Issued = os.time(),
				Appearance = {},
			}
			return true, "Fixture"
		end))
		sessions[p] = {}
		civic.added(p, sessions[p])
		while not p.Character or not p.Character:FindFirstChild("HumanoidRootPart") do
			task.wait(0.1)
		end
		p.Character:PivotTo(CFrame.new(i * 4, 20, 0))
		p.Character.HumanoidRootPart.Anchored = true
	end
	while
		(not ready[list[1]] or not ready[list[2]] or not sessions[list[1]].publicName)
		and os.clock() < deadline
	do
		task.wait(0.1)
	end
	assert(ready[list[1]] and ready[list[2]], "Clients not ready")
	local sender, target = list[1], list[2]
	local response = civic.handle(sender, sessions[sender], "CivicShowPassport", nil)
	while not received[target] and os.clock() < deadline do
		task.wait(0.1)
	end
	assert(
		received[target] and received[target].Name == "Артём Волжский",
		"Recipient did not open passport"
	)
	assert(received[target].UI == true, "Recipient book not rendered")
	assert(not received[sender], "Document sent to wrong client")
	local original = received[target].Count
	civic.handle(sender, sessions[sender], "CivicShowPassport", nil)
	task.wait(0.4)
	assert(received[target].Count == original, "Cooldown bypass")
	task.wait(5)
	target.Character:PivotTo(CFrame.new(100, 20, 0))
	local far = civic.handle(sender, sessions[sender], "CivicShowPassport", nil)
	task.wait(0.4)
	assert(received[target].Count == original, "Document sent over distance")
	civic.destroy()
	return {
		Passed = 4,
		Storage = "MemoryAdapter",
		Filter = "Fixture",
		Response = response,
		Far = far,
	}
end, debug.traceback)
ST:EndTest({ Ok = ok, Result = result })
