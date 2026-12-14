--!strict
-- Timetables and public geometry only. The server validates boarding, work and fares.
local Registry = {}
local kinds = { Bus = true, Trolley = true, Minibus = true, Tram = true }

-- The same authored boarding edge is used by the driver opening the doors and
-- by a rider using them. At either end the vehicle still overlaps the platform.
function Registry.containsVehicle(stop: any, position: Vector3): boolean
	local point = stop.RoutePosition
	local dx, dz = position.X - point[1], position.Z - point[3]
	local heading = stop.Direction
	local along = dx * heading.X + dz * heading.Z
	local across = dz * heading.X - dx * heading.Z
	local rail = stop.BoardingLength ~= nil
	local reach = if rail
		then stop.PlatformLength / 2
		else math.min(20, stop.PlatformLength / 2 + 3)
	return math.abs(position.Y - point[2]) <= 8
		and math.abs(along) <= reach
		and math.abs(across) <= (if rail then 8 else 9)
end

function Registry.title(line: any): string
	return "№" .. line.Number .. " · " .. line.From .. " — " .. line.To
end

local function pair(value: any): boolean
	return type(value) == "table"
		and type(value[1]) == "number"
		and type(value[2]) == "number"
		and math.abs(value[1]) < 100000
		and math.abs(value[2]) < 100000
end
function Registry.attach(transit: any, data: any)
	transit.Lines = {}
	if type(data) ~= "table" or type(data.stops) ~= "table" or type(data.lines) ~= "table" then
		return
	end
	local platforms = {}
	for id, row in data.stops do
		if
			type(id) ~= "string"
			or type(row) ~= "table"
			or type(row.name) ~= "string"
			or not pair(row.road)
			or not pair(row.at)
			or (row.board ~= nil and not pair(row.board))
			or not pair(row.dir)
			or row.dir[1] ^ 2 + row.dir[2] ^ 2 < 0.25
		then
			continue
		end
		local at = Vector3.new(row.at[1], row.height or 1.6, row.at[2])
		local board = row.board or row.at
		local waiting = Vector3.new(board[1], at.Y, board[2])
		local forward = Vector3.new(row.dir[1], 0, row.dir[2]).Unit
		local stop = {
			Id = id,
			Name = row.name,
			Position = { waiting.X, waiting.Y, waiting.Z },
			RoutePosition = { row.road[1], row.rail and 1.2 or 0.8, row.road[2] },
			Direction = forward,
			QueueBay = waiting,
			PlatformLength = row.rail and 54 or 34,
			BoardingLength = row.rail and 54 or nil,
			PlatformWidth = 7,
			PlatformFrame = CFrame.lookAt(at, at + forward) * CFrame.Angles(0, math.pi / 2, 0),
			DwellSeconds = 4,
			Lines = {},
		}
		platforms[id] = stop
		table.insert(transit.Stops, stop)
	end
	for id, row in data.lines do
		if
			type(id) ~= "string"
			or type(row) ~= "table"
			or not kinds[row.kind]
			or type(row.points) ~= "table"
			or #row.points < 2
			or #row.points > 512
			or type(row.stops) ~= "table"
			or #row.stops < 6
			or #row.stops > 12
			or not tonumber(row.number)
			or type(row.color) ~= "string"
			or type(row.from) ~= "string"
			or type(row.to) ~= "string"
		then
			continue
		end
		local valid = true
		for _, point in row.points do
			if not pair(point) then
				valid = false
				break
			end
		end
		if not valid then
			continue
		end
		local stops = {}
		for _, key in row.stops do
			if platforms[key] then
				table.insert(stops, platforms[key])
			end
		end
		if #stops ~= #row.stops then
			continue
		end
		for _, stop in stops do
			stop.Lines[id] = true
		end
		transit.Lines[id] = {
			Id = id,
			Kind = row.kind,
			Number = row.number,
			Color = row.color,
			From = row.from,
			To = row.to,
			Points = row.points,
			Stops = stops,
			Spawn = row.spawn,
			Direction = row.dir,
		}
		transit.Routes[id] = { Id = id, Points = row.points, Loop = false }
	end
end
return Registry
