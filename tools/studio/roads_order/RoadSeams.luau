--!strict
-- Repair only the ray-sized joins in the straight tram avenue found in the native pavement survey.
local Seams = {}
local columns =
	{ -1959, -1792, -1706, -1226, -751, -512, -341, 173, 409, 768, 859, 1349, 2048, 2329 }
local lanes = { { -726.9, -703.1 }, { -664.9, -641.1 } }
function Seams.install(city: Instance): number
	assert(not game:GetService("RunService"):IsRunning(), "Установка только в Edit")
	local asphalt = city.Roads.CityV3.Asphalt
	local existing = asphalt:FindFirstChild("SupportedTramJoins")
	if existing then
		return #existing:GetChildren()
	end
	local ray = RaycastParams.new()
	ray.FilterType, ray.FilterDescendantsInstances, ray.RespectCanCollide =
		Enum.RaycastFilterType.Include, { asphalt }, true
	local function top(x: number, z: number): number?
		local result = workspace:Raycast(Vector3.new(x, 8, z), Vector3.new(0, -12, 0), ray)
		return if result then result.Position.Y else nil
	end
	local seams = Instance.new("Folder")
	seams.Name = "SupportedTramJoins"
	for _, x in columns do
		for _, lane in lanes do
			local a: number? = nil
			local function close(z: number)
				if a == nil then
					return
				end
				local p = Instance.new("Part")
				p.Name = "AsphaltSubgrade"
				p.Size = Vector3.new(0.38, 0.16, z - a)
				p.CFrame = CFrame.new(x, 0.66, (a + z) / 2)
				p.Anchored, p.CanTouch, p.CastShadow = true, false, false
				p.Color, p.Material = Color3.fromRGB(69, 69, 69), Enum.Material.Asphalt
				p.Parent = seams
				a = nil
			end
			local cells = math.ceil((lane[2] - lane[1]) / 0.32)
			for i = 0, cells - 1 do
				local z = lane[1] + (lane[2] - lane[1]) * (i + 0.5) / cells
				local edge = lane[1] + (lane[2] - lane[1]) * i / cells
				local left, right = top(x - 0.2, z), top(x + 0.2, z)
				if
					not top(x, z)
					and left
					and right
					and math.abs(left - 0.8) < 0.01
					and math.abs(right - 0.8) < 0.01
				then
					a = a or edge
				else
					close(edge)
				end
			end
			close(lane[2])
		end
	end
	seams.Parent = asphalt
	return #seams:GetChildren()
end
return Seams
