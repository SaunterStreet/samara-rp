--!strict
local Players = game:GetService("Players")
local Clearance = require(script.Parent.Parent.vehicle.ParkingClearance)
local Bay = {}

local function available(
	guide: CFrame,
	reach: number,
	overlap: OverlapParams,
	ray: RaycastParams
): CFrame?
	for _, turn in { 0, math.pi / 2 } do
		for forward = 0, math.ceil(reach / 3) * 3, 3 do
			for _, across in { 0, 3, -3, 6, -6 } do
				local ground = guide * CFrame.new(across, 0, -forward) * CFrame.Angles(0, turn, 0)
				if Clearance.open(ground + Vector3.yAxis * 3.3, overlap, ray) then
					return ground
				end
			end
		end
	end
	return nil
end

local function privateDrive(
	ground: CFrame,
	gate: Vector3,
	streets: OverlapParams,
	obstacles: OverlapParams
): boolean
	for _, part in workspace:GetPartBoundsInBox(ground, Vector3.new(10.5, 3.6, 21), streets) do
		if
			part.Name == "Asphalt"
			or part.Name == "Sidewalk"
			or part.Name == "Gravel"
			or part.Name == "Walk"
		then
			return false
		end
	end
	local towards = (ground.Position - gate) * Vector3.new(1, 0, 1)
	if towards.Magnitude > 2 then
		local center = gate + towards * 0.5 + Vector3.yAxis * 2.5
		local path = CFrame.lookAt(center, center + towards)
		for _, part in
			workspace:GetPartBoundsInBox(
				path,
				Vector3.new(3.6, 3.6, towards.Magnitude - 1),
				obstacles
			)
		do
			if part.CanCollide then
				return false
			end
		end
	end
	return true
end

-- Run after the estate has placed its walls and opened its own fence. Preserve
-- the suggested driveway unless the car would block the public street or the gate.
function Bay.choose(guide: CFrame, depth: number?, garage: CFrame): CFrame?
	local ignore: { Instance } = {}
	local vehicles = workspace:FindFirstChild("Vehicles")
	if vehicles then
		table.insert(ignore, vehicles)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = ignore
	local ray = RaycastParams.new()
	ray.RespectCanCollide, ray.FilterDescendantsInstances = true, ignore
	local reach = math.clamp((depth or 30) - 5, 8, 45)
	local provision = available(guide, reach, overlap, ray)
	local city = workspace:FindFirstChild("City")
	local public: { Instance } = {}
	if city then
		for _, name in { "Roads", "VillageHomeStreet" } do
			local group = city:FindFirstChild(name)
			if group then
				table.insert(public, group)
			end
		end
	end
	local streets = OverlapParams.new()
	streets.FilterType, streets.FilterDescendantsInstances = Enum.RaycastFilterType.Include, public
	local gate = garage * Vector3.new(0, 0, 11.3)
	if provision and privateDrive(provision, gate, streets, overlap) then
		return provision
	end
	-- For a narrow forecourt, point the car along or across the private frontage.
	for _, angle in { 0, 30, -30, 60, -60, 90 } do
		for _, z in { 22, 20, 24, 18, 26 } do
			for _, x in { 0, 2, -2, 4, -4 } do
				local ground = garage
					* CFrame.new(x, 0, z)
					* CFrame.Angles(0, math.rad(180 + angle), 0)
				if
					Clearance.open(ground + Vector3.yAxis * 3.3, overlap, ray)
					and privateDrive(ground, gate, streets, overlap)
				then
					return ground
				end
			end
		end
	end
	return nil
end

return Bay
