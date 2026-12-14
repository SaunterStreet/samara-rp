--!strict

-- Static extension of the accepted three-level Volga quay. The historical core
-- remains owned by QuayFactory; only the two new coast intervals are built here.
local Layout = require(game:GetService("ReplicatedStorage").Shared.world.ProductionLayout)
local Meshes = require(script.Parent.MeshLibrary)
local Waterfront = {}

local STONE = Color3.fromRGB(146, 148, 137)
local PAVING = Color3.fromRGB(201, 191, 170)
local SAND = Color3.fromRGB(192, 179, 143)
local METAL = Color3.fromRGB(54, 68, 67)
local STAIRS = { -990, -760, 760, 990 }

local function v2(raw: { number }): Vector2
	return Vector2.new(raw[1], raw[2])
end

local function coastFrame(x: number, coreSide: boolean?): CFrame
	local source = Layout.Coast
	for i = 2, #source do
		local a, b = v2(source[i - 1]), v2(source[i])
		local isCore = a.X >= Layout.CoreMin[1] and b.X <= Layout.CoreMax[1]
		if x >= a.X - 0.001 and x <= b.X + 0.001 and (coreSide == nil or isCore == coreSide) then
			local t = math.clamp((x - a.X) / (b.X - a.X), 0, 1)
			local p = a:Lerp(b, t)
			local delta = b - a
			return CFrame.new(p.X, 0, p.Y) * CFrame.Angles(0, -math.atan2(delta.Y, delta.X), 0)
		end
	end
	error("Missing production coast interval at " .. x)
end

