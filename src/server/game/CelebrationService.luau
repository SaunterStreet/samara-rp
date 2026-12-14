--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Rules = require(script.Parent.CelebrationRules)
local Housing = require(script.Parent.HouseholdRules)
local Art = require(script.Parent.Parent.world.CelebrationArt)
local Service = {}
local sites = {
	Wedding = "MapLabel_Hall",
	FamilyDay = "PedestrianZone_QuayWalk3",
	Courtyard = "Address_Depot_Porch001",
}
local function venue(cityRoot: Instance, kind: string): CFrame?
	local markers = cityRoot:FindFirstChild("Markers")
	local special = markers and markers:FindFirstChild("Celebrations")
	local marker = special and special:FindFirstChild(kind)
		or markers and markers:FindFirstChild((sites :: any)[kind], true)
	if not marker or not marker:IsA("BasePart") then
		return nil
	end
	local ground = RaycastParams.new()
	ground.RespectCanCollide = true
	local space = OverlapParams.new()
	space.RespectCanCollide = true
	local roads = cityRoot:FindFirstChild("Roads")
	for _, distance in { 0, 8, 16, 24, 32 } do
		for i = 1, if distance == 0 then 1 else 8 do
			local theta = i * math.pi / 4
			local offset = Vector3.new(math.cos(theta) * distance, 0, math.sin(theta) * distance)
			local hit = workspace:Raycast(
				marker.Position + offset + Vector3.yAxis * 8,
				-Vector3.yAxis * 25,
				ground
			)
			if
				not hit
				or hit.Normal.Y < 0.9
				or math.abs(hit.Position.Y - marker.Position.Y) > 7
				or (roads and hit.Instance:IsDescendantOf(roads))
			then
				continue
			end
			local at = CFrame.new(hit.Position) * marker.CFrame.Rotation
			if
				#workspace:GetPartBoundsInBox(
					at * CFrame.new(0, 4.6, 0),
					Vector3.new(12, 8, 6),
					space
				) == 0
			then
				return at
			end
		end
	end
	return nil
