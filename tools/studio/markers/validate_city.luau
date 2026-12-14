--!strict
-- Edit Command Bar: require(game.ServerStorage.MarkerTools.validate_city)()
local function validate()
	local city = assert(workspace:FindFirstChild("City"), "Нет Workspace.City")
	local source = game.ReplicatedStorage.Shared.world
	local labels = require(game.ReplicatedStorage.Shared.localization.MarkerLabels)
	-- Studio Edit retains require results when a sync updates Source in place.
	-- These three modules reference only siblings; a fresh private folder reads
	-- the exact sources the next game server will load, including unsaved edits.
	local fresh = Instance.new("Folder")
	for _, name in { "MarkerSchema", "MarkerValidation", "MarkerReader" } do
		source[name]:Clone().Parent = fresh
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { city }
	params.RespectCanCollide = true
	local probe = Instance.new("Part")
	probe.Name, probe.Size, probe.Shape =
		"MarkerValidationProbe", Vector3.one * 0.3, Enum.PartType.Ball
	probe.Transparency, probe.Anchored, probe.CanCollide, probe.CanTouch, probe.CanQuery =
		1, true, false, false, false
	probe.Parent = workspace
	local supporting = RaycastParams.new()
	supporting.FilterType = Enum.RaycastFilterType.Include
	supporting.RespectCanCollide = true
	local function insideWall(marker: BasePart): string?
		-- A light socket belongs on its fixture. A pedestrian zone is a volume,
		-- whose centre is not an interaction position for the player.
		if
			marker.Parent
			and (marker.Parent.Name == "Streetlight" or marker.Parent.Name == "PedestrianZone")
		then
			return nil
		end
		probe.Position = marker.Position + Vector3.yAxis * 0.45
		for _, hit in workspace:GetPartsInPart(probe, params) do
			if hit ~= marker and hit.CanCollide then
				-- A foot-level address may legitimately lie in a step or driveway
				-- ramp. Verify the actual top and normal of this specific hit.
				supporting.FilterDescendantsInstances = { hit }
				local top = workspace:Raycast(
					marker.Position + Vector3.yAxis * 6,
					-Vector3.yAxis * 8,
					supporting
				)
				if top and top.Normal.Y >= 0.9 and top.Position.Y <= marker.Position.Y + 0.6 then
					continue
				end
				return "внутри коллизии " .. hit:GetFullName()
			end
		end
		return nil
	end
	local ok, result = pcall(function()
		local schema = require(fresh.MarkerSchema)
		local scan = require(fresh.MarkerReader).read(city, insideWall)
		local rooms = game.ServerStorage:FindFirstChild("Interiors")
		local inspected = {}
		for _, door in scan.doors do
			local id = door:GetAttribute("InteriorId")
			if inspected[id] then
				continue
			end
			inspected[id] = true
			local room = rooms and rooms:FindFirstChild(id)
			if not room or not room:IsA("Model") then
				table.insert(
					scan.issues,
					door:GetFullName() .. " — нет ServerStorage.Interiors." .. id
				)
				continue
			end
			local points = { "Origin", "SpawnIn", "Exit" }
			for _, name in schema.Rooms[id] do
				table.insert(points, name)
			end
			local stations = schema.RoomStations[id]
			if stations then
				for _, name in stations.Ids do
					table.insert(points, if id == "Dealer" then "Show_" .. name else name)
				end
			end
			for _, name in points do
				local part = room:FindFirstChild(name, true)
				if not part or not part:IsA("BasePart") then
					table.insert(scan.issues, room:GetFullName() .. " — нет Part " .. name)
				end
			end
		end
		table.sort(scan.issues)
		return scan
	end)
	probe:Destroy()
	fresh:Destroy()
	assert(ok, result)
	local ready = {}
	for name, enabled in result.ready do
		if enabled then
			table.insert(ready, name)
		end
	end
	table.sort(ready)
	print(labels.Ready .. ": " .. (if #ready > 0 then table.concat(ready, ", ") else labels.None))
	print(labels.report(result))
	return result
end
if script and script:IsA("ModuleScript") then
	return validate
end
return validate()
