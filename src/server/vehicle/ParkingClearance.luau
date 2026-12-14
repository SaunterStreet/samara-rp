--!strict
local Clearance = {}

function Clearance.open(frame: CFrame, overlap: OverlapParams, ray: RaycastParams): boolean
	local floor = workspace:Raycast(frame.Position, -Vector3.yAxis * 8, ray)
	if not floor or floor.Normal.Y < 0.9 or floor.Material == Enum.Material.Water then
		return false
	end
	for _, part in
		workspace:GetPartBoundsInBox(frame * CFrame.new(0, 1, 0), Vector3.new(11, 5, 22), overlap)
	do
		if part.CanCollide then
			return false
		end
	end
	return true
end

return Clearance
