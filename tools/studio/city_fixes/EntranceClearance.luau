--!strict
local Cleanup = require(script.Parent.SignCleanup)
local Clearance = {}

-- Partition a box into disjoint boxes around the entrance. The solid behind the
-- visible door remains closed. Only old collider boxes on this same lot may be cut.
local function cutBoxes(model: Model, front: CFrame, distance: number, archive: Instance): number
	local root = model:FindFirstChild("Colliders")
	if not root then
		return 0
	end
	local change = 0
	for _, p in root:GetDescendants() do
		if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block or not p.CanCollide then
			continue
		end
		local half = p.Size / 2
		local lo = half
		local hi = -half
		for _, x in { -2.3, 2.3 } do
			for _, y in { 0.40, 7.5 } do
				for _, z in { -0.04, distance } do
					local v =
						p.CFrame:PointToObjectSpace(front:PointToWorldSpace(Vector3.new(x, y, z)))
					lo = lo:Min(v)
					hi = hi:Max(v)
				end
			end
		end
		lo = lo:Max(-half)
		hi = hi:Min(half)
		if math.min(hi.X - lo.X, hi.Y - lo.Y, hi.Z - lo.Z) < 0.015 then
			continue
		end
		local function piece(a: Vector3, b: Vector3)
			local s = b - a
			if math.min(s.X, s.Y, s.Z) < 0.02 then
				return
			end
			local copy = p:Clone()
			copy.Name = "COL_Porch"
			copy.Size = s
			copy.CFrame = p.CFrame * CFrame.new((a + b) / 2)
			copy:SetAttribute("EntranceCut", true)
			copy.Parent = p.Parent
		end
		piece(-half, Vector3.new(lo.X, half.Y, half.Z))
		piece(Vector3.new(hi.X, -half.Y, -half.Z), half)
		piece(Vector3.new(lo.X, -half.Y, -half.Z), Vector3.new(hi.X, lo.Y, half.Z))
		piece(Vector3.new(lo.X, hi.Y, -half.Z), Vector3.new(hi.X, half.Y, half.Z))
		piece(Vector3.new(lo.X, lo.Y, -half.Z), Vector3.new(hi.X, hi.Y, lo.Z))
		piece(Vector3.new(lo.X, lo.Y, hi.Z), Vector3.new(hi.X, hi.Y, half.Z))
		Cleanup.put(p, archive)
		change += 1
	end
	return change
end
function Clearance.open(model: Model, front: CFrame, archive: Instance): number
	return cutBoxes(model, front, 9.5, archive)
end

-- The café has a deep projecting canopy. Its imported box closes the walkway underneath.
function Clearance.walkway(model: Model, front: CFrame, archive: Instance): number
	local path = model:FindFirstChild("Подход")
	if not path or not path:IsA("BasePart") then
		return 0
	end
	local a = front:PointToWorldSpace(Vector3.new(0, 0, 2.50))
	local delta = (path.Position - a) * Vector3.new(1, 0, 1)
	if delta.Magnitude < 0.5 then
		return 0
	end
	local corridor = CFrame.lookAt(a, a - delta.Unit)
	return cutBoxes(model, corridor, 2 * delta.Magnitude, archive)
end

return Clearance
