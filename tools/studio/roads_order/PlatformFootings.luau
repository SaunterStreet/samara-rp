--!strict
-- Match the bottoms of generated street furniture to the actual pedestrian surface.
local Footings = {}
local V = Vector3.new
local rods = { TimetablePost = true, BenchLeg = true, ShelterPost = true }
local stationId = "R_2395_-379"

-- Difference of the bus park's 23.8 x 5.1 stop footprint and the existing street/sidewalk.
-- Its west edge stays 0.90 studs from the centre of the original street lamp.
local vertices = {
	Vector2.new(2383.96979, -394.93837),
	Vector2.new(2377.72073, -374.77672),
	Vector2.new(2378.724, -375.346),
	Vector2.new(2381.338, -377.662),
	Vector2.new(2386.45171, -394.16910),
}
local function completePad(station: Instance, sample: RaycastResult)
	if station:FindFirstChild("PavingInfill") then
		return
	end
	local thick = sample.Position.Y + 0.12
	for _, ids in { { 4, 2, 3 }, { 1, 4, 5 }, { 2, 4, 1 } } do
		local pts = {}
		for _, i in ids do
			local p = vertices[i]
			table.insert(pts, V(p.X, sample.Position.Y - thick / 2, p.Y))
		end
		local a, b, c = pts[1], pts[2], pts[3]
		if (c - a).Magnitude > (b - a).Magnitude then
			b, c = c, b
		end
		if (c - b).Magnitude > (b - a).Magnitude then
			a, c = c, a
		end
		local axis = (b - a).Unit
		local foot = a + axis * (c - a):Dot(axis)
		local rise = c - foot
		for _, p in { a, b } do
			local leg = p - foot
			if leg.Magnitude < 0.01 then
				continue
			end
			local w = Instance.new("WedgePart")
			local ly, lz = rise.Unit, -leg.Unit
			w.Name, w.Size = "PavingInfill", V(thick, rise.Magnitude, leg.Magnitude)
			w.CFrame = CFrame.fromMatrix(foot + (rise + leg) / 2, ly:Cross(lz), ly, lz)
			w.Anchored, w.CanTouch = true, false
			w.Material, w.MaterialVariant, w.Color =
				sample.Instance.Material, sample.Instance.MaterialVariant, sample.Instance.Color
			w.Parent = station
		end
	end
end

function Footings.install(city: Instance): any
	assert(not game:GetService("RunService"):IsRunning(), "Только в Edit")
	local v3 = city.Roads.CityV3
	local stops = city.TransitNetwork.Stops
	local depot = stops:FindFirstChild(stationId)
	assert(depot, "Отсутствует посадка у автобусного парка")
	local ray = RaycastParams.new()
	ray.FilterType, ray.RespectCanCollide = Enum.RaycastFilterType.Include, true
	ray.FilterDescendantsInstances = { v3.Sidewalk }
	local sample = workspace:Raycast(V(2384.597, 6, -381.762), V(0, -9, 0), ray)
	assert(sample, "Не найден исходный тротуар автобазы")
	completePad(depot, sample)

	local floors: { Instance } = { city.Roads, workspace.Terrain }
	for _, station in stops:GetChildren() do
		for _, p in station:GetChildren() do
			if p:IsA("BasePart") and (p.Name == "Platform" or p.Name == "PavingInfill") then
				if p.Name == "PavingInfill" and p:IsA("WedgePart") and p.Size.X < 1 then
					local extra = p.Position.Y + p.Size.X / 2 + 0.12 - p.Size.X
					p.Size += V(extra, 0, 0)
					p.CFrame -= V(0, extra / 2, 0)
				end
				table.insert(floors, p)
			end
		end
	end
	ray.FilterDescendantsInstances = floors
	local changed, samples = 0, 0
	local missing = {}
	for _, station in stops:GetChildren() do
		for _, p in station:GetChildren() do
			if not p:IsA("BasePart") or not (rods[p.Name] or p.Name == "LitterBin") then
				continue
			end
			local bottom = p.Position.Y - p.Size.Y / 2
			local hit = workspace:Raycast(
				V(p.Position.X, bottom + 0.55, p.Position.Z),
				-Vector3.yAxis * 4,
				ray
			)
			if not hit then
				table.insert(missing, station.Name .. "/" .. p.Name)
				continue
			end
			local gap = bottom - hit.Position.Y
			samples += 1
			if math.abs(gap) < 0.006 then
				continue
			end
			if p.Name == "LitterBin" then
				local delta = V(0, gap, 0)
				local lid = station:FindFirstChild("BinLid")
				if lid and lid:IsA("BasePart") then
					lid.CFrame -= delta
				end
				p.CFrame -= delta
			else
				p.Size += V(0, gap, 0)
				p.CFrame -= V(0, gap / 2, 0)
			end
			changed += 1
		end
	end
	return { adjusted = changed, sampled = samples, missing = missing }
end
return Footings
