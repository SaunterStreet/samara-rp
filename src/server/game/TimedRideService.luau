--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local Text = require(Replicated.Shared.localization.Text)
local Rules = require(script.Parent.TimedRideRules)
local Sanctions = require(script.Parent.RoadOrderRules)
local Fares = require(script.Parent.EconomyConfig).TimedRide
local Shuttle = require(script.Parent.WelcomeShuttle)
local Service = {}

function Service.new(city: any, profiles: any, sessions: any): any
	local api = { timed = true }
	local remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = "TimedRide", Replicated
	local lines = city.registry and city.registry.Transit.Lines or {}
	local stops, diagram, pending = {}, {}, {}
	for id, line in lines do
		local list = {}
		for _, stop in line.Stops do
			if not stops[stop.Id] then
				stops[stop.Id] = { p = Vector3.new(table.unpack(stop.Position)), name = stop.Name }
			end
			table.insert(list, { Id = stop.Id, Name = Text.pack(stop.Name) })
		end
		table.insert(diagram, {
			Id = id,
			Kind = line.Kind,
			Number = line.Number,
			Color = line.Color,
			From = Text.pack(line.From),
			To = Text.pack(line.To),
			Points = line.Points,
			Stops = list,
		})
	end
	table.sort(diagram, function(a, b)
		return a.Id < b.Id
	end)
	local welcomeOrigin = city.civicScene and city.civicScene.Platform
	local waterfront = stops["R_753_-1097"]
	local tours = {}
	local quayPosition, quayDirection, bridgeDeck
	if waterfront then
		local town = workspace:FindFirstChild("City")
		quayPosition, quayDirection, bridgeDeck =
			Shuttle.waterfront(town and town:FindFirstChild("Roads"), waterfront.p)
	end
	if welcomeOrigin and waterfront then
		local graph = city.registry.RoadGraph
		tours[1] = Shuttle.path(graph, welcomeOrigin, quayPosition, bridgeDeck)
		tours[2] = Shuttle.path(graph, quayPosition, welcomeOrigin, bridgeDeck)
	end
	if tours[1] and tours[2] then
		remote:SetAttribute("WelcomeOrigin", welcomeOrigin)
		remote:SetAttribute("WelcomeQuay", quayPosition)
		remote:SetAttribute("WelcomeWaterDirection", quayDirection)
	end
	local publicPlan = Instance.new("StringValue")
	publicPlan.Name, publicPlan.Value, publicPlan.Parent =
		"Diagram", Http:JSONEncode(diagram), remote
	local function root(player: Player): BasePart?
		local char = player.Character
		local r = char and char:FindFirstChild("HumanoidRootPart")
		local h = char and char:FindFirstChildOfClass("Humanoid")
		return if r and r:IsA("BasePart") and h and h.Health > 0 and not h.SeatPart then r else nil
	end
	local function eligible(player: Player, s: any, data: any, origin: Vector3): boolean
		local body = root(player)
		return body ~= nil
			and data ~= nil
			and Rules.available(
				s,
				Sanctions.travelBlocked(data, os.time()),
				(body.Position - origin).Magnitude,
				false,
				player:GetAttribute("InteriorId") ~= nil
			)
	end
	local function live(id: string, originId: string): any
		local best
		for driver, s in sessions do
			local work = s.transportWork and s.transportWork.current
			if
				work
				and work.lineId == id
				and not work.cancelled
				and not s.transportWork.cancelPending
			then
				local distance, seconds = Rules.approach(work, originId)
				if distance and seconds and (not best or seconds < best.Seconds) then
					best = {
						Driver = driver.DisplayName,
						NextStop = Text.pack(work.stops[work.stop].Title),
						Distance = distance,
						Seconds = seconds,
					}
				end
			end
		end
		return best
	end
	local function finish(player: Player, outcome: string, detail: any?)
		local row = pending[player]
		if not row then
			return
		end
		pending[player] = nil
		row.session.timedRide = nil
		if row.kind == "Taxi" then
			row.session.taxiFallback = nil
		end
		if player.Parent then
			remote:FireClient(player, outcome, detail)
		end
	end
	local function start(
		player: Player,
		s: any,
		id: string,
		kind: string,
		origin: Vector3,
		target: Vector3,
		name: string,
		fare: number,
		lineId: string?,
		originId: string?,
		welcomeLeg: number?
	)
		if
			pending[player]
			or (not welcomeLeg and (s.rideCooldown or 0) > os.clock())
			or not eligible(player, s, profiles:get(player.UserId), origin)
			or target.Y < -80
		then
			return false
		end
		local due = workspace:GetServerTimeNow() + (if welcomeLeg then 0 else Fares.WaitSeconds)
		local row = {
			id = id,
			kind = kind,
			origin = origin,
			target = target,
			session = s,
			character = player.Character,
			fare = fare,
			line = lineId,
			originId = originId,
			welcomeLeg = welcomeLeg,
			due = due,
			name = name,
		}
		pending[player], s.timedRide = row, row
		if kind == "Taxi" then
			s.taxiFallback = row
		end
		remote:FireClient(
			player,
			if welcomeLeg then "TourBoarding" else "Waiting",
			{ Kind = kind, Due = due, Fare = fare, Name = Text.pack(name) }
		)
		return true
	end
	function api.start(player: Player, s: any, req: any, _config: any): boolean
		return start(
			player,
			s,
			req.id,
			"Taxi",
			req.pickup,
			req.destination.Position,
			req.destination.Title,
			Fares.Taxi,
			nil,
			nil
		)
	end
	function api.handle(player: Player, _s: any, action: string, _payload: any): string?
		if action == "TaxiCancel" and pending[player] and pending[player].kind == "Taxi" then
			if not pending[player].charging then
				finish(player, "Cancelled")
			end
			return "Opened"
		end
		return nil
	end
	function api.snapshot(s: any): any
		local row = s.taxiFallback
		if not row or row ~= s.timedRide then
			return nil
		end
		return {
			Id = row.id,
			Kind = "Taxi",
			State = "CityWaiting",
			Destination = row.name,
			Fare = row.fare,
			Target = row.target,
			Index = 0,
			Count = 1,
		}
	end
	function api.cleanup(player: Player)
		local row = pending[player]
		if row then
			if row.stopTour then
				row.stopTour()
			end
			-- An outstanding paid ticket stays in the profile for the next server.
			pending[player], row.session.timedRide, row.session.taxiFallback = nil, nil, nil
		end
	end
	function api.recover(player: Player, s: any, data: any)
		local id, receipt = Rules.arrival(data)
		if not id then
			return
		end
		local target = receipt.Target
		local row = {
			id = id,
			session = s,
			target = Vector3.new(target.X, target.Y, target.Z),
			name = target.Name,
			kind = receipt.Kind,
			fare = receipt.Amount,
			charging = true,
			purchased = true,
			due = workspace:GetServerTimeNow(),
		}
		pending[player], s.timedRide = row, row
		if row.kind == "Taxi" then
			s.taxiFallback = row
		end
	end
	local function open(player: Player, origin: string?)
		local s = sessions[player]
		if not s then
			return
		end
		if pending[player] then
			local row = pending[player]
			remote:FireClient(
				player,
				"Waiting",
				{ Kind = row.kind, Due = row.due, Fare = row.fare, Name = Text.pack(row.name) }
			)
		else
			remote:FireClient(player, "Lines", { Origin = origin, Fare = Fares.Transit })
		end
	end
	for id, stop in stops do
		local anchor = Instance.new("Part")
		anchor.Name = "Wait_" .. id
		anchor.Size, anchor.Position, anchor.Transparency =
			Vector3.one, stop.p + Vector3.new(0, 1.8, 0), 1
		anchor.Anchored, anchor.CanCollide, anchor.CanTouch, anchor.CanQuery =
			true, false, false, false
		anchor.Parent = city.model
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"WaitForTransit",
			require(Replicated.Shared.localization.Text).source("Text.0ba4dbec6717"),
			stop.name
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Parent = 12, false, anchor
		prompt.Triggered:Connect(function(player)
			local body = root(player)
			if body and (body.Position - stop.p).Magnitude <= 15 then
				open(player, id)
			end
		end)
	end
	remote.OnServerEvent:Connect(function(player, action, lineId, origin, dest)
		local s = sessions[player]
		if not s or (s.lastRideAction or 0) > os.clock() then
			return
		end
		s.lastRideAction = os.clock() + 0.25
		if action == "WelcomeRide" then
			local data = profiles:get(player.UserId)
			if
				not data
				or not welcomeOrigin
				or not waterfront
				or pending[player]
				or s.taxiRequestId
			then
				return
			end
			local leg = (data.Immersion.WelcomeRideStage or 0) + 1
			if not tours[leg] or (leg == 1 and data.Civic.Passport) then
				return
			end
			local departure = if leg == 1 then welcomeOrigin else quayPosition
			local target = if leg == 1 then quayPosition else welcomeOrigin
			local name = Text.source(if leg == 1 then "PX.Waterfront" else "PX.StationSquare")
			start(
				player,
				s,
				(if leg == 1 then "welcome-out-" else "welcome-back-")
					.. Http:GenerateGUID(false):sub(1, 24),
				"Bus",
				departure,
				target,
				name,
				0,
				nil,
				nil,
				leg
			)
			return
		end
		if action == "Map" then
			open(player, nil)
			return
		end
		if action == "Cancel" then
			if pending[player] and not pending[player].charging then
				finish(player, "Cancelled")
			end
			return
		end
		if
			(action ~= "Book" and action ~= "Status")
			or type(lineId) ~= "string"
			or type(origin) ~= "string"
			or type(dest) ~= "string"
			or s.taxiRequestId
			or pending[player]
		then
			return
		end
		local line = lines[lineId]
		local target = Rules.destination(line, origin, dest)
		local data = profiles:get(player.UserId)
		if not target or not eligible(player, s, data, stops[origin].p) then
			remote:FireClient(player, "Unavailable")
			return
		end
		local vehicle = live(lineId, origin)
		if vehicle then
			remote:FireClient(player, if action == "Status" then "LiveUpdate" else "Live", vehicle)
			return
		end
		if data.Balance < Fares.Transit then
			remote:FireClient(player, "NoFunds")
			return
		end
		if
			not start(
				player,
				s,
				Http:GenerateGUID(false),
				line.Kind,
				stops[origin].p,
				stops[dest].p,
				target.Name,
				Fares.Transit,
				lineId,
				origin
			)
		then
			remote:FireClient(player, "Unavailable")
		end
	end)
	-- The receipt is already paid. Retry only physical delivery and its acknowledgement,
	-- never the debit. A busy acknowledgement must not move the same rider again.
	local function deliver(player: Player, s: any, row: any)
		if row.stopTour or row.delivering or os.clock() < (row.retryAt or 0) then
			return
		end
		local function current(): boolean
			return pending[player] == row and sessions[player] == s and player.Parent ~= nil
		end
		local function ready(): boolean
			local data = profiles:get(player.UserId)
			return data ~= nil
				and root(player) ~= nil
				and Rules.available(
					s,
					Sanctions.travelBlocked(data, os.time()),
					0,
					false,
					player:GetAttribute("InteriorId") ~= nil
				)
		end
		row.retryAt = os.clock() + 1
		if not row.moved and not ready() then
			return
		end
		row.delivering = true
		task.spawn(function()
			if not row.moved then
				local char = player.Character
				if workspace.StreamingEnabled and char ~= row.streamedCharacter then
					pcall(function()
						player:RequestStreamAroundAsync(row.target, 4)
					end)
				end
				if not current() or player.Character ~= char or not char or not ready() then
					row.delivering = false
					return
				end
				local position = row.target + Vector3.yAxis * 3.25
				local direction = if row.welcomeLeg == 1 then quayDirection else Vector3.zAxis
				char:PivotTo(
					if row.welcomeLeg
						then CFrame.lookAt(position, position + direction)
						else CFrame.new(position)
				)
				row.moved = true
				s.rideCooldown = os.clock() + Fares.Cooldown
				if row.welcomeLeg then
					remote:FireClient(
						player,
						"TourArrived",
						{ Leg = row.welcomeLeg, Position = position, Direction = direction }
					)
				else
					remote:FireClient(player, "Arrived", Text.pack(row.name))
				end
			end
			local ok = profiles:apply(player.UserId, "timed-delivered:" .. row.id, function(data)
				return Rules.acknowledge(data, row.id)
			end)
			if current() and ok then
				api.cleanup(player)
			end
			row.delivering = false
		end)
	end
	function api.tick(player: Player, s: any)
		if welcomeOrigin and waterfront then
			local d = profiles:get(player.UserId)
			local stage = if d
					and d.Immersion
					and d.Immersion.ArrivalSeen
					and (not d.Civic.Passport or d.Immersion.WelcomeRideStage == 1)
				then (d.Immersion.WelcomeRideStage or 0)
				else 2
			if player:GetAttribute("WelcomeRideStage") ~= stage then
				player:SetAttribute("WelcomeRideStage", stage)
			end
		end
		local row = pending[player]
		if not row then
			return
		end
		if row.purchased then
			deliver(player, s, row)
			return
		end
		if row.committing then
			return
		end
		local function valid(): boolean
			return sessions[player] == s
				and player.Character == row.character
				and eligible(player, s, profiles:get(player.UserId), row.origin)
		end
		local driver = row.line and live(row.line, row.originId)
		local stage = Rules.step(workspace:GetServerTimeNow(), row.due, valid(), driver ~= nil)
		if stage == "Wait" then
			return
		end
		if stage ~= "Depart" then
			finish(player, if stage == "Live" then "Live" else "Cancelled", driver)
			return
		end
		row.committing = true
		task.spawn(function()
			if not row.welcomeLeg then
				remote:FireClient(player, "Fade")
			end
			if workspace.StreamingEnabled then
				pcall(function()
					player:RequestStreamAroundAsync(row.target, 4)
				end)
			end
			task.wait(0.35)
			if pending[player] ~= row then
				return
			end
			local nearDriver = row.line and live(row.line, row.originId)
			if not valid() then
				finish(player, "Cancelled")
				return
			end
			if nearDriver then
				finish(player, "Live", nearDriver)
				return
			end
			row.charging = true
			local target = { Name = row.name, X = row.target.X, Y = row.target.Y, Z = row.target.Z }
			local ok, reason = profiles:apply(player.UserId, "timed-fare:" .. row.id, function(data)
				-- UpdateAsync may retry. A departure cancelled before a successful
				-- commit must not leave either a debit or a delivery instruction.
				if
					pending[player] ~= row
					or sessions[player] ~= s
					or not player.Parent
					or player.Character ~= row.character
					or not eligible(player, s, data, row.origin)
				then
					return false, "Cancelled"
				end
				if row.line and live(row.line, row.originId) then
					return false, "Live"
				end
				if
					row.welcomeLeg
					and (data.Immersion.WelcomeRideStage or 0) ~= row.welcomeLeg - 1
				then
					return false, "AlreadyUsed"
				end
				local purchased, why = Rules.purchase(data, row.id, row.kind, row.fare, target)
				if purchased and row.welcomeLeg then
					data.Immersion.WelcomeRideStage = row.welcomeLeg
				end
				return purchased, why
			end)
			if pending[player] ~= row then
				return
			end
			if not ok then
				if reason == "Live" then
					local vehicle = live(row.line, row.originId)
					finish(player, if vehicle then "Live" else "Cancelled", vehicle)
				else
					finish(
						player,
						if reason == "NotEnoughMoney"
							then "NoFunds"
							elseif reason == "Cancelled" then "Cancelled"
							else "Unavailable"
					)
				end
				return
			end
			row.streamedCharacter, row.purchased = row.character, true
			if row.welcomeLeg then
				row.stopTour = Shuttle.ride(
					player,
					tours[row.welcomeLeg],
					remote,
					row.welcomeLeg,
					function()
						row.stopTour = nil
						if pending[player] == row then
							deliver(player, s, row)
						end
					end
				)
			end
			deliver(player, s, row)
		end)
	end
	return api
end
return Service
