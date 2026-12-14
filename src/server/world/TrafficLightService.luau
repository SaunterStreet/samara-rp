--!strict
local Cycle = require(game:GetService("ReplicatedStorage").Shared.world.SignalCycle)
local Service = {}
function Service.start(city: Instance)
	local roads = city:FindFirstChild("Roads")
	local equipment = roads and roads:FindFirstChild("OrderEquipment")
	local junctions = equipment and equipment:FindFirstChild("Junctions")
	if not junctions then
		return
	end
	local epoch = workspace:GetServerTimeNow()
	local last: { [Instance]: number } = {}
	local function tick()
		if not junctions.Parent then
			return
		end
		local now = workspace:GetServerTimeNow()
		local delayToNext = 10
		for _, j in junctions:GetChildren() do
			local states, remaining, i = Cycle.at(
				now - epoch + (j:GetAttribute("Offset") or 0),
				j:GetAttribute("HasTramA") == true,
				j:GetAttribute("HasTramB") == true
			)
			delayToNext = math.min(delayToNext, remaining)
			if last[j] ~= i then
				for group, value in states do
					j:SetAttribute(group, value)
				end
				j:SetAttribute("PhaseEndsAt", now + remaining)
				last[j] = i
			end
		end
		task.delay(math.max(0.035, delayToNext + 0.005), tick)
	end
	tick()
end
return Service
