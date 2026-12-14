--!strict
-- Read-only, server Play. Check all authored courier stops against every public entrance.
local Priority = require(game.ReplicatedStorage.Shared.world.PromptPriority)
local city = workspace.City
local doors = {}
for _, p in city.Doors:GetDescendants() do
	if p:IsA("ProximityPrompt") and p:GetAttribute("InteriorDoor") then
		table.insert(doors, p)
	end
end
local count, introductory, overlaps = 0, 0, 0
for _, m in city.Markers.Address:GetChildren() do
	local job = m:GetAttribute("Job")
	if not m:IsA("BasePart") or (job ~= "Depot" and job ~= "DepotIntro") then
		continue
	end
	local id = m:GetAttribute("Id")
	local p = m:FindFirstChildWhichIsA("ProximityPrompt")
	assert(p and p:GetAttribute("CourierDelivery") == id, m.Name)
	assert(Priority.rank(id, nil) == nil and Priority.rank(id, "__other__") == nil, m.Name)
	count += 1
	if job == "DepotIntro" then
		introductory += 1
	end
	for _, d in doors do
		local door = d.Parent :: BasePart
		if
			(door.Position - m.Position).Magnitude
			<= p.MaxActivationDistance + d.MaxActivationDistance
		then
			overlaps += 1
			assert(assert(Priority.rank(id, id)) > assert(Priority.rank(nil, id)), m.Name)
		end
	end
end
assert(
	count > 0 and #doors > 0 and overlaps > 0,
	"Expected authored addresses adjoining public doors"
)
return game.HttpService:JSONEncode({
	addresses = count,
	introductoryAddresses = introductory,
	entrances = #doors,
	overlappingPairs = overlaps,
})
