--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Public coordinates for the existing H1 spur; accessed through CityRegistry.
local Minibus = {}
local function cleanLaneJoins(points: any): any
	local result = {}
	for _, point in points do
		local c = Vector2.new(point[1], point[2])
		while #result >= 2 do
			local a, b = result[#result - 1], result[#result]
			local incoming = Vector2.new(b[1] - a[1], b[2] - a[2])
			local outgoing = c - Vector2.new(b[1], b[2])
			-- Adjacent lane endpoints may overshoot their intersection and then
			-- return along the same line. That tiny hairpin makes nearest-point
			-- progress jump while the real vehicle moves normally through it.
			if
				outgoing.Magnitude > 0.001
				and outgoing.Magnitude < 32
				and incoming.Magnitude > 0.001
				and incoming.Unit:Dot(outgoing.Unit) < -0.97
			then
				table.remove(result)
			else
				break
			end
		end
		local last = result[#result]
		if not last or (c - Vector2.new(last[1], last[2])).Magnitude > 0.1 then
			table.insert(result, point)
		end
	end
	return result
end
function Minibus.configure(r: any, overrides: any)
	local station: any = nil
	for _, stop in r.Transit.Stops do
		if stop.Id == "Bus_Station" then
			station = stop
			break
		end
	end
	assert(station, "Minibus needs the existing station platform")
	local hub = Vector3.new(-1042, 0.8, -553)
	if overrides.TODO_Minibus_Entrance then
		hub = Vector3.new(table.unpack(overrides.TODO_Minibus_Entrance))
	end
	r.Places.Minibus = {
		Id = "Minibus",
		Title = L10n.text("Text.13dd0b440bdd"),
		Interact = hub,
		Entry = hub,
		Approach = hub,
		Built = false,
	}
	r.JobHubs.Minibus = {
		Id = "Minibus",
		Name = L10n.text("Text.4300720c57f6"),
		Position = { hub.X, hub.Y, hub.Z },
	}
	r.Locations.Minibus = hub
	r.Parking.Minibus = Vector3.new(table.unpack(station.RoutePosition))
	local stops = {}
	local first = table.clone(station)
	first.Id, first.Route, first.Name, first.SharedPlatform =
		"Minibus_Station", "Minibus", L10n.text("Text.b2641d0926bd"), "Bus_Station"
	-- The old stop's parking datum precedes the current lane graph. Keep its
	-- physical boarding platform, but start on the actual directed lane.
	local access = require(script.Parent.CityRoadPath).find(
		r.RoadGraph,
		Vector3.new(table.unpack(first.RoutePosition)),
		Vector3.new(1640, 0, -159.3333)
	)
	assert(access and #access >= 2, "Minibus station has no highway access")
	first.RoutePosition = { access[1].X, 0, access[1].Z }
	first.Direction = (access[2] - access[1]).Unit
	table.insert(stops, first)
	for _, row in
		{
			{ "Exit", L10n.text("Text.05a9f9ec95ea"), 1640, -159.3333 },
			{ "Fuel", L10n.text("Text.80438e8037e6"), 1950, -340 },
			{ "KrasnyYar", L10n.text("Text.561547c5521f"), 2070, -274.4 },
			{ "Turnaround", L10n.text("Text.d10057fdd168"), 2120, -290.4 },
		}
	do
		local direction = (if row[3] < 1900
			then Vector3.new(300, 0, -70)
			else Vector3.new(250, 0, -80)).Unit
		if row[1] == "Fuel" then
			direction = -Vector3.zAxis
		end
		local side = direction:Cross(Vector3.yAxis)
		local center = Vector3.new(row[3], 0, row[4])
		local parking = center + side * (if row[1] == "Fuel" then 2.5 else 8.5)
		local board = center
			+ side * (if row[1] == "Fuel" then 18.5 else 24.5)
			+ Vector3.yAxis * 0.8
		local override = overrides["TODO_MinibusStop_" .. row[1]]
		if override then
			board = Vector3.new(table.unpack(override))
		end
		table.insert(stops, {
			Id = "Minibus_" .. row[1],
			Name = row[2],
			Route = "Minibus",
			Position = { board.X, board.Y, board.Z },
			RoutePosition = { parking.X, 0, parking.Z },
			Direction = direction,
			LaneId = if row[1] == "Fuel" then "FuelAccess" else "H1",
			PlatformLength = 40,
			PlatformWidth = 8,
			DwellSeconds = 8,
			PlatformFrame = CFrame.lookAt(board, board - side),
			QueueBay = board,
			Temporary = true,
		})
	end
	for _, stop in stops do
		table.insert(r.Transit.Stops, stop)
	end
	r.Minibus = { Stops = stops, Highway = "H1", ReturnToStation = true }
	r.Parking.Minibus = Vector3.new(table.unpack(first.RoutePosition))
	local points = {}
	for i, stop in stops do
		local nextStop = stops[i % #stops + 1]
		local path, why = require(script.Parent.CityRoadPath).find(
			r.RoadGraph,
			Vector3.new(table.unpack(stop.RoutePosition)),
			Vector3.new(table.unpack(nextStop.RoutePosition))
		)
		assert(path, "Minibus road leg unavailable: " .. why)
		for _, v in path do
			local last = points[#points]
			if
				not last
				or (Vector2.new(last[1], last[2]) - Vector2.new(v.X, v.Z)).Magnitude > 0.1
			then
				table.insert(points, { v.X, v.Z })
			end
		end
	end
	r.Transit.Routes.Minibus = { Id = "Minibus", Loop = true, Points = cleanLaneJoins(points) }
	local p = Vector3.new(table.unpack(first.RoutePosition))
		- first.Direction * 30
		+ Vector3.yAxis * 3.3
	r.SpawnFrames.Minibus = { CFrame.lookAt(p, p + first.Direction) }
	r.Aliases.Jobs.Minibus = "Minibus"
	for _, stop in stops do
		r.Aliases.Stops[stop.Id] = stop.Id
	end
end
return Minibus
