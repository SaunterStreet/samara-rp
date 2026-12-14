--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Calendar = require(Replicated.Shared.world.WeekendCalendar)
local Play = require(Replicated.Shared.world.FairPlay)
local Text = require(Replicated.Shared.localization.Text)
local R = require(script.Parent.Parent.game.BusinessRules)
local Stands = require(script.Parent.FairStands)
local Fair = {}
local function closeEnough(p: Player, stand: BasePart): boolean
	local c = p.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local human = c and c:FindFirstChildOfClass("Humanoid")
	return root ~= nil
		and root:IsA("BasePart")
		and human ~= nil
		and human.Health > 0
		and human.SeatPart == nil
		and (root.Position - stand.Position).Magnitude <= 12
end
function Fair.start(folder: Folder, city: any, profiles: any, publish: any, event: any)
	if event.id ~= "Fair" or not city.registry or typeof(city.registry.Spawn) ~= "Vector3" then
		return
	end
	local function active(): boolean
		local now = Calendar.now()
		return folder.Parent ~= nil and now >= event.start and now < event.finish
	end
	local stands = Stands.build(folder, city.registry.Spawn, active)
	local remote = Replicated:FindFirstChild("FairGamesCommand") :: RemoteEvent?
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name, remote.Parent = "FairGamesCommand", Replicated
	end
	local channel = remote :: RemoteEvent
	local rounds: { [Player]: any } = {}
	local rng = Random.new()
	local function send(p: Player, r: any, message: string, opened: boolean?)
		channel:FireClient(p, {
			Kind = r.kind,
			Opened = opened == true,
			Token = r.token,
			Turn = r.turn,
			Hits = r.hits,
			Target = r.target,
			Start = r.start,
			Reward = R.fairPrizes[r.kind],
			Practice = r.practice,
			Message = message,
			Finished = r.finished,
			Claim = r.claim,
		})
	end
	local function nextTarget(r: any)
		local n = if r.kind == "Rings" then 3 else 5
		local prev = r.target
		r.target = if prev
			then ((prev - 1 + rng:NextInteger(1, n - 1)) % n) + 1
			else rng:NextInteger(1, n)
		r.start = workspace:GetServerTimeNow() + 0.35
	end
	for kind, stand in stands do
		local part: BasePart = stand
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"FairGamePrompt", Text.source("Fair.Play"), Text.source("Fair." .. kind)
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = 8, false, part
		prompt.Triggered:Connect(function(p)
			if not active() or not closeEnough(p, part) then
				return
			end
			local d = profiles:get(p.UserId)
			if not d then
				return
			end
			local existing = rounds[p]
			if existing and existing.locked then
				return
			end
			if
				existing
				and existing.kind == kind
				and not existing.finished
				and workspace:GetServerTimeNow() < existing.deadline
			then
				send(p, existing, if existing.claim then "Pending" else "Play", true)
				return
			end
			local awards = d.Business and d.Business.FairAwards
			local r = {
				kind = kind,
				token = Http:GenerateGUID(false),
				turn = 1,
				hits = 0,
				locked = false,
				claim = false,
				finished = false,
				practice = awards ~= nil and (awards[kind] or 0) >= event.start,
				deadline = workspace:GetServerTimeNow() + Play.duration,
			}
			nextTarget(r)
			rounds[p] = r
			send(p, r, "Play", true)
		end)
	end
	local function pay(p: Player, r: any)
		r.locked = true
		local ok, reason = profiles:apply(
			p.UserId,
			"fair:" .. r.kind .. ":" .. tostring(event.start),
			function(data)
				return R.fairPrize(data, r.kind, event.start)
			end
		)
		r.locked = false
		if rounds[p] ~= r or not p.Parent then
			return
		end
		if not ok then
			r.claim = true
			send(p, r, if reason == "Full" then "Full" else "Pending")
			return
		end
		r.claim, r.finished = false, true
		publish(p)
		send(p, r, if reason == "Replayed" or reason == "Practice" then "Practice" else "Won")
	end
	local input = channel.OnServerEvent:Connect(
		function(p: Player, verb: any, token: any, turn: any, choice: any)
			local r = rounds[p]
			if not r or r.token ~= token or r.locked then
				return
			end
			if verb == "Close" then
				if not r.claim then
					rounds[p] = nil
				end
				return
			end
			if r.finished or turn ~= r.turn then
				return
			end
			local now = workspace:GetServerTimeNow()
			if
				not active()
				or (not r.claim and now > r.deadline)
				or not closeEnough(p, stands[r.kind])
			then
				r.finished = true
				send(p, r, "Closed")
				rounds[p] = nil
				return
			end
			if r.claim then
				if verb == "Claim" and now >= (r.lastClaim or 0) + 1 then
					r.lastClaim = now
					pay(p, r)
				end
				return
			end
			if verb ~= "Throw" then
				return
			end
			if now < r.start then
				if r.earlyAck ~= r.turn then
					r.earlyAck = r.turn
					send(p, r, "Play")
				end
				return
			end
			local delay = math.clamp(p:GetNetworkPing(), 0, 0.15)
			local hit = Play.hit(r.kind, r.target, choice, math.max(0, now - delay - r.start))
			if hit then
				r.hits += 1
			end
			if r.hits >= Play.needed then
				if r.practice then
					r.finished = true
					send(p, r, "Practice")
				else
					r.claim = true
					pay(p, r)
				end
			elseif r.turn >= Play.attempts then
				r.finished = true
				send(p, r, "Lost")
			else
				r.turn += 1
				nextTarget(r)
				send(p, r, if hit then "Hit" else "Miss")
			end
		end
	)
	local leaving = Players.PlayerRemoving:Connect(function(p)
		rounds[p] = nil
	end)
	folder.Destroying:Once(function()
		input:Disconnect()
		leaving:Disconnect()
		for p, r in rounds do
			if p.Parent and not r.finished then
				r.finished = true
				send(p, r, "Closed")
			end
		end
		table.clear(rounds)
	end)
end
return table.freeze(Fair)