end
function Service.start(profiles: any, homeOwner: (Player) -> number?, enter: any)
	local root = workspace:FindFirstChild("City")
	if not root then
		return
	end
	local action, notice = Instance.new("RemoteFunction"), Instance.new("RemoteEvent")
	action.Name, notice.Name = "CelebrationAction", "CelebrationNotice"
	local events: { [string]: any }, membership: { [number]: string }, reserved: { [string]: string } =
		{}, {}, {}
	local last, working, lastCheer = {}, {}, {}
	local lastHosted, lastReceived = {}, {}
	local function waypoint(player: Player, event: any?)
		player:SetAttribute("CelebrationKind", if event then event.kind else nil)
		player:SetAttribute(
			"CelebrationDestination",
			if event and event.kind ~= "Housewarming" then event.at.Position else nil
		)
	end
	local function changed(event: any, why: string?, recipient: Player?)
		for _, other in Players:GetPlayers() do
			local uid = other.UserId
			if
				uid == event.host
				or event.guests[uid]
				or event.invited[uid]
				or other == recipient
			then
				notice:FireClient(
					other,
					if other == recipient then why or "Changed" else "Changed",
					event.kind
				)
			end
		end
	end
	local function finish(event: any)
		if events[event.id] ~= event then
			return
		end
		events[event.id] = nil
		if reserved[event.kind] == event.id then
			reserved[event.kind] = nil
		end
		if event.timer then
			task.cancel(event.timer)
			event.timer = nil
		end
		if event.watch then
			event.watch:Disconnect()
		end
		for _, p in Players:GetPlayers() do
			if membership[p.UserId] == event.id then
				membership[p.UserId] = nil
				waypoint(p, nil)
			end
		end
		event.decor:Destroy()
		changed(event)
	end
	local function snapshot(p: Player): any
		local uid, now = p.UserId, os.time()
		local result: any = { Invites = {} }
		local event = events[membership[uid]]
		if event then
			local names = { event.hostName }
			for guest in event.guests do
				local person = Players:GetPlayerByUserId(guest)
				if person then
					table.insert(names, person.DisplayName)
				end
			end
			result.Current = {
				Kind = event.kind,
				Host = event.host == uid,
				Name = event.hostName,
				Guests = names,
				Ends = event.ends,
			}
			if uid == event.host then
				local peers = {}
				for _, peer in Players:GetPlayers() do
					if
						peer ~= p
						and not membership[peer.UserId]
						and not ((event.invited[peer.UserId] or 0) > now)
					then
						table.insert(peers, { Id = peer.UserId, Name = peer.DisplayName })
					end
				end
				result.Current.Peers = peers
			end
		end
		for id, row in events do
			if (row.invited[uid] or 0) > now then
				table.insert(result.Invites, { Id = id, Kind = row.kind, Name = row.hostName })
			end
		end
		return result
	end
	local function execute(p: Player, cmd: string, arg: any): string
		local uid, now = p.UserId, os.time()
		local active = events[membership[uid]]
		if cmd == "Create" and not active and typeof(arg) == "string" then
			if lastHosted[p] and now - lastHosted[p] < 12 then
				return "Wait"
			end
			local event = Rules.create(arg, uid, now)
			if not event then
				return "Unavailable"
			end
			local parent: Instance = root
			local at: CFrame?
			if arg == "Housewarming" then
				local data = profiles:get(uid)
				if not data or not Housing.active(data.Household.Home, now) then
					return "OwnRoom"
				end
				local rooms = workspace:FindFirstChild("PrivateHomes")
				local room = rooms and rooms:FindFirstChild("Home_" .. uid)
				local floor = room and room:FindFirstChild("Floor")
				if not room or not floor or not floor:IsA("BasePart") or homeOwner(p) ~= uid then
					return "OwnRoom"
				end
				at = floor.CFrame * CFrame.new(0, floor.Size.Y / 2, -2)
				parent = room
			else
				if reserved[arg] then
					return "Occupied"
				end
				at = venue(root, arg)
			end
			if not at then
				return "Unavailable"
			end
			event.at, event.id, event.hostName = at, Http:GenerateGUID(false), p.DisplayName
			event.decor = Art.place(parent, at, arg)
			events[event.id], membership[uid] = event, event.id
			if arg ~= "Housewarming" then
				reserved[arg] = event.id
			end
			event.watch = parent.Destroying:Connect(function()
				task.defer(finish, event)
			end)
			event.timer = task.delay(Rules.Duration, function()
				event.timer = nil
				finish(event)
			end)
			waypoint(p, event)
			lastHosted[p] = now
			return "Created"
		elseif
			cmd == "Invite"
			and active
			and active.host == uid
			and typeof(arg) == "number"
			and math.abs(arg) < 2 ^ 53
			and arg % 1 == 0
		then
			local peer = Players:GetPlayerByUserId(arg)
			if peer and lastReceived[peer] and now - lastReceived[peer] < 30 then
				return "Wait"
			end
			if peer and not membership[arg] and Rules.invite(active, arg, now) then
				lastReceived[peer] = now
				changed(active, "Invited", peer)
				return "Sent"
			end
		elseif (cmd == "Accept" or cmd == "Decline") and typeof(arg) == "string" and #arg <= 40 then
			local event = events[arg]
			if
				not event
				or (cmd == "Accept" and active)
				or not Rules.reply(event, uid, cmd == "Accept", now)
			then
				return "Expired"
			end
			if cmd == "Accept" then
				membership[uid] = event.id
				if event.kind == "Housewarming" and homeOwner(p) ~= event.host then
					local function allowed()
						return p.Parent == Players
							and events[arg] == event
							and event.guests[uid] == true
							and os.time() < event.ends
					end
					local ok = enter(p, event.host, true, allowed)
					if not ok or not allowed() then
						Rules.remove(event, uid)
						if membership[uid] == event.id then
							membership[uid] = nil
						end
						changed(event)
						return "Travel"
					end
				end
				waypoint(p, event)
			end
			changed(event)
			return if cmd == "Accept" then "Joined" else "Declined"
		elseif cmd == "Leave" and active then
			if active.host == uid then
				finish(active)
			else
				Rules.remove(active, uid)
				membership[uid] = nil
				waypoint(p, nil)
				changed(active)
			end
			return "Closed"
		elseif cmd == "Cheer" and active and now - (lastCheer[p] or 0) >= 6 then
			local character = p.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart")
			if
				not hrp
				or not hrp:IsA("BasePart")
				or (hrp.Position - active.at.Position).Magnitude > 20
			then
				return "Closer"
			end
			local emitter = active.decor:FindFirstChild("EventMusic")
			if not emitter or now - (active.lastSong or 0) < 6 then
				return "Wait"
			end
			active.lastSong, lastCheer[p] = now, now
			for _, peer in Players:GetPlayers() do
				local rp = peer.Character and peer.Character:FindFirstChild("HumanoidRootPart")
				if
					rp
					and rp:IsA("BasePart")
					and (rp.Position - active.at.Position).Magnitude < 45
				then
					notice:FireClient(peer, "Music", emitter)
				end
			end
			return "Cheered"
		end
		return "Unavailable"
	end
	action.OnServerInvoke = function(p: Player, cmd: any, arg: any)
		if typeof(cmd) ~= "string" or #cmd > 12 or not profiles:get(p.UserId) then
			return nil
		end
		if working[p] or os.clock() - (last[p] or -1) < 0.16 then
			return nil
		end
		last[p] = os.clock()
		if cmd == "Read" then
			return snapshot(p)
		end
		working[p] = true
		local ok, result = pcall(execute, p, cmd, arg)
		working[p] = nil
		if not ok then
			warn("[Celebration]", result)
		end
		local view = snapshot(p)
		view.Status = if ok then result else "Unavailable"
		return view
	end
	Players.PlayerRemoving:Connect(function(p)
		local active = events[membership[p.UserId]]
		if active and active.host == p.UserId then
			finish(active)
		end
		for _, row in events do
			local present = row.guests[p.UserId] or row.invited[p.UserId]
			Rules.remove(row, p.UserId)
			if present then
				changed(row)
			end
		end
		membership[p.UserId], working[p], last[p], lastCheer[p] = nil, nil, nil, nil
		lastHosted[p], lastReceived[p] = nil, nil
	end)
	notice.Parent, action.Parent = Replicated, Replicated
end
return Service
