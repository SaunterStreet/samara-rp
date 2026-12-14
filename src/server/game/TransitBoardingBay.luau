--!strict
-- Pick a genuinely walkable spot for a work NPC while the coach is stationary.
-- Passenger prompts and driver stopping points keep their own published markers.
local Bay = {}

-- A Humanoid can keep accepting MoveTo while wedged against the cabin. Give it
-- time to make a real step towards each goal, including when it changes phase.
function Bay.stalled(rider: any, phase: string, distance: number, now: number): boolean
	if rider.walkPhase ~= phase or distance <= (rider.bestDistance or math.huge) - 0.5 then
		rider.walkPhase, rider.bestDistance, rider.progressAt = phase, distance, now
	end
	return now - rider.progressAt >= 8
end

function Bay.find(city: Instance, stop: any, door: Vector3, roadEdge: boolean?): Vector3?
	local torso = Vector3.new(1.9, 1.7, 1.9)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if roadEdge then { city, workspace.Terrain } else { city }
	params.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType, overlap.FilterDescendantsInstances =
		Enum.RaycastFilterType.Include, { city }
	overlap.RespectCanCollide = true
	local function accessible(spot: Vector3): Vector3?
		local ground = workspace:Raycast(spot + Vector3.yAxis * 1.6, -Vector3.yAxis * 4, params)
		if not ground then
			return nil
		end
		if roadEdge then
			if ground.Normal.Y < 0.85 or math.abs(ground.Position.Y - stop.Position.Y) > 1.5 then
				return nil
			end
		elseif ground.Instance.Name ~= "Platform" and ground.Instance.Name ~= "Sidewalk" then
			return nil
		end
		local floor = ground.Position
		local a = Vector3.new(door.X, floor.Y + 2.25, door.Z)
		local b = Vector3.new(floor.X, a.Y, floor.Z)
		if #workspace:GetPartBoundsInBox(CFrame.new(b), torso, overlap) > 0 then
			return nil
		end
		local across = b - a
		if
			across.Magnitude > 0.1
			and (
				workspace:Blockcast(CFrame.new(a), torso, across, params)
				or workspace:Blockcast(CFrame.new(b), torso, -across, params)
			)
		then
			return nil
		end
		return floor
	end
	if not roadEdge then
		local marked = accessible(stop.Position)
		if marked then
			return marked
		end
	end
	local along = stop.Along
	local offset = stop.Position - stop.Parking
	local side = offset - along * offset:Dot(along)
	local doorAt = (door - stop.Parking):Dot(along)
	local half = (if roadEdge then stop.PublicPlatform.PlatformLength else stop.BoardingLength) / 2
		- 2
	for _, shift in { 0, 4, -4, 8, -8, 12, -12 } do
		local spot = stop.Parking + side + along * math.clamp(doorAt + shift, -half, half)
		local clear = accessible(spot)
		if clear then
			return clear
		end
	end
	return if roadEdge then accessible(stop.Position) else nil
end
return Bay
