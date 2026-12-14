--!strict
local Schema = require(script.Parent.MarkerSchema)
local Validation = require(script.Parent.MarkerValidation)
local Reader = {}
function Reader.read(city: Instance, obstruction: ((BasePart) -> string?)?): any
	local rows, rooms, doors, issues = {}, {}, {}, {}
	local folder = city:FindFirstChild("Markers")
	if folder then
		for _, group in folder:GetChildren() do
			-- Home plots are read by HouseEstateWorld, not by the marker schema.
			if group.Name == "HomePlots" and group:IsA("Folder") then
				continue
			end
			if not group:IsA("Folder") or not (Schema.Types :: any)[group.Name] then
				table.insert(issues, group:GetFullName() .. " — type")
				continue
			end
			for _, item in group:GetChildren() do
				if not item:IsA("BasePart") then
					table.insert(issues, item:GetFullName() .. " — Part")
					continue
				end
				local issue = if not item.Anchored
						or item.CanCollide
						or item.Transparency < 1
					then "Anchored / CanCollide / Transparency"
					else nil
				local attrs: any = { Label = item:GetAttribute("Label") }
				local curb = item:GetAttribute("ParkingPosition")
				if group.Name == "Address" and curb ~= nil then
					if typeof(curb) == "Vector3" and (curb - item.Position).Magnitude <= 45 then
						attrs.ParkingPosition = { curb.X, curb.Y, curb.Z }
					else
						issue = "ParkingPosition"
					end
				end
				local length = item:GetAttribute("PlatformLength")
				if group.Name == "Stop" and length ~= nil then
					if typeof(length) == "number" and length >= 8 and length <= 160 then
						attrs.PlatformLength = length
					else
						issue = "PlatformLength"
					end
				end
				for _, field in (Schema.Types :: any)[group.Name] do
					attrs[field] = item:GetAttribute(field)
				end
				table.insert(rows, {
					kind = group.Name,
					a = attrs,
					part = item,
					frame = item.CFrame,
					path = item:GetFullName(),
					error = issue or (obstruction and obstruction(item)),
				})
			end
		end
	end
	for _, door in city:GetDescendants() do
		if not door.Name:match("^TODO_.+_Entrance$") then
			continue
		end
		local room, label = door:GetAttribute("InteriorId"), door:GetAttribute("Label")
		if
			not door:IsA("BasePart")
			or type(room) ~= "string"
			or not (Schema.Rooms :: any)[room]
			or type(label) ~= "string"
			or label == ""
		then
			table.insert(issues, door:GetFullName() .. " — Part / InteriorId / Label")
		else
			rooms[room] = true
			table.insert(doors, door)
		end
	end
	local result = Validation.check(Schema, rows, rooms)
	for _, issue in issues do
		table.insert(result.issues, issue)
	end
	result.doors = doors
	return result
end
return Reader
