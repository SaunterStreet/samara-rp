--!strict
-- Edit installation. Reuses the exact reviewed retail models already in the city.
local Frontages = {}
local function terrace(): Model
	local model = Instance.new("Model")
	model.Name = "CafeTables"
	local function part(name: string, size: Vector3, cf: CFrame, col: string, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = name, true, false, false, false
		p.Size, p.CFrame, p.Color, p.Material = size, cf, Color3.fromHex(col), Enum.Material.Wood
		if shape then
			p.Shape = shape
		end
		p.Parent = model
		return p
	end
	for n, at in { Vector3.new(-3.4, 0, 0), Vector3.new(3.5, 0, 0.65) } do
		local base = CFrame.new(at) * CFrame.Angles(0, math.rad(n * 26), 0)
		part(
			"Tabletop",
			Vector3.new(0.22, 3.4, 3.4),
			base * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.pi / 2),
			"AF855D",
			Enum.PartType.Cylinder
		)
		part("TableLeg", Vector3.new(0.32, 2.4, 0.32), base * CFrame.new(0, 1.2, 0), "374D45")
		for _, side in { -1, 1 } do
			local chair = base * CFrame.new(side * 2.3, 0, 0.2 * side)
			part("Seat", Vector3.new(1.7, 0.28, 1.7), chair * CFrame.new(0, 1.25, 0), "B68D64")
			part(
				"Back",
				Vector3.new(0.22, 1.25, 1.7),
				chair * CFrame.new(side * 0.72, 1.95, 0),
				"647C6B"
			)
			for _, z in { -0.54, 0.54 } do
				part(
					"SeatSupport",
					Vector3.new(0.85, 1.15, 0.18),
					chair * CFrame.new(0, 0.56, z),
					"374D45"
				)
			end
		end
	end
	local cf = CFrame.new(-2, 0, -1.5)
	part("Parasol", Vector3.new(0.22, 6.6, 0.22), cf * CFrame.new(0, 3.3, 0), "725D46")
	part(
		"Shade",
		Vector3.new(6.5, 0.84, 6.5),
		cf * CFrame.new(0, 6.55, 0),
		"CE926A",
		Enum.PartType.Ball
	)
	return model
end
function Frontages.install(city: Instance, planner: any): string
	assert(not game:GetService("RunService"):IsRunning(), "Edit only")
	local name = "CentralFrontages"
	if city:FindFirstChild(name) then
		return "Already installed"
	end
	local retail = assert(city:FindFirstChild("StreetRetail"))
	local sources = Instance.new("Folder")
	for _, id in { "MarketAwnings", "QuayKiosk", "MarketPizzaBoard", "EstatePhoneBoard" } do
		local m = retail:FindFirstChild(id)
		if m then
			m:Clone().Parent = sources
		end
	end
	terrace().Parent = sources
	-- Points on different streets. The planner samples both verges, checks the complete
	-- footprint, entrances and collisions and skips a site if neither verge fits.
	local coords = {
		{ "CafeTerrace", "CafeTables", 490, -259, -98, 24, 1, 16, 1, -8 },
		{ "MarketCart", "MarketAwnings", 158, 278, 36, 264, -1, 29, 0.86, 8 },
		{ "StationKiosk", "QuayKiosk", -889, 140, 170, 0, -1, 25, 0.84, 4 },
		{ "StationTerrace", "CafeTables", -1050, 146, 172, 0, 1, 18, 0.96, 13 },
		{ "BusinessPhones", "EstatePhoneBoard", 1085, -371, 0, 110, 1, 24, 0.92, -11 },
		{ "SquareLunch", "MarketPizzaBoard", 382, -266, 110, -36, 1, 21, 0.91, 15 },
		{ "WestNewsstand", "QuayKiosk", -1430, -731, 180, 0, 1, 23, 0.84, -6 },
		{ "AvenueSeating", "CafeTables", 842, 413, 95, -11, 1, 24, 1.04, 18 },
		{ "NorthMarket", "MarketAwnings", 150, -584, 3, 150, -1, 24, 0.83, -7 },
	}
	local sites = {}
	for _, r in coords do
		if sources:FindFirstChild(r[2]) then
			table.insert(
				sites,
				{
					id = r[1],
					source = r[2],
					x = r[3],
					z = r[4],
					dx = r[5],
					dz = r[6],
					side = r[7],
					offset = r[8],
					scale = r[9],
					turn = r[10],
					front = if string.find(r[2], "Board") then "-X" else "+Z",
					optional = true,
				}
			)
		end
	end
	local rows = planner.plan(city, sources, sites, name)
	assert(#rows > 0, "No clear retail sites")
	local group = Instance.new("Folder")
	group.Name = name
	local receipt = {}
	for _, r in rows do
		local m = r.source:Clone()
		m.Name = r.cfg.id
		m:ScaleTo(m:GetScale() * r.cfg.scale)
		local from = m:GetBoundingBox()
		m:PivotTo(r.cf * from:ToObjectSpace(m:GetPivot()))
		m.Parent = group
		table.insert(receipt, m.Name)
	end
	group.Parent = city
	sources:Destroy()
	return table.concat(receipt, ", ")
end
return Frontages
