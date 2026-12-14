--!strict
-- A connected extension of the village lane grows only while occupied plots require it.
-- Both sidewalks and driveways lead back to the authored FerryRoad terminal.
local Street = {}
local F, V = CFrame.new, Vector3.new
local brown = Color3.fromRGB(144, 122, 99)
local function block(
	p: Instance,
	name: string,
	at: CFrame,
	size: Vector3,
	c: Color3,
	m: Enum.Material,
	collide: boolean
): BasePart
	local b = Instance.new("Part")
	b.Name, b.Size, b.CFrame, b.Anchored, b.CanCollide, b.CanTouch, b.Material, b.Color, b.Parent =
		name, size, at, true, collide, false, m, c, p
	return b
end
local function attach(p: BasePart, name: string, world: CFrame)
	local a = Instance.new("Attachment")
	a.Name, a.CFrame, a.Parent = name, p.CFrame:ToObjectSpace(world), p
end
-- Curves break the long views, with a turn back along a parallel street every 20 bays.
local function corner(step: number): Vector3
	if step == 0 then
		return Vector3.zero
	end
	local k = step - 1
	local row = math.floor(k / 21)
	local s = k % 21
	local x = if row % 2 == 0 then s else 20 - s
	return V(-65 - x * 81, 0, 37 - row * 168 + math.sin(x * 0.43) * 11)
