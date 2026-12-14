--!strict
-- Read the server-owned signals and switch blades projected onto this exact line.
local Interlocking = {}
local leases: { [Instance]: { owner: Model, expires: number } } = {}
local function passages(route: any, pos: Vector3, forward: Vector3, radius: number): { number }
	local at = Vector3.new(pos.X, 0, pos.Z)
	local hits = {}
	for _, segment in route.Segments do
		if segment.Direction:Dot(forward) < 0.62 then
			continue
		end
		local along = math.clamp((at - segment.A):Dot(segment.Direction), 0, segment.Length)
		if (at - (segment.A + segment.Direction * along)).Magnitude <= radius then
			local p = segment.Start + along
			if not hits[#hits] or p - hits[#hits] > 18 then
				table.insert(hits, p)
			end
		end
	end
	return hits
end
function Interlocking.new(model: Model, lineId: string, route: any): (number, number) -> boolean
	local city = workspace:FindFirstChild("City")
	local roads = city and city:FindFirstChild("Roads")
	local signals = roads and roads:FindFirstChild("OrderEquipment")
	local junctions = signals and signals:FindFirstChild("Junctions")
	local gates, switches = {}, {}
	local stops = signals and signals:FindFirstChild("StopLines")
	local network = city and city:FindFirstChild("TransitNetwork")
	local blades = network and network:FindFirstChild("Switches")
	if stops and junctions then
		for _, p in stops:GetDescendants() do
			if not p:IsA("BasePart") or p:GetAttribute("Mode") ~= "Tram" then
				continue
			end
			local id, group = p:GetAttribute("JunctionId"), p:GetAttribute("SignalGroup")
			local junction = if type(id) == "string" then junctions:FindFirstChild(id) else nil
			if not junction or type(group) ~= "string" then
				continue
			end
			for _, s in passages(route, p.Position, p.CFrame.LookVector, 8) do
				table.insert(gates, { s = s, junction = junction, group = group })
			end
		end
	end
	if blades then
		for _, switch in blades:GetChildren() do
			local tip = switch:FindFirstChild("Blade")
			if not tip or not tip:IsA("BasePart") then
				continue
			end
			local main, branch =
				switch:GetAttribute("StraightFrame"), switch:GetAttribute("BranchFrame")
			local at, dir = switch:GetAttribute("At"), switch:GetAttribute("Direction")
			if
				typeof(main) ~= "CFrame"
				or typeof(branch) ~= "CFrame"
				or typeof(at) ~= "Vector3"
				or typeof(dir) ~= "Vector3"
			then
				continue
			end
			local assigned = string.split(
				switch:GetAttribute("BranchLines") or switch:GetAttribute("BranchLine") or "",
				","
			)
			for _, s in passages(route, at, dir, 7) do
				table.insert(switches, {
					s = s,
					device = switch,
					blade = tip,
					frame = if table.find(assigned, lineId) then branch else main,
					passed = false,
				})
			end
		end
	end
	return function(progress: number, speed: number): boolean
		local nose = 16
		local brake = false
		local approach = nose + 3 + (math.max(0, speed) ^ 2 / 16)
		for _, gate in gates do
			local ahead = gate.s - progress
			if ahead >= nose - 1 and ahead <= approach then
				local aspect = gate.junction:GetAttribute(gate.group)
				if aspect == "Red" or aspect == "Yellow" then
					brake = true
				end
			end
		end
		local now = workspace:GetServerTimeNow()
		for _, switch in switches do
			local ahead = switch.s - progress
			if ahead < -24 or ahead > math.max(62, approach + 8) then
				continue
			end
			local lease = leases[switch.device]
			if lease and lease.owner ~= model and lease.owner.Parent and lease.expires > now then
				if ahead >= nose - 1 and ahead <= approach then
					brake = true
				end
			else
				leases[switch.device] = { owner = model, expires = now + 4 }
				if switch.blade.CFrame ~= switch.frame then
					switch.blade.CFrame = switch.frame
				end
				if not switch.passed and ahead <= nose + 2 then
					switch.passed = true
					model:SetAttribute("TramSwitchAt", now)
					model:SetAttribute("TramBellAt", now)
				end
			end
		end
		return brake
	end
end
return Interlocking
