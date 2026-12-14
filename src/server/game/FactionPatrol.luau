--!strict
local Players = game:GetService("Players")
local Keys = require(game.ReplicatedStorage.Shared.localization.RoadOrderText)
local Rules = require(script.Parent.FactionRules)
local World = require(script.Parent.FactionWorld)
local Patrol = {}
function Patrol.new(ctx: any): any
	local api = {}
	local cases, stops = {}, {}
	local asphalt = {}
	local city = workspace:FindFirstChild("City")
	local roads = city and city:FindFirstChild("Roads")
	if roads then
		local v3 = roads:FindFirstChild("CityV3")
		local pavement = v3 and v3:FindFirstChild("Asphalt")
		if pavement then
			table.insert(asphalt, pavement)
		end
		for _, p in roads:GetDescendants() do
			if
				p:IsA("BasePart")
				and (p.Name:match("^Asphalt") or p.Name == "BridgeDeck")
				and (not pavement or not p:IsDescendantOf(pavement))
			then
				table.insert(asphalt, p)
			end
		end
	end
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances = Enum.RaycastFilterType.Include, asphalt
	local function road(body: BasePart): boolean
		local hit = workspace:Raycast(body.Position + Vector3.yAxis, Vector3.new(0, -10, 0), ray)
		return hit ~= nil and hit.Normal.Y > 0.5
	end
	local function notice(p: Player, kind: string)
		local event = game.ReplicatedStorage:FindFirstChild("RoadOrderNotice")
		if p.Parent and event and event:IsA("RemoteEvent") then
			event:FireClient(p, kind, { key = Keys[kind] })
		end
	end
	function api.near(position: Vector3): boolean
		for p, role in ctx.duty do
			local r = World.root(p)
			if role == "DPS" and r and (r.Position - position).Magnitude <= 115 then
				return true
			end
		end
		return false
	end
	local function situation(officer: Player, target: Player): any
		local r = World.root(officer)
		local model, body = World.driver(target)
		local d = ctx.data(target)
		if not r or not body or not d or target == officer or ctx.duty[officer] ~= "DPS" then
			return nil
		end
		local distance = (r.Position - body.Position).Magnitude
		if
			distance > 115 or not Rules.canStop(d.Faction, os.time(), true, road(body), distance)
		then
			return nil
		end
		return {
			model = model,
			body = body,
			distance = distance,
			still = body.AssemblyLinearVelocity.Magnitude < 8,
		}
	end
	local function clear(p: Player)
		if stops[p] then
			stops[p] = nil
			notice(p, "Clear")
		end
	end
	function api.offer(p: Player, row: any, settle: any): boolean
		local r = World.root(p)
		local d = ctx.data(p)
		if
			not r
			or not d
			or Rules.protected(d.Faction, os.time())
			or cases[p]
			or not api.near(r.Position)
		then
			return false
		end
		local model = World.driver(p)
		local case = { row = row, settle = settle, model = model }
		cases[p] = case
		for officer, role in ctx.duty do
			local nearby = World.root(officer)
			if role == "DPS" and nearby and (nearby.Position - r.Position).Magnitude <= 115 then
				ctx.notify(officer, "Evidence")
			end
		end
		task.delay(85, function()
			if cases[p] == case then
				cases[p] = nil
				settle(nil)
			end
		end)
		return true
	end
	function api.options(officer: Player): any
		local rows = {}
		for _, target in Players:GetPlayers() do
			local s = situation(officer, target)
			if not s then
				continue
			end
			local stop = stops[target]
			if stop and stop.officer ~= officer then
				continue
			end
			local case = cases[target]
			table.insert(rows, {
				Who = target.UserId,
				Name = target.DisplayName,
				Stopped = stop ~= nil,
				Checked = stop and stop.checked == true,
				Still = s.still and s.distance <= 28,
				Violation = case and case.model == s.model and case.row.Reason,
				Docs = stop and stop.docs,
			})
		end
		return rows
	end
	function api.act(officer: Player, action: string, target: Player): string
		local s = situation(officer, target)
		local stop = stops[target]
		if not s then
			return "NoDriver"
		end
		if action == "Stop" then
			if stop or ctx.cool(officer, "stop" .. target.UserId, 70) then
				return "Wait"
			end
			local id = ctx.guid()
			stops[target] = { id = id, officer = officer, model = s.model }
			notice(target, "Stop")
			ctx.contact(officer, target, id, "Stopped")
			task.delay(65, function()
				if stops[target] and stops[target].id == id then
					clear(target)
				end
			end)
			return "Stopped"
		end
		if not stop or stop.officer ~= officer or stop.model ~= s.model then
			return "NoStop"
		end
		if action == "Release" then
			clear(target)
			return "Cleared"
		end
		if not s.still or s.distance > 28 then
			return "ParkFirst"
		end
		if action == "Inspect" then
			if not stop.checked then
				local d = ctx.data(target)
				stop.checked = true
				stop.docs = {
					Passport = d.Civic.Passport == true,
					Licence = d.LicenseB and d.RoadOrder.SuspendedUntil <= os.time(),
				}
				ctx.contact(officer, target, stop.id .. ":docs", "Inspected")
				ctx.notify(target, "Inspected")
				-- Pay a single document check per pair every ten minutes, irrespective of fine.
				ctx.pay(
					officer,
					target,
					"check:" .. target.UserId .. ":" .. math.floor(os.time() / 600),
					"DPS"
				)
			end
			return "Inspected"
		end
		if not stop.checked then
			return "InspectFirst"
		end
		local case = cases[target]
		if not case or case.model ~= s.model then
			-- Only a forged/obsolete Fine intent can submit without an offered violation.
			if not case and not stop.wasIssued then
				ctx.strike(officer, target, stop.id .. ":falsefine")
			end
			return "NoEvidence"
		end
		if case.busy then
			return "Wait"
		end
		case.busy = true
		local function gate(d: any): (boolean, string)
			local live = situation(officer, target)
			if not live or not (stops[target] == stop and live.model == case.model) then
				return false, "NoDriver"
			end
			return Rules.fine(d.Faction, os.time(), case.row, live.still, true, true, live.distance)
		end
		local ok, msg = case.settle(gate)
		case.busy = false
		if ok then
			stop.wasIssued = true
			cases[target] = nil
			ctx.contact(officer, target, case.row.Id .. ":issued", "Fine")
			clear(target)
			return "Issued"
		end
		return if msg == "FineLimit" then msg else "CannotFine"
	end
	function api.leave(p: Player)
		clear(p)
		for target, stop in stops do
			if stop.officer == p then
				clear(target)
			end
		end
		local case = cases[p]
		if case and not case.busy then
			cases[p] = nil
			case.settle(nil)
		end
	end
	return api
end
return Patrol