end
function Street.new(cityRoot: Instance?, plots: Instance?): any
	local origin = plots and plots:GetAttribute("RuralRoadOrigin")
	local container: Folder? = nil
	local chunks, active = {}, {}
	local furthest = 0
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { workspace.Terrain }
	local function terrain(v: Vector3): Vector3
		local pos = (origin :: CFrame) * v
		local h = workspace:Raycast(pos + V(0, 80, 0), V(0, -200, 0), ray)
		return V(
			pos.X,
			if h and h.Material ~= Enum.Material.Water then h.Position.Y else pos.Y,
			pos.Z
		)
	end
	local function ribbon(
		parent: Instance,
		n: string,
		a: Vector3,
		b: Vector3,
		width: number,
		colour: Color3,
		mat: Enum.Material
	)
		local d = b - a
		return block(
			parent,
			n,
			CFrame.lookAt((a + b) / 2 + V(0, 0.12, 0), b + V(0, 0.12, 0)),
			V(width, 0.24, d.Magnitude),
			colour,
			mat,
			true
		)
	end
	local function ensure(through: number)
		if not container then
			local f = Instance.new("Folder")
			f.Name, f.Parent = "VillageHomeStreet", cityRoot
			container = f
		end
		for i = furthest + 1, through do
			local a, b = terrain(corner(i - 1)), terrain(corner(i))
			local partModel = Instance.new("Model")
			partModel.Name = "Lane" .. i
			partModel.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			ribbon(partModel, "Gravel", a, b, 17, brown, Enum.Material.Pebble)
			local side = (b - a).Unit:Cross(Vector3.yAxis)
			ribbon(
				partModel,
				"Walk",
				a + side * 11,
				b + side * 11,
				4.4,
				Color3.fromRGB(166, 154, 130),
				Enum.Material.Ground
			)
			partModel.Parent = container
			chunks[i] = partModel
		end
		furthest = math.max(furthest, through)
	end
	local api = {}
	function api.create(id: string): (BasePart?, Model?)
		if typeof(origin) ~= "CFrame" or not cityRoot then
			return nil, nil
		end
		local index = tonumber(id:match("^Rural(%d+)$"))
		if not index then
			return nil, nil
		end
		local pair = math.floor((index - 1) / 2)
		local path = pair + 2 + math.floor(pair / 20)
		ensure(path)
		active[id] = path
		local a, b = terrain(corner(path - 1)), terrain(corner(path))
		local mid = (a + b) / 2
		local side = (b - a).Unit:Cross(Vector3.yAxis) * (if index % 2 == 1 then 1 else -1)
		local seat = mid + side * 49
		local center = CFrame.lookAt(seat, V(mid.X, seat.Y, mid.Z)) * CFrame.Angles(0, math.pi, 0)
		local model = Instance.new("Model")
		model.Name = id
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local private = cityRoot:FindFirstChild("Private")
		local houses = private and private:FindFirstChild("CityV3")
		local donor = houses and houses:FindFirstChild("Night_house_wood_porch_001")
		assert(donor and donor:IsA("Model"), "Village house donor is unavailable")
		local house = donor:Clone()
		local hcf = center * F(-9, 0, -4)
		house:PivotTo(hcf)
		house.Name = "House"
		house.Parent = model
		for _, obj in house:GetDescendants() do
			if obj:IsA("ProximityPrompt") or obj:IsA("BaseScript") or obj:IsA("SurfaceGui") then
				obj:Destroy()
			end
		end
		local garage = center * F(15, 0, -1)
		local garden = center * F(-28, 0, 0)
		local frontage = center * V(15, 0, 39.2)
		local garageFace = garage * V(0, 0, 10.65)
		ribbon(
			model,
			"Driveway",
			garageFace,
			frontage,
			10.6,
			Color3.fromRGB(160, 148, 131),
			Enum.Material.Pavement
		)
		local westWalk = center * V(-9, 0, 39.2)
		-- Preserve the donor's own porch path; extend from its outermost end only.
		local pathPart = house:FindFirstChildWhichIsA("BasePart")
		for _, part in house:GetChildren() do
			if
				part:IsA("BasePart")
				and part.Material == Enum.Material.Concrete
				and part.Size.Y < 0.55
				and part.Size.Z > 8
			then
				pathPart = part
				break
			end
		end
		local walkwayZ = if pathPart and pathPart.Size.Y < 0.55
			then center:PointToObjectSpace(pathPart.Position).Z + pathPart.Size.Z / 2
			else 16
		if walkwayZ < 39 then
			ribbon(
				model,
				"FrontPath",
				center * V(-9, 0, walkwayZ),
				westWalk,
				4.8,
				Color3.fromRGB(174, 163, 144),
				Enum.Material.Pavement
			)
		end
		for _, v in
			{
				{ -36, -24, 35, -24 },
				{ -36, -24, -36, 30 },
				{ 35, -24, 35, 30 },
				{ -36, 30, -13, 30 },
				{ -4, 30, 8.5, 30 },
				{ 21.5, 30, 35, 30 },
			}
		do
			local pa, pb = center * V(v[1], 0, v[2]), center * V(v[3], 0, v[4])
			local len = (pb - pa).Magnitude
			local edge = CFrame.lookAt((pa + pb) / 2, pb)
			for _, h in { 1.1, 2.3 } do
				block(
					model,
					"FenceRail",
					edge * F(0, h, 0),
					V(0.17, 0.24, len),
					brown,
					Enum.Material.Wood,
					false
				)
			end
			for j = 0, math.floor(len / 2.0) do
				block(
					model,
					"Picket",
					edge * F(0, 1.53, -len / 2 + j * len / math.max(1, math.floor(len / 2.0))),
					V(0.27, 3.06, 0.78),
					Color3.fromRGB(151, 161, 140),
					Enum.Material.Wood,
					true
				)
			end
		end
		local site = block(
			model,
			id,
			hcf * F(0, 0.03, 16.9),
			V(0.3, 0.3, 0.3),
			brown,
			Enum.Material.Wood,
			false
		)
		site.Transparency, site.CanQuery, site.CastShadow = 1, false, false
		attach(site, "Garage", garage)
		attach(site, "Garden", garden)
		attach(site, "VehicleBay", garage * F(0, 0, 18.5) * CFrame.Angles(0, math.pi, 0))
		model.Parent = container
		return site, model
	end
	function api.release(id: string)
		active[id] = nil
		local keep = 0
		for _, used in active do
			keep = math.max(keep, used)
		end
		for i = furthest, keep + 1, -1 do
			if chunks[i] then
				chunks[i]:Destroy()
				chunks[i] = nil
			end
		end
		furthest = keep
		if keep == 0 and container then
			container:Destroy()
			container = nil
		end
	end
	return api
end
return Street
