--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Tags = game:GetService("CollectionService")
local Text = require(Replicated.Shared.localization.Text)
local Rules = require(script.Parent.PostGiftRules)
local Today = require(script.Parent.TodayRules)
local Service = {}
function Service.new(profiles: any, publish: (Player) -> ()): any
	local event = Instance.new("RemoteEvent")
	event.Name, event.Parent = "PostGiftEvent", Replicated
	local timers, busy = {}, {}
	local random = Random.new()
	local subs = {}
	local taggedPrompt: ProximityPrompt? = nil
	local function sync(p: Player)
		local d = profiles:get(p.UserId)
		local unlocked = d and Today.unlocked(d)
		local status = Rules.status(d and d.PostGift, os.time())
		local ready = unlocked == true and status.Ready
		if p:GetAttribute("PostGiftReady") ~= ready then
			p:SetAttribute("PostGiftReady", ready)
		end
		local nextAt = if unlocked and not ready then status.NextAt else nil
		local previous = timers[p]
		if previous then
			if previous.at == nextAt then
				return
			end
			task.cancel(previous.task)
			timers[p] = nil
		end
		if not nextAt then
			return
		end
		local timer = { at = status.NextAt }
		timers[p] = timer
		timer.task = task.delay(math.max(1, status.NextAt - os.time()), function()
			timers[p] = nil
			if p.Parent == Players then
				sync(p)
				publish(p)
			end
		end)
	end
	local function bind(room: Instance)
		if room.Name ~= "PostOffice" or not room:IsA("Model") then
			return
		end
		local counter = nil
		for _, v in room:GetDescendants() do
			if v:IsA("BasePart") and v.Name:match("^Fixture_PostalWindowTop_") then
				counter = v
				break
			end
		end
		if not counter then
			warn("[PostGift] PostOffice: missing Fixture_PostalWindowTop")
			return
		end
		if room:FindFirstChild("DailyParcel") then
			return
		end
		local box = Instance.new("Part")
		box.Name, box.Size = "DailyParcel", Vector3.new(1.8, 1.15, 1.36)
		box.CFrame = counter.CFrame
			* CFrame.new(-counter.Size.X / 2 + 1.4, (counter.Size.Y + box.Size.Y) / 2, 0.38)
		box.Color, box.Material = Color3.fromRGB(170, 125, 80), Enum.Material.Wood
		box.Anchored, box.CanCollide, box.CanTouch = true, false, false
		local tape = Instance.new("Part")
		tape.Name, tape.Size = "PaperBand", Vector3.new(0.32, 1.17, 1.38)
		tape.Color, tape.Material = Color3.fromRGB(227, 208, 157), Enum.Material.SmoothPlastic
		tape.Anchored, tape.CanCollide, tape.CanQuery, tape.CanTouch = true, false, false, false
		tape.CFrame, tape.Parent = box.CFrame, box
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"CollectDailyParcel", Text.source("PostGift.Open"), Text.source("PostGift.Window")
		prompt.MaxActivationDistance, prompt.HoldDuration, prompt.RequiresLineOfSight =
			6.5, 0, false
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
		prompt.Parent = box
		Tags:AddTag(prompt, "DailyPostCounter")
		local function near(p: Player)
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local human = char and char:FindFirstChildOfClass("Humanoid")
			return p.Parent == Players
				and human ~= nil
				and root ~= nil
				and root:IsA("BasePart")
				and Rules.atCounter(
					p:GetAttribute("InteriorId"),
					human.Health,
					human.SeatPart ~= nil,
					(root.Position - box.Position).Magnitude
				)
		end
		prompt.Triggered:Connect(function(p)
			if busy[p] or not near(p) then
				return
			end
			local data = profiles:get(p.UserId)
			if
				not data
				or not Today.unlocked(data)
				or not Rules.status(data.PostGift, os.time()).Ready
			then
				return
			end
			busy[p] = true
			local seq = if data.PostGift then data.PostGift.Claims + 1 else 1
			local roll = random:NextInteger(0, 1000000000)
			local success, err = pcall(function()
				local ok = profiles:apply(p.UserId, "postgift:" .. tostring(seq), function(d)
					if not near(p) or not Today.unlocked(d) then
						return false, "Locked"
					end
					-- A delayed attempt cannot be reused to collect a subsequently eligible gift.
					if (if d.PostGift then d.PostGift.Claims else 0) ~= seq - 1 then
						return false, "Stale"
					end
					return Rules.claim(d, os.time(), roll)
				end)
				if not ok or p.Parent ~= Players then
					return
				end
				local d = profiles:get(p.UserId)
				if d and d.PostGift and d.PostGift.Claims == seq then
					sync(p)
					event:FireClient(p, "Received", d.PostGift.Last)
					publish(p)
				end
			end)
			busy[p] = nil
			if not success then
				warn("[PostGift] ", err)
			end
		end)
		taggedPrompt = prompt
		box.Parent = room
	end
	local function watch(rooms: Instance)
		local room = rooms:FindFirstChild("PostOffice")
		if room then
			bind(room)
		end
		table.insert(subs, rooms.ChildAdded:Connect(bind))
	end
	local rooms = workspace:FindFirstChild("Interiors")
	if rooms then
		watch(rooms)
	end
	table.insert(
		subs,
		workspace.ChildAdded:Connect(function(v)
			if v.Name == "Interiors" then
				watch(v)
			end
		end)
	)
	table.insert(
		subs,
		Players.PlayerRemoving:Connect(function(p)
			if timers[p] then
				task.cancel(timers[p].task)
				timers[p] = nil
			end
			busy[p] = nil
		end)
	)
	for _, p in Players:GetPlayers() do
		if profiles:get(p.UserId) then
			sync(p)
		end
	end
	return {
		sync = sync,
		destroy = function()
			for _, conn in subs do
				conn:Disconnect()
			end
			for _, t in timers do
				task.cancel(t.task)
			end
			if taggedPrompt and taggedPrompt.Parent then
				taggedPrompt.Parent:Destroy()
			end
			event:Destroy()
		end,
	}
end
return Service
