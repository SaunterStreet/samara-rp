--!strict
local Geometry = require(script.Parent.RoadSpeedZones)
local Instrument = {}
local zones = {}
for _, road in Geometry do
	local low, high = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, p in road.points do
		low = Vector2.new(math.min(low.X, p.X), math.min(low.Y, p.Y))
		high = Vector2.new(math.max(high.X, p.X), math.max(high.Y, p.Y))
	end
	local pad = Vector2.one * (road.halfWidth + 3)
	table.insert(zones, { road = road, low = low - pad, high = high + pad })
end
local function posted(point: Vector2): number?
	local best, limit = math.huge, nil
	for _, z in zones do
		if point.X < z.low.X or point.Y < z.low.Y or point.X > z.high.X or point.Y > z.high.Y then
			continue
		end
		local road = z.road
		for i = 2, #road.points do
			local a, b = road.points[i - 1], road.points[i]
			local span = b - a
			local offset = point
				- (
					a
					+ span
						* math.clamp((point - a):Dot(span) / math.max(0.001, span:Dot(span)), 0, 1)
				)
			local distance = offset.Magnitude
			if distance <= road.halfWidth + 2 and distance < best then
				best, limit = distance, road.limit
			end
		end
	end
	return limit
end
function Instrument.read(root: BasePart, tram: boolean): (number?, string?)
	local city = workspace:FindFirstChild("City")
	local roads = city and city:FindFirstChild("Roads")
	local eq = roads and roads:FindFirstChild("OrderEquipment")
	if not eq then
		return nil, nil
	end
	local here = root.Position
	local limit = posted(Vector2.new(here.X, here.Z))
	local nearest, notice = math.huge, nil
	for _, group in { "SpeedCameras", "StopLines", "PolicePosts" } do
		local folder = eq:FindFirstChild(group)
		if not folder then
			continue
		end
		for _, item in folder:GetChildren() do
			local p = if item:IsA("Model") then item:FindFirstChild("StopZone") else item
			if not p or not p:IsA("BasePart") or p:GetAttribute("Monitored") == false then
				continue
			end
			local mode = p:GetAttribute("SignalGroup")
			if
				group == "StopLines"
				and ((type(mode) == "string" and mode:sub(1, 4) == "Tram") ~= tram)
			then
				continue
			end
			local q = p.CFrame:PointToObjectSpace(here)
			local lateral = if group == "PolicePosts" then 36 else p.Size.X / 2 + 4
			if
				q.Z >= 0
				and q.Z < math.min(nearest, 160)
				and math.abs(q.X) <= lateral
				and math.abs(q.Y) < 14
				and root.CFrame.LookVector:Dot(p.CFrame.LookVector) > 0.55
			then
				nearest, notice = q.Z, if group == "PolicePosts" then "Hud.Post" else "Hud.Camera"
				local marked = item:GetAttribute("SpeedLimit")
				if type(marked) == "number" then
					limit = marked
				end
			end
		end
	end
	return limit, notice
end
return Instrument
