--!strict
-- Pure validation accepts normalized records; used by Edit, Play and CLI.
local V = {}
local function known(list: { string }, value: any): boolean
	return table.find(list, value) ~= nil
end
function V.check(schema: any, rows: { any }, rooms: { [string]: boolean }): any
	local issues, valid, counts, groups, ready, missing = {}, {}, {}, {}, {}, {}
	local function problem(row: any, message: string)
		table.insert(issues, row.path .. " — " .. message)
	end
	local broken = {}
	for _, r in rows do
		local t, a = r.kind, r.a
		local required = schema.Types[t]
		local group = t .. (if a.Route then "/" .. tostring(a.Route) else "")
		local why = r.error
		if a.Label ~= nil and type(a.Label) ~= "string" then
			why = "Label"
		end
		if not required then
			why = "type"
		end
		for _, field in required or {} do
			local value = a[field]
			if field == "Order" then
				if type(value) ~= "number" or value < 1 or value > 512 or value % 1 ~= 0 then
					why = field
				end
			elseif type(value) ~= "string" or not value:match("%S") then
				why = field
			end
		end
		if not why then
			if t == "Desk" and not known(schema.Desks, a.Id) then
				why = "Id"
			elseif t == "Address" and a.Job == "DepotIntro" and not a.ParkingPosition then
				why = "ParkingPosition"
			elseif t == "Address" and not known(schema.AddressJobs, a.Job) then
				why = "Job"
			elseif
				t == "Station"
				and (
					not schema.Stations[a.Job]
					or (#schema.Stations[a.Job] > 0 and not known(schema.Stations[a.Job], a.Id))
				)
			then
				why = "Job/Id"
			elseif t == "Parking" and not known(schema.Parking, a.Kind) then
				why = "Kind"
			elseif (t == "Waypoint" or t == "Stop") and not known(schema.Routes, a.Route) then
				why = "Route"
			end
		end
		if why then
			problem(r, why)
			if a.Route then
				broken[group] = true
			end
			continue
		end
		local key = group
			.. "/"
			.. (a.Job or a.Kind or "")
			.. "/"
			.. tostring(
				a.Order or a.Id or (if t == "HomeGarage" then a.OwnerUserId or a.HomeId else "")
			)
		groups[key] = groups[key] or {}
		table.insert(groups[key], r)
	end
	local ordered = {}
	local function add(key: string)
		counts[key] = (counts[key] or 0) + 1
	end
	for _, entries in groups do
		local r = entries[1]
		local group = r.kind .. "/" .. tostring(r.a.Route)
		if #entries > 1 then
			for _, duplicate in entries do
				problem(duplicate, "duplicate")
			end
			broken[group] = true
		elseif r.a.Order then
			ordered[group] = ordered[group] or {}
			table.insert(ordered[group], r)
		else
			table.insert(valid, r)
		end
	end
	for group, entries in ordered do
		table.sort(entries, function(a, b)
			return a.a.Order < b.a.Order
		end)
		for i, r in entries do
			if i ~= r.a.Order then
				problem(r, "Order: " .. i .. " ≠ " .. r.a.Order)
				broken[group] = true
				break
			end
			if i > 1 and r.kind == "Waypoint" then
				local last = entries[i - 1].frame
				if last and r.frame and (last.Position - r.frame.Position).Magnitude < 0.05 then
					problem(r, "Waypoint overlap")
					broken[group] = true
					break
				end
			end
		end
		if not broken[group] then
			for _, r in entries do
				table.insert(valid, r)
			end
		end
	end
	table.sort(valid, function(a, b)
		if a.kind ~= b.kind then
			return a.kind < b.kind
		end
		if a.a.Route ~= b.a.Route then
			return (a.a.Route or "") < (b.a.Route or "")
		end
		if a.a.Route then
			return a.a.Order < b.a.Order
		end
		return a.path < b.path
	end)
	for _, r in valid do
		local a = r.a
		add(r.kind)
		local prefix = a.Job or a.Kind or a.Route or (r.kind == "Desk" and a.Id)
		if prefix then
			add(r.kind .. "/" .. prefix)
			if a.Job and a.Id then
				add(r.kind .. "/" .. a.Job .. "/" .. a.Id)
			end
		end
	end
	for room in rooms do
		for _, desk in schema.Rooms[room] or {} do
			counts["Desk/" .. desk] = 1
		end
		local stations = schema.RoomStations[room]
		if stations then
			local kind = "Station/" .. stations.Job
			counts[kind] = math.max(counts[kind] or 0, #stations.Ids)
			for _, id in stations.Ids do
				counts[kind .. "/" .. id] = 1
			end
		end
	end
	for feature, rules in schema.Requirements do
		ready[feature] = true
		for key, min in rules do
			local count = counts[key] or 0
			if count < min then
				missing[key] = { count, min }
				ready[feature] = false
			end
		end
	end
	table.sort(issues)
	return { rows = valid, ready = ready, missing = missing, issues = issues }
end
return V
