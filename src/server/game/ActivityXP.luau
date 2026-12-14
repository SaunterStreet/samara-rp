--!strict
local Http = game:GetService("HttpService")
local Career = require(script.Parent.CareerRules)
local Config = require(script.Parent.EconomyConfig)
local Activity = {}
function Activity.sample(state: any, now: number, active: boolean)
	local elapsed = if state.LastSample then now - state.LastSample else 0
	state.LastSample = now
	if active then
		state.LastActive = now
	end
	if
		elapsed > 0
		and elapsed <= 1
		and now - (state.LastActive or -math.huge) <= Config.ActivityWindow
	then
		state.Seconds = (state.Seconds or 0) + math.min(elapsed, 0.4)
	end
end
function Activity.key(session: any): string
	local parts = {}
	for _, task in
		{
			session.factoryTask or {},
			(session.occupation and session.occupation.task) or {},
			(session.transportWork and session.transportWork.current) or {},
			session.civicFlow or {},
		}
	do
		table.insert(
			parts,
			tostring(task.id or "")
				.. ":"
				.. tostring(task.index or "")
				.. ":"
				.. tostring(task.stage or task.Stage or "")
		)
	end
	table.insert(parts, tostring(session.order and session.order.id or ""))
	return table.concat(parts, "|")
end
function Activity.tick(player: Player, session: any, profiles: any, publish: any)
	local now = os.clock()
	local state = session.activityXP
	if not state then
		state = { Id = Http:GenerateGUID(false), Seconds = 0, Confirmed = 0, LastSample = now }
		session.activityXP = state
	end
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local pos = root and root:IsA("BasePart") and root.Position
	local previous = state.Position
	state.Position = pos
	if session.arrivalActive or not human or human.Health <= 0 or not pos then
		state.LastSample = now
		return
	end
	local elapsed = now - (state.LastSample or now)
	local moved = if previous then (pos - previous).Magnitude else 0
	local driving = human.SeatPart and human.SeatPart.Name == "DriverSeat"
	local active = previous ~= nil
		and elapsed > 0
		and moved > 0.15
		and moved <= ((if driving then 110 else 25) * elapsed + 1)
		and (driving ~= nil and driving ~= false or human.MoveDirection.Magnitude > 0.05)
	if session.economyActionAt and now - session.economyActionAt < 1 then
		active = true
	end
	Activity.sample(state, now, active == true)
	local target = math.floor(state.Seconds / 60)
	if target <= state.Confirmed or state.Busy or session.busy then
		return
	end
	state.Busy = true
	local count = math.min(5, target - state.Confirmed)
	local upto = state.Confirmed + count
	task.spawn(function()
		local ok = profiles:apply(
			player.UserId,
			"activity:" .. state.Id .. ":" .. upto,
			function(data)
				Career.addXP(data, count * Config.ActivityMinuteXP)
				data.Career.ActiveMinutes += count
				return true, "ActiveMinute"
			end
		)
		state.Busy = false
		if ok then
			state.Confirmed = upto
			publish(player)
		end
	end)
end
return Activity
