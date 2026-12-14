--!strict

-- Original compressed game geography; historical RoadData keeps its separate ODbL provenance.
local registry = require(script.Parent.CityRegistry).active()
if registry then
	return registry.DistrictMap
end
local data = require(script.Parent.LandmarkLayout)
local function v3(value: { number }): Vector3
	return Vector3.new(value[1], value[2], value[3])
end
for _, key in { "Min", "Max" } do
	data[key] = Vector2.new(data[key][1], data[key][2])
end
for _, key in { "Spawn", "SpawnLookAt" } do
	data[key] = v3(data[key])
end
for _, key in { "Locations", "Parking", "Stations" } do
	for id, position in data[key] do
		data[key][id] = v3(position)
	end
end
for _, key in { "Coast", "TrafficJunctions" } do
	for i, point in data[key] do
		data[key][i] = Vector2.new(point[1], point[2])
	end
end
for _, entry in data.Deliveries do
	entry.Position = v3(entry.Position)
end
for _, entry in data.Course do
	entry.position = v3(entry.position)
	if entry.direction then
		entry.direction = v3(entry.direction)
	end
end
for _, key in { "Landmarks", "Districts" } do
	for _, entry in data[key] do
		entry.Position = v3(entry.Position)
	end
end
for _, entry in data.Buildings do
	if entry.Scale then
		entry.Scale = v3(entry.Scale)
	end
end
return table.freeze(data)
