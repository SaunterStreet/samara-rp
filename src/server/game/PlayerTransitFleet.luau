--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Adapter over actual work records. It grants no driving or payment rights.
local PublicLines = require(game:GetService("ReplicatedStorage").Shared.world.TransitLineRegistry)
local Factory = require(script.Parent.Parent.vehicle.ServiceVehicleFactory)
local Fleet = {}
function Fleet.new(base: any, sessions: any, vehicles: any, lines: any?): any
	local api, records, hooks = {}, {}, {}
	local function owned(r: any): boolean
		local p = r.PlayerDriver
		local session = p and sessions[p]
		local work = session and session.transportWork
		return work ~= nil
			and work.current == r.Work
			and not work.cancelPending
			and not r.Work.cancelled
			and vehicles.get(p, r.kind) == r.Source
	end
	function api.get(id: string): any
		return records[id] or base.get(id)
	end
	function api.vehicles(): { any }
		local result = base.vehicles()
		for _, r in records do
			if owned(r) then
				table.insert(result, r)
			end
		end
		return result
	end
	function api.platformContext(r: any, id: string?, sequence: number?): any
		return if r.PlayerDriver
			then (if owned(r) then Factory.platformContext(r, id, sequence) else nil)
			else base.platformContext(r, id, sequence)
	end
	function api.platformAccess(r: any, human: Humanoid, id: string?, sequence: number?): any
		return if r.PlayerDriver
			then (if owned(r) then Factory.platformAccess(r, human, id, sequence) else nil)
			else base.platformAccess(r, human, id, sequence)
	end
	function api.canBoardPassenger(r: any, human: Humanoid, index: number?): boolean
		return if r.PlayerDriver
			then owned(r)
				and r.car.seat.Occupant ~= nil
				and r.car.seat.Occupant.Parent == r.PlayerDriver.Character
				and r.status == "Dwell"
				and api.platformAccess(r, human) ~= nil
				and r.canBoardPassenger(human, index)
			else base.canBoardPassenger(r, human, index)
	end
	function api.boardPassenger(id: string, human: Humanoid, index: number?): (boolean, string)
		local r = records[id]
		if not r then
			return base.boardPassenger(id, human, index)
		end
		if not api.canBoardPassenger(r, human, index) then
			return false, "PassengerUnavailable"
		end
		return r.boardPassenger(human, index)
	end
	function api.holdExit(r: any, access: any, id: string): boolean
		if not r.PlayerDriver then
			return base.holdExit(r, access, id)
		end
		if not api.platformContext(r, access.StopId, access.Sequence) then
			return false
		end
		r.ExitHolds = r.ExitHolds or {}
		if r.ExitHolds[id] == nil then
			r.ExitHolds[id] = os.clock() + 1
		end
		return r.ExitHolds[id] > os.clock()
	end
	function api.releaseExit(r: any, id: string)
		if not r.PlayerDriver then
			base.releaseExit(r, id)
		elseif r.ExitHolds then
			r.ExitHolds[id] = 0
		end
	end
	function api.canDepart(source: any): boolean
		local r = source.fleet
		for _, deadline in (r and r.ExitHolds) or {} do
			if deadline > os.clock() then
				return false
			end
		end
		return true
	end
	function api.setHooks(nextHooks: any)
		hooks = nextHooks
		base.setHooks(nextHooks)
	end
	function api.tick()
		local seen, counts = {}, { Bus = 0, Trolley = 0, Tram = 0, Minibus = 0 }
		for player, session in sessions do
			local work = session.transportWork
			local current = work and work.current
			local source = work and vehicles.get(player, work.kind)
			if
				current
				and source
				and counts[work.kind] ~= nil
				and not work.cancelPending
				and not current.cancelled
			then
				local id = "Player" .. work.kind .. "_" .. player.UserId
				local r = source.fleet
				if r then
					counts[work.kind] += 1
					seen[id] = true
					if records[id] ~= r then
						r.Id, r.FleetKey, r.PlayerDriver, r.Source, r.Work, r.NPC =
							id, id, player, source, current, false
						r.LineId = current.lineId
						local line = lines and lines[current.lineId]
						r.LineNumber = line and line.Number
						r.LineTitle = if line
							then PublicLines.title(line)
							else current.stops[1].Title
						r.stops = {}
						for _, stop in current.stops do
							table.insert(
								r.stops,
								{ Id = stop.Id, Name = stop.Title, Position = stop.Position }
							)
						end
						records[id] = r
					end
					local previous, previousStop = r.status, r.currentStop
					r.stopIndex, r.stopSequence = current.stop, current.stop
					r.status = if current.stage == "Board"
							and source.car.model:GetAttribute("DoorsOpen")
						then "Dwell"
						else "Running"
					r.currentStop = if r.status == "Dwell"
						then current.stops[current.stop].Id
						else nil
					source.car.model:SetAttribute(
						"TransitNextStopName",
						current.stops[current.stop].Title
					)
					if previous ~= r.status or previousStop ~= r.currentStop then
						r.ExitHolds = {}
						local callback = if r.status == "Dwell"
							then hooks.onStop
							else hooks.onDepart
						if callback then
							callback(r, r.stops[r.stopIndex])
						end
					end
					local access = api.platformContext(r)
					if access and not r.PlayerBoardPrompt then
						local prompt = Instance.new("ProximityPrompt")
						prompt:SetAttribute("LiveTransitBoard", true)
						prompt.Name, prompt.ActionText, prompt.ObjectText =
							"Board" .. id,
							L10n.source("Text.b7a69d2a3700"),
							L10n.source("Text.f17350e748c4") .. r.LineTitle
						prompt.KeyboardKeyCode, prompt.MaxActivationDistance, prompt.RequiresLineOfSight =
							Enum.KeyCode.F, 10, false
						prompt.Triggered:Connect(function(rider)
							local human = rider.Character
								and rider.Character:FindFirstChildOfClass("Humanoid")
							if human and api.platformAccess(r, human) and hooks.onBoardRequest then
								hooks.onBoardRequest(rider, r, nil)
							end
						end)
						r.PlayerBoardPrompt = prompt
					end
					if r.PlayerBoardPrompt then
						r.PlayerBoardPrompt.Enabled = access ~= nil
						if access then
							r.PlayerBoardPrompt.Parent = access.PromptParent or access.Platform
						end
					end
				end
			end
		end
		for id, r in records do
			if not seen[id] then
				if hooks.onAbort then
					hooks.onAbort(r, "PlayerShiftEnded")
				end
				if r.PlayerBoardPrompt then
					r.PlayerBoardPrompt:Destroy()
					r.PlayerBoardPrompt = nil
				end
				records[id] = nil
			end
		end
		if base.setPlayerDrivers then
			base.setPlayerDrivers(counts)
		end
	end
	function api.stop()
		for _, r in records do
			if r.PlayerBoardPrompt then
				r.PlayerBoardPrompt:Destroy()
			end
		end
		base.stop()
	end
	return api
end
return Fleet
