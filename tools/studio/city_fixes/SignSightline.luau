--!strict
local Geometry = require(script.Parent.FacadeGeometry)
local Sightline = {}

function Sightline.clear(parts: { MeshPart }, frame: CFrame, size: Vector3, floor: number): boolean
	for _, side in { 0, -7, 7 } do
		local stand = frame.Position + frame.ZVector * 30 + frame.RightVector * side
		local eye = Vector3.new(stand.X, floor + 5.5, stand.Z)
		for _, x in { 0, -0.43, 0.43 } do
			for _, y in { 0, -0.34, 0.34 } do
				local delta = frame:PointToWorldSpace(Vector3.new(size.X * x, size.Y * y, 0.03))
					- eye
				if Geometry.ray(parts, eye, delta.Unit, delta.Magnitude - 0.14) then
					return false
				end
			end
		end
	end
	return true
end

-- Search the actual surface around a sign for an unobstructed attachment point;
-- rays from both sides of the street catch pilasters crossing just part of the lettering.
function Sightline.fit(parts: { MeshPart }, carrier: BasePart, floor: number): CFrame?
	local prior = carrier.CFrame
	local size = carrier.Size
	if Sightline.clear(parts, prior, size, floor) then
		return prior
	end
	local best, score = nil, math.huge
	local out = prior.ZVector
	for _, x in { 0, -2.0, 2.0, -4.0, 4.0, -7, 7, -11, 11, -15, 15 } do
		for _, y in { 0, 1.2, -1.2, 2.6, -2.6, 4.2, -4.2, 6.5 } do
			local seed = prior:PointToWorldSpace(Vector3.new(x, y, 0))
			if seed.Y - size.Y / 2 < floor + 4.0 then
				continue
			end
			local hit = Geometry.ray(parts, seed + out * 28, -out, 65)
			if not hit then
				continue
			end
			for _, bracket in { 0.16, 0.36 } do
				local cf = prior.Rotation + (hit.position + out * bracket)
				local cost = math.abs(x) * 0.6
					+ math.abs(y) * 0.80
					+ math.abs((cf.Position - prior.Position):Dot(out)) * 0.35
					+ bracket
				if cost < score and Sightline.clear(parts, cf, size, floor) then
					best, score = cf, cost
				end
			end
		end
	end
	return best
end
return Sightline