function Waterfront.create(parent: Model): Model
	assert(
		not parent:FindFirstChild("ProductionWaterfront"),
		"Production waterfront already created"
	)
	local model = Instance.new("Model")
	model.Name, model.Parent = "ProductionWaterfront", parent
	local counts =
		{ Parts = 0, MeshModels = 0, RailingRuns = 0, StairFlights = 0, Seats = 0, Trees = 0 }
	local coastLength = 0
	local function block(
		name: string,
		size: Vector3,
		frame: CFrame,
		color: Color3,
		material: Enum.Material?,
		collide: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
		p.Material = material or Enum.Material.Concrete
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch =
			true, collide ~= false, collide ~= false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		counts.Parts += 1
		if counts.Parts % 25 == 0 then
			task.wait()
		end
		return p
	end
	local function mesh(name: string, frame: CFrame, scale: (number | Vector3)?): Model
		local result = Meshes.place(name, model, frame, scale)
		counts.MeshModels += 1
		if counts.MeshModels % 25 == 0 then
			task.wait()
		end
		return result
	end
	local function railBar(name: string, a: Vector3, b: Vector3, height: number, depth: number)
		local length = (b - a).Magnitude
		if length < 0.01 then
			return
		end
		block(
			name,
			Vector3.new(depth, height, length),
			CFrame.lookAt((a + b) / 2, b),
			METAL,
			Enum.Material.Metal
		)
	end
	local function railing(frame: CFrame, width: number)
		mesh("Railing", frame, Vector3.new(width / 12, 0.7, 1))
		-- The actual Railing export has continuous bars at local heights1 and3.4.
		-- These thin physical bars match those solids, never a full-height plane.
		for _, y in { 0.7, 2.38 } do
			local p = block(
				"ModeledRailingBar",
				Vector3.new(width, 0.105, 0.15),
				frame * CFrame.new(0, y, 0),
				METAL,
				Enum.Material.Metal
			)
			p.Transparency = 1
			p:SetAttribute("CollisionProxy", true)
		end
		for _, x in { -width / 2, width / 2 } do
			local p = block(
				"ModeledRailingPost",
				Vector3.new(0.18, 3.15, 0.18),
				frame * CFrame.new(x, 1.575, 0),
				METAL,
				Enum.Material.Metal
			)
			p.Transparency = 1
			p:SetAttribute("CollisionProxy", true)
		end
		counts.RailingRuns += 1
	end
	Meshes.prepareAll({ "Railing", "LindenTree", "BushCluster", "CourtyardSet", "StreetLantern" })

	for i = 2, #Layout.Coast do
		local a, b = v2(Layout.Coast[i - 1]), v2(Layout.Coast[i])
		if a.X >= Layout.CoreMin[1] and b.X <= Layout.CoreMax[1] then
			continue
		end
		local delta = b - a
		coastLength += delta.Magnitude
		local cuts = { 0, 1 }
		local courses = math.ceil(delta.Magnitude / 24)
		for j = 1, courses - 1 do
			table.insert(cuts, j / courses)
		end
		for _, x in STAIRS do
			if x > a.X and x < b.X then
				local t = (x - a.X) / delta.X
				for _, side in { -1, 1 } do
					table.insert(cuts, t + side * 8 / delta.Magnitude)
				end
			end
		end
		table.sort(cuts)
		for j = 2, #cuts do
			local t0, t1 = cuts[j - 1], cuts[j]
			if t1 - t0 < 0.0001 then
				continue
			end
			local p = a:Lerp(b, (t0 + t1) / 2)
			local width = delta.Magnitude * (t1 - t0)
			local f = CFrame.new(p.X, 0, p.Y) * CFrame.Angles(0, -math.atan2(delta.Y, delta.X), 0)
			block(
				"OuterBeach",
				Vector3.new(width, 0.6, 18),
				f * CFrame.new(0, -10.1, 0),
				SAND,
				Enum.Material.Sand
			)
			-- A real sloping solid reaches below the -11 water surface, rather
			-- than ending the sand on a vertical ledge above the water.
			local run, rise, thickness = 12, 1.5, 0.6
			block(
				"SandWaterSlope",
				Vector3.new(width, thickness, math.sqrt(run * run + rise * rise)),
				f
					* CFrame.new(0, -10.55, -15)
					* CFrame.Angles(-math.atan2(rise, run), 0, 0)
					* CFrame.new(0, -thickness / 2, 0),
				SAND,
				Enum.Material.Sand
			)
			local opening = false
			for _, x in STAIRS do
				local t = (x - a.X) / delta.X
				if t > 0 and t < 1 and math.abs((t0 + t1) / 2 - t) * delta.Magnitude < 7.999 then
					opening = true
				end
			end
			if not opening then
				block(
					"OuterLowerPromenade",
					Vector3.new(width, 3.9, 12),
					f * CFrame.new(0, -8.45, 10),
					PAVING
				)
				block(
					"OuterMiddlePromenade",
					Vector3.new(width, 7.2, 12),
					f * CFrame.new(0, -6.8, 22),
					PAVING
				)
				block(
					"OuterUpperPromenade",
					Vector3.new(width, 10.58, 20),
					f * CFrame.new(0, -5.11, 38),
					PAVING
				)
				for _, wall in { { 4, -8.3, 3.5 }, { 16, -5, 3.8 }, { 28, -1.55, 3.5 } } do
					block(
						"OuterRetainingStone",
						Vector3.new(width, wall[3], 0.7),
						f * CFrame.new(0, wall[2], wall[1]),
						STONE
					)
				end
				railing(f * CFrame.new(0, 0.2, 28), width)
			end
		end
	end

	for _, x in STAIRS do
		local f = coastFrame(x, false)
		local function flight(start: number, y: number, rise: number, steps: number)
			for step = 1, steps do
				local top = y + rise * step / steps
				block(
					"OuterGraniteStep",
					Vector3.new(16, top + 10.4, 1.1),
					f * CFrame.new(0, (top - 10.4) / 2, start + step - 0.5),
					STONE
				)
			end
			for _, side in { -1, 1 } do
				local from = (f * CFrame.new(side * 8, y + 2.6, start)).Position
				local to = (f * CFrame.new(side * 8, y + rise + 2.6, start + steps)).Position
				railBar("OuterStairHandrail", from, to, 0.12, 0.12)
				for _, pos in { from, to } do
					block(
						"OuterStairPost",
						Vector3.new(0.12, 2.6, 0.12),
						CFrame.new(pos - Vector3.new(0, 1.3, 0)),
						METAL,
						Enum.Material.Metal
					)
				end
			end
			counts.StairFlights += 1
		end
		flight(0, -9.8, 3.3, 8)
		block("OuterLowerLanding", Vector3.new(24, 0.5, 6), f * CFrame.new(0, -6.75, 11), PAVING)
		flight(13, -6.5, 3.3, 8)
		block("OuterMiddleLanding", Vector3.new(24, 0.5, 2), f * CFrame.new(0, -3.45, 22), PAVING)
		-- Finish at inland offset30.5, before the ground begins at shore+31.
		-- Copying the old34.5 run here would bury the last steps in the new land.
		flight(22.5, -3.2, 3.38, 8)
		block("OuterUpperLanding", Vector3.new(24, 0.5, 10), f * CFrame.new(0, -0.07, 35.5), PAVING)
		block(
			"OuterLandingConnection",
			Vector3.new(16, 0.5, 8),
			f * CFrame.new(0, -0.07, 44),
			PAVING
		)
	end

	-- The two coast tangents differ at each core seam. Short visible paving
	-- panels join both normals; the old QuayFactory objects are never edited.
	for _, x in { Layout.CoreMin[1], Layout.CoreMax[1] } do
		local f, old = coastFrame(x, false), coastFrame(x, true)
		local shoreZ = f.Position.Z
		for _, layer in
			{
				{ 0, -10.1, 18, 0.6 },
				{ 10, -8.45, 12, 3.9 },
				{ 22, -6.8, 12, 7.2 },
				{ 38, -5.11, 20, 10.58 },
			}
		do
			block(
				"CoreQuaySeamPaving",
				Vector3.new(12, layer[4], layer[3]),
				CFrame.new(x, layer[2], shoreZ + layer[1]),
				if layer[1] == 0 then SAND else PAVING,
				if layer[1] == 0 then Enum.Material.Sand else Enum.Material.Concrete
			)
		end
		for _, y in { 0.9, 2.58 } do
			railBar(
				"VisibleSeamRailingJoin",
				(f * CFrame.new(0, y, 28)).Position,
				(old * CFrame.new(0, y, 28)).Position,
				0.105,
				0.15
			)
		end
	end

	for _, x in { Layout.Min[1], Layout.Max[1] } do
		local frame = coastFrame(x, false)
			* CFrame.new(0, 0.2, 38)
			* CFrame.Angles(0, math.pi / 2, 0)
		railing(frame, 20)
	end
	for _, x in { -1090, -880, -650, 650, 880, 1090 } do
		local f = coastFrame(x, false)
		local frame = f * CFrame.new(0, 0.2, 40) * CFrame.Angles(0, math.pi, 0)
		local bench = mesh("CourtyardSet", frame, 0.8)
		bench.Name = "OuterQuayBench"
		-- Exact physical seat/back bounds follow the authored furniture's slats.
		local seat = block(
			"BenchSeatSlats",
			Vector3.new(6.72, 0.128, 1.632),
			frame * CFrame.new(0, 1.296, 0.008),
			METAL,
			Enum.Material.Wood
		)
		seat.Transparency = 1
		seat:SetAttribute("CollisionProxy", true)
		local back = block(
			"BenchBackSlats",
			Vector3.new(6.72, 0.896, 0.112),
			frame * CFrame.new(0, 2.08, -0.984),
			METAL,
			Enum.Material.Wood
		)
		back.Transparency = 1
		back:SetAttribute("CollisionProxy", true)
		for _, side in { -1, 1 } do
			local place = Instance.new("Seat")
			place.Name, place.Size = "QuaySeat", Vector3.new(1.8, 0.16, 1.3)
			place.CFrame = frame * CFrame.new(side * 1.7, 1.4, 0.008) * CFrame.Angles(0, math.pi, 0)
			place.Anchored, place.Transparency, place.CanCollide, place.CanQuery =
				true, 1, false, false
			place:SetAttribute("FurnitureSeat", true)
			place.Parent = bench
			counts.Seats += 1
		end
		mesh("StreetLantern", f * CFrame.new(13, 0, 43), 0.8)
	end
	for _, x in { -1060, -910, -660, 660, 910, 1060 } do
		local f = coastFrame(x, false)
		for _, row in { { -5, 57, 0.8 }, { 8, 66, 0.65 } } do
			local frame = f * CFrame.new(row[1], 0, row[2])
			mesh("LindenTree", frame, row[3])
			local trunk = block(
				"VisibleTreeTrunk",
				Vector3.new(0.7, 4.2, 0.7) * row[3],
				frame * CFrame.new(0, 2.1 * row[3], 0),
				METAL,
				Enum.Material.Wood
			)
			trunk.Transparency = 1
			trunk:SetAttribute("CollisionProxy", true)
			counts.Trees += 1
		end
		mesh("BushCluster", f * CFrame.new(4, 0, 53), 0.8)
	end
	for _, x in { -1080, 1030 } do
		local f = coastFrame(x, false)
		local from = f.Position.Z + 46
		local to = -179.5
		block(
			"OuterQuayStreetWalk",
			Vector3.new(8, 0.15, to - from + 0.1),
			CFrame.new(x, 0.105, (from + to) / 2),
			PAVING,
			Enum.Material.Pavement
		)
	end
	for name, count in counts do
		model:SetAttribute(name, count)
	end
	model:SetAttribute("NewCoastLengthStuds", coastLength)
	model:SetAttribute("NewCoastHorizontalSpanStuds", 1120)
	model:SetAttribute("UpperWalkTopY", 0.18)
	model:SetAttribute("BeachTopY", -9.8)
	model:SetAttribute("SandSlopeWaterEndY", -11.3)
	model:SetAttribute("StairTopInlandOffset", 30.5)
	model:SetAttribute("CoreObjectsModified", false)
	model:SetAttribute(
		"Acceptance",
		"Static geometry built; native seams, stairs and seating require verification"
	)
	return model
end

return Waterfront
