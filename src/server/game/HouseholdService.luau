--!strict
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local Words = require(game.ReplicatedStorage.Shared.localization.Text)
local Locale = require(game.ReplicatedStorage.Shared.localization.LocaleRules)
local function broadcastName(name: string, author: number): string?
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(name, author, Enum.TextFilterContext.PublicChat)
			:GetNonChatStringForBroadcastAsync()
	end)
	return if ok
			and type(filtered) == "string"
			and not filtered:match("^%s*$")
			and not filtered:find("#", 1, true)
		then filtered
		else nil
end
local Rules = require(script.Parent.HouseholdRules)
local Prices = require(script.Parent.EconomyConfig).Homes
local Family = require(script.Parent.FamilyRegistry)
local World = require(script.Parent.HouseholdWorld)
local Estates = require(script.Parent.HouseEstateWorld)
local PlotRegistry = require(script.Parent.HousePlotRegistry)
local Service = {}
function Service.start(
	city: any,
	profiles: any,
	adapter: any,
	sessions: any,
	publish: (Player) -> ()
)
	local remote = Instance.new("RemoteEvent")
	remote.Name = "HouseholdRemote"
	local families = Family.new(profiles, adapter)
	local tokens, working, last, alerts, known = {}, {}, {}, {}, {}
	local function send(p: Player, mode: string, payload: any)
		if p.Parent == Players then
			remote:FireClient(p, mode, payload)
		end
	end
	local function familyFor(p: Player): any
		local d = profiles:get(p.UserId)
		local f = d and d.Household.Family
		if not f or f.Phase ~= "Active" then
			return nil
		end
		local cached = known[f.Id]
		if not cached or os.clock() - cached.at > 12 then
			local rec = families.get(f.Id)
			if not rec then
				return nil
			end
			rec = table.clone(rec)
			if not rec.Preset then
				local safe = broadcastName(rec.Name, rec.Founder)
				rec.Name = safe or Words.source("PX.Family.Title")
			end
			known[f.Id] = { at = os.clock(), data = rec }
			cached = known[f.Id]
		end
		return if cached.data.Members[tostring(p.UserId)] then cached.data else nil
	end
	local function repaint(p: Player)
		local f = familyFor(p)
		p:SetAttribute("FamilyName", if f then f.Name else nil)
		p:SetAttribute("FamilyColor", if f then Color3.fromHex(Rules.Colours[f.Colour]) else nil)
	end
	local function canTravel(p: Player): boolean
		local s = sessions[p]
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		return s ~= nil
			and h ~= nil
			and h.Health > 0
			and h.SeatPart == nil
			and p:GetAttribute("RoadDetained") ~= true
			and not (
				s.exam
				or s.order
				or s.factoryTask
				or s.occupation
				or s.transportWork
				or s.taxiShift
				or s.timedRide
				or s.testDrive
				or p:GetAttribute("TransitRideId")
			)
	end
	local world, estates, plotRegistry
	local function snapshot(p: Player, page: string)
		local d = profiles:get(p.UserId)
		if not d then
			return
		end
		local h = d.Household.Home
		local f = familyFor(p)
		local building = world.building(p)
		local here = world.owner(p)
		local rows = {}
		for _, other in Players:GetPlayers() do
			local prof = profiles:get(other.UserId)
			local oh = prof and prof.Household.Home
			table.insert(rows, {
				Id = other.UserId,
				Name = other.DisplayName,
				Neighbour = oh
						and building ~= nil
						and oh.Building == building
						and (not oh.PlotId or estates.atDoor(p, other.UserId))
						and Rules.active(oh, os.time())
					or false,
				Family = f and f.Members[tostring(other.UserId)] == true or false,
			})
		end
		local members = {}
		if f then
			for id in f.Members do
				local uid = tonumber(id)
				local player = uid and Players:GetPlayerByUserId(uid)
				table.insert(members, {
					Id = uid,
					Name = if player
						then player.DisplayName
						else (f.Labels and f.Labels[id] or tostring(id)),
					Online = player ~= nil,
				})
			end
		end
		local pending = {}
		for id, t in tokens[p] or {} do
			if os.clock() <= t.expires and t.from.Parent == Players then
				table.insert(
					pending,
					{ Token = id, From = t.from.DisplayName, Id = t.from.UserId, Kind = t.kind }
				)
			else
				tokens[p][id] = nil
			end
		end
		send(p, "View", {
			Page = page,
			Balance = d.Balance,
			Home = h,
			GardenPrices = Rules.Garden,
			AtGarden = estates.nearGarden(p),
			CurrentPlot = estates.streetNumber(p.UserId),
			Here = here,
			Building = building,
			Prices = Prices,
			Furniture = Rules.Contents,
			Radius = Rules.Radius[h.Tier],
			Family = if f then { Name = f.Name, Colour = f.Colour, Members = members } else nil,
			People = rows,
			Invites = pending,
			Colours = Rules.Colours,
		})
	end
	world = World.new(city, function(p)
		snapshot(p, "Neighbours")
	end, function(p)
		snapshot(p, "Build")
	end, canTravel)
	estates = Estates.new(city, function(p)
		snapshot(p, "Neighbours")
	end, function(p)
		snapshot(p, "Garden")
	end)
	world.estates = estates
	plotRegistry = PlotRegistry.new(profiles, estates.sites, Prices)
	local timers = {}
	local function syncHome(p: Player, home: any)
		world.sync(p.UserId, home)
		estates.sync(p, home)
		local pg = p:FindFirstChildOfClass("PlayerGui")
		if pg then
			pg:SetAttribute(
				"OwnedHomePosition",
				if Rules.active(home, os.time())
					then estates.currentAddress(p.UserId, home)
					else nil
			)
		end
		local expiry = if home.Tenure == "Rented" and home.Expires > os.time()
			then home.Expires
			else nil
		local old = timers[p]
		if old and old.at ~= expiry then
			task.cancel(old.thread)
			timers[p] = nil
		end
		if expiry and not timers[p] then
			timers[p] = {
				at = expiry,
				thread = task.delay(math.max(1, expiry - os.time() + 1), function()
					timers[p] = nil
					local d = profiles:get(p.UserId)
					if d and p.Parent == Players then
						syncHome(p, d.Household.Home)
					end
				end),
			}
		end
	end
	local housewarming = require(script.Parent.HomeAnnouncements).new(send)

	local function invitation(p: Player, to: Player, kind: string): boolean
		local uid = to.UserId
		local memory = alerts[p] or {}
		alerts[p] = memory
		local tag = kind .. uid
		if os.clock() - (memory[tag] or -1e5) < 6 then
			return false
		end
		memory[tag] = os.clock()
		tokens[to] = tokens[to] or {}
		local count = 0
		for id, t in tokens[to] do
			if t.expires < os.clock() or (t.kind == kind and t.from == p) then
				tokens[to][id] = nil
			else
				count += 1
			end
		end
		if count >= 12 then
			return false
		end
		local id = Http:GenerateGUID(false)
		local d = profiles:get(p.UserId)
		tokens[to][id] = {
			kind = kind,
			from = p,
			expires = os.clock() + 90,
			family = d and d.Household.Family and d.Household.Family.Id,
		}
		send(to, "Invitation", { Token = id, Kind = kind, From = p.DisplayName, Id = p.UserId })
		return true
	end
	local function clearFamily(p: Player, id: string?)
		if id then
			known[id] = nil
		end
		for _, other in Players:GetPlayers() do
			local d = profiles:get(other.UserId)
			local f = d and d.Household.Family
			if other == p or (f and f.Id == id) then
				repaint(other)
				send(other, "Refresh", nil)
			end
		end
	end
	local function homeOf(p: Player, owner: number): (any, boolean)
		local f = familyFor(p)
		local kin = f and f.Members[tostring(owner)] == true or false
		local online = Players:GetPlayerByUserId(owner)
		local d = if online then profiles:get(owner) else nil
		if not d and kin then
			local ok, raw = pcall(adapter.get, adapter, "Player_" .. owner)
			if ok then
				d = raw
			end
		end
		local h = d and d.Household and d.Household.Home
		if not h or not Rules.active(h, os.time()) then
			return nil, false
		end
		return h, kin
	end
	local function enter(
		p: Player,
		uid: number,
		invited: boolean,
		permit: (() -> boolean)?
	): (boolean, string)
		local home, kin = homeOf(p, uid)
		if not home then
			return false, "NoHome"
		end
		if
			not invited
			and (world.building(p) ~= home.Building or (home.PlotId and not estates.atDoor(p, uid)))
		then
			return false, "Lobby"
		end
		local friend = false
		if uid ~= p.UserId and not kin and not invited and home.Access == "Friends" then
			local ok, isFriend = pcall(p.IsFriendsWith, p, uid)
			friend = ok and isFriend
		end
		local function stillAllowed(): boolean
			if permit and not permit() then
				return false
			end
			local current, family = homeOf(p, uid)
			return current
					and current.Revision == home.Revision
					and Rules.admitted(current.Access, p.UserId == uid, family, friend, invited)
				or false
		end
		if not stillAllowed() then
			return false, "Locked"
		end
		local ok, why, view = world.enter(p, uid, home, stillAllowed)
		if ok then
			send(p, "EnteredRoom", view)
		end
		if ok and uid ~= p.UserId and city.homeVisit then
			local host = Players:GetPlayerByUserId(uid)
			if host then
				city.homeVisit(host, p)
			end
		end
		return ok, why
	end
	if city.manual then
		require(script.Parent.CelebrationService).start(profiles, world.owner, enter)
	end
	local function execute(p: Player, act: string, a: any): (boolean, string, string?)
		local d = profiles:get(p.UserId)
		if not d then
			return false, "Retry"
		end
		local uid = p.UserId
		if d.Household.PlotIntent then
			local ok, reason = plotRegistry.recover(uid)
			if not ok then
				return false, reason
			end
			d = profiles:get(uid)
			syncHome(p, d.Household.Home)
			publish(p)
			if reason == "Housewarming" then
				housewarming(p)
			end
		end
		local pending = d.Household.Family
		if pending and pending.Phase ~= "Active" then
			local recovered = families.recover(uid)
			if not recovered then
				return false, "Retry"
			end
			clearFamily(p, pending.Id)
			d = profiles:get(uid)
			if not d then
				return false, "Retry"
			end
		end
		if act == "View" then
			if a.Page == "Garden" and estates.nearGarden(p) then
				return true, "", "Garden"
			end
			return true,
				"",
				if table.find({ "Home", "Family", "Neighbours", "Build" }, a.Page)
					then a.Page
					else "Home"
		end
		if
			act == "Buy"
			or act == "Rent"
			or act == "Finish"
			or act == "Place"
			or act == "Move"
			or act == "Remove"
			or act == "Access"
			or act == "GardenPlace"
			or act == "GardenRemove"
		then
			local building = world.building(p)
			if (act == "GardenPlace" or act == "GardenRemove") and not estates.nearGarden(p) then
				return false, "AtGarden"
			end
			if
				(act == "Place" or act == "Move" or act == "Remove" or act == "Finish")
				and world.owner(p) ~= uid
			then
				return false, "Inside"
			end
			if (act == "Buy" or act == "Rent") and (not building or world.owner(p)) then
				return false, "Lobby"
			end
			if
				(act == "Buy" or act == "Rent")
				and d.Household.Home.Tier ~= a.Tier
				and world.inUse(uid)
			then
				return false, "Occupied"
			end
			local at = os.time()
			if not Rules.guid(a.RequestId) then
				return false, "Unavailable"
			end
			local before = d.Balance
			local ok, why
			if (act == "Buy" or act == "Rent") and a.Tier == "House" then
				ok, why = plotRegistry.begin(uid, a.RequestId, act, a.Revision, at)
			else
				if (act == "Buy" or act == "Rent") and building then
					building = world.apartment(a.Tier, building)
				end
				ok, why = profiles:apply(uid, "home:" .. a.RequestId, function(profile)
					return Rules.edit(profile, act, a, Prices, at, building)
				end)
			end
			if ok then
				local saved = profiles:get(uid)
				syncHome(p, saved.Household.Home)
				if why == "Housewarming" then
					housewarming(p)
				end
				if saved.Balance ~= before then
					publish(p)
				end
			end
			return ok,
				why,
				if act == "Place"
						or act == "Move"
						or act == "Remove"
						or act == "Finish"
					then "Build"
					elseif act == "GardenPlace" or act == "GardenRemove" then "Garden"
					else "Home"
		elseif act == "Enter" then
			local target = a.Id or uid
			if type(target) ~= "number" or target % 1 ~= 0 then
				return false, "Unavailable"
			end
			local ok, why = enter(p, target, false)
			return ok, why, if ok then "Closed" else nil
		elseif act == "Exit" then
			return world.exit(p), "Exited", "Closed"
		elseif act == "Create" then
			local preset = table.find(Rules.Presets, a.Preset) and a.Preset or nil
			local name = a.Name
			if preset then
				name = if Locale.select(d.Language, p.LocaleId) == "ru"
					then Words.source("PX.Family." .. preset)
					else preset
			else
				if
					type(name) ~= "string"
					or #name > 96
					or not utf8.len(name)
					or utf8.len(name) < 2
					or utf8.len(name) > 24
					or name:find("[%c<>]")
				then
					return false, "BadName"
				end
				local clean = broadcastName(name, uid)
				if not clean then
					return false, "BadName"
				end
				name = clean
			end
			if type(a.Colour) ~= "number" or a.Colour % 1 ~= 0 or not Rules.Colours[a.Colour] then
				return false, "Unavailable"
			end
			local id = Http:GenerateGUID(false)
			local ok, why = families.start(uid, {
				Id = id,
				Phase = "Create",
				Token = id,
				Label = p.DisplayName,
				Name = name,
				Colour = a.Colour,
				Preset = preset,
			})
			clearFamily(p, id)
			return ok, why, "Family"
		elseif act == "Leave" then
			local f = d.Household.Family
			if not f then
				return false, "Unavailable"
			end
			local ok, why = families.start(
				uid,
				{ Id = f.Id, Phase = "Leave", Token = Http:GenerateGUID(false) }
			)
			clearFamily(p, f.Id)
			return ok, why, "Family"
		elseif act == "Ring" or act == "InviteHome" or act == "InviteFamily" then
			if type(a.Id) ~= "number" or a.Id % 1 ~= 0 or a.Id == uid then
				return false, "Unavailable"
			end
			local target = Players:GetPlayerByUserId(a.Id)
			if not target then
				return false, "Unavailable"
			end
			if act == "InviteHome" and not Rules.active(d.Household.Home, os.time()) then
				return false, "NoHome"
			end
			if act == "Ring" then
				local h = homeOf(p, a.Id)
				if not h or h.Building ~= world.building(p) or world.owner(p) then
					return false, "Lobby"
				end
			end
			if act == "InviteFamily" and not familyFor(p) then
				return false, "Unavailable"
			end
			return invitation(p, target, act), "Sent"
		elseif act == "Accept" or act == "Decline" then
			if type(a.Token) ~= "string" then
				return false, "Unavailable"
			end
			local bucket = tokens[p]
			local t = bucket and bucket[a.Token]
			if not t or t.expires < os.clock() or t.from.Parent ~= Players then
				return false, "Expired"
			end
			bucket[a.Token] = nil
			if act == "Decline" then
				return true, "Saved"
			end
			if t.kind == "Ring" then
				if not Rules.active(d.Household.Home, os.time()) then
					return false, "NoHome"
				end
				return invitation(p, t.from, "InviteHome"), "Sent"
			elseif t.kind == "InviteFamily" then
				local giver = profiles:get(t.from.UserId)
				local f = giver and giver.Household.Family
				if not f or f.Id ~= t.family or f.Phase ~= "Active" then
					return false, "Expired"
				end
				local ok, why = families.start(uid, {
					Id = f.Id,
					Phase = "Join",
					Token = a.Token,
					Label = p.DisplayName,
					Sponsor = t.from.UserId,
				})
				clearFamily(p, f.Id)
				return ok, why, "Family"
			end
			local ok, why = enter(p, t.from.UserId, true)
			return ok, why, if ok then "Closed" else nil
		end
		return false, "Unavailable"
	end
	remote.OnServerEvent:Connect(function(p, act, a)
		if
			type(act) ~= "string"
			or #act > 24
			or type(a) ~= "table"
			or working[p]
			or os.clock() - (last[p] or -10) < 0.14
		then
			return
		end
		working[p] = true
		last[p] = os.clock()
		local safe, ok, why, page = pcall(execute, p, act, a)
		working[p] = nil
		if not safe then
			warn("[Household]", ok)
			send(p, "Result", "Retry")
			return
		end
		if why == "Replayed" then
			why = "Saved"
		end
		if why ~= "" then
			send(
				p,
				"Result",
				if ok
					then why
					else (if why == "Sent" or why == "Exited" then "Unavailable" else why)
			)
		end
		if page == "Closed" then
			send(p, "Close", nil)
		elseif page then
			snapshot(p, page)
		end
	end)
	remote.Parent = game.ReplicatedStorage
	local function joined(p: Player)
		task.spawn(function()
			for _ = 1, 100 do
				if p.Parent ~= Players then
					return
				end
				if profiles:get(p.UserId) then
					local ok = families.recover(p.UserId)
					if ok then
						local uid = p.UserId
						local d = profiles:get(uid)
						if d.Household.PlotIntent then
							local recovered, reason = plotRegistry.recover(uid)
							if not recovered then
								task.wait(0.5)
								continue
							end
							if reason == "Housewarming" then
								housewarming(p)
							end
							publish(p)
						elseif
							d.Household.Home.Tier == "House"
							and not d.Household.Home.PlotId
							and Rules.active(d.Household.Home, os.time())
						then
							-- A legacy mansion keeps its original lobby until a surveyed driveway becomes available.
							plotRegistry.begin(
								uid,
								Http:GenerateGUID(false),
								"Recover",
								d.Household.Home.Revision,
								os.time()
							)
						end
						local current = profiles:get(uid)
						if current and p.Parent == Players then
							syncHome(p, current.Household.Home)
							repaint(p)
						end
						return
					end
				end
				task.wait(0.5)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(p)
		estates.release(p.UserId)
		if timers[p] then
			task.cancel(timers[p].thread)
			timers[p] = nil
		end
		tokens[p] = nil
		working[p] = nil
		last[p] = nil
		alerts[p] = nil
		for _, bucket in tokens do
			for id, t in bucket do
				if t.from == p then
					bucket[id] = nil
				end
			end
		end
	end)
end
return Service
