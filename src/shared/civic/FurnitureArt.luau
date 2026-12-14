--!strict
-- Geometry shared by private rooms and their furniture catalogue thumbnails.
local M = Enum.Material
local function C(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WOOD, DWOOD, WHITE, DGREY, METAL =
	C(140, 96, 62), C(96, 64, 42), C(236, 234, 228), C(70, 72, 76), C(170, 174, 178)

local function kitFor(room: Model)
	local origin = room:FindFirstChild("Origin")
	local base = origin and CFrame.new(origin.Position) or room:GetPivot()
	local model = Instance.new("Model")
	model.Name = "Furniture"
	model.Parent = room
	local K = {}
	local function at(x, y, z, rot)
		return base * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rot or 0), 0)
	end
	local function L(b, x, y, z)
		return b * CFrame.new(x, y, z)
	end
	local function box(name, size, cf, color, mat, collide)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Size, p.CFrame = name, true, size, cf
		p.Color, p.Material = color or WOOD, mat or M.SmoothPlastic
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CanCollide = collide ~= false
		p.CanTouch = false
		p.CastShadow = size.Magnitude > 3
		p.Parent = model
		return p
	end
	K.at, K.box = at, box

	function K.bed(x, z, rot, blanket)
		local b = at(x, 0, z, rot)
		box("BedFrame", Vector3.new(4.2, 1.2, 7.4), L(b, 0, 0.6, 0), DWOOD, M.Wood)
		box("Mattress", Vector3.new(3.9, 0.6, 7), L(b, 0, 1.5, 0), WHITE, M.Fabric, false)
		box(
			"Blanket",
			Vector3.new(4.0, 0.25, 4.6),
			L(b, 0, 1.85, 1.1),
			blanket or C(92, 120, 168),
			M.Fabric,
			false
		)
		box(
			"Pillow",
			Vector3.new(3, 0.45, 1.3),
			L(b, 0, 1.95, -2.7),
			C(245, 242, 236),
			M.Fabric,
			false
		)
		box("Headboard", Vector3.new(4.2, 3.2, 0.3), L(b, 0, 1.6, -3.75), DWOOD, M.Wood)
	end
	function K.wardrobe(x, z, rot, w, col)
		w = w or 4
		local b = at(x, 0, z, rot)
		box("Wardrobe", Vector3.new(w, 7.5, 2), L(b, 0, 3.75, 0), col or WOOD, M.Wood)
		box("WardrobeSeam", Vector3.new(0.08, 7, 0.05), L(b, 0, 3.8, 1.02), DWOOD, M.Wood, false)
		for _, s in { -1, 1 } do
			box(
				"Handle",
				Vector3.new(0.12, 0.8, 0.12),
				L(b, s * 0.35, 3.8, 1.08),
				METAL,
				M.Metal,
				false
			)
		end
	end
	function K.shelf(x, z, rot, w, h)
		w, h = w or 4, h or 6
		local b = at(x, 0, z, rot)
		box("ShelfBack", Vector3.new(w, h, 0.2), L(b, 0, h / 2, -0.6), DWOOD, M.Wood)
		for _, s in { -1, 1 } do
			box(
				"ShelfSide",
				Vector3.new(0.2, h, 1.4),
				L(b, s * (w / 2 - 0.1), h / 2, 0),
				DWOOD,
				M.Wood
			)
		end
		local cols = {
			C(170, 60, 50),
			C(60, 90, 150),
			C(210, 170, 60),
			C(70, 130, 80),
			C(120, 80, 140),
			C(230, 230, 220),
		}
		local R = Random.new(math.floor(x * 7 + z * 13))
		for lv = 0, math.floor(h / 1.5) - 1 do
			local y = 0.2 + lv * 1.5
			box("ShelfBoard", Vector3.new(w - 0.3, 0.15, 1.3), L(b, 0, y, 0), WOOD, M.Wood, false)
			local cx = -w / 2 + 0.4
			while cx < w / 2 - 0.6 do
				local bw, bh = R:NextNumber(0.25, 0.5), R:NextNumber(0.8, 1.2)
				if R:NextNumber() < 0.85 then
					box(
						"Book",
						Vector3.new(bw, bh, 0.9),
						L(b, cx + bw / 2, y + 0.08 + bh / 2, 0),
						cols[R:NextInteger(1, #cols)],
						M.SmoothPlastic,
						false
					)
				end
				cx += bw + 0.05
			end
		end
	end
	function K.table(x, z, rot, w, d, h, col)
		w, d, h = w or 5, d or 3, h or 2.6
		local b = at(x, 0, z, rot)
		box("TableTop", Vector3.new(w, 0.25, d), L(b, 0, h, 0), col or WOOD, M.Wood)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				box(
					"TableLeg",
					Vector3.new(0.25, h, 0.25),
					L(b, sx * (w / 2 - 0.3), h / 2, sz * (d / 2 - 0.3)),
					DWOOD,
					M.Wood,
					false
				)
			end
		end
	end
	-- rot 0: сидят лицом к −Z
	function K.chair(x, z, rot, col)
		local b = at(x, 0, z, rot)
		col = col or WOOD
		box("ChairSeat", Vector3.new(1.6, 0.2, 1.6), L(b, 0, 1.6, 0), col, M.Wood)
		box("ChairBack", Vector3.new(1.6, 1.8, 0.2), L(b, 0, 2.6, 0.75), col, M.Wood, false)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				box(
					"ChairLeg",
					Vector3.new(0.18, 1.5, 0.18),
					L(b, sx * 0.65, 0.75, sz * 0.65),
					DWOOD,
					M.Wood,
					false
				)
			end
		end
	end
	function K.rug(x, z, w, d, col, rot)
		box(
			"Rug",
			Vector3.new(w, 0.06, d),
			at(x, 0.08, z, rot),
			col or C(150, 60, 60),
			M.Fabric,
			false
		)
		box(
			"RugBorder",
			Vector3.new(w + 0.5, 0.05, d + 0.5),
			at(x, 0.06, z, rot),
			C(80, 40, 40),
			M.Fabric,
			false
		)
	end
	function K.picture(x, y, z, rot, w, h, col)
		w, h = w or 3, h or 2.2
		local b = at(x, y, z, rot)
		box("Frame", Vector3.new(w, h, 0.15), b, DWOOD, M.Wood, false)
		box(
			"Canvas",
			Vector3.new(w - 0.4, h - 0.4, 0.06),
			L(b, 0, 0, 0.08),
			col or C(120, 160, 190),
			M.SmoothPlastic,
			false
		)
		box(
			"CanvasSun",
			Vector3.new((w - 0.4) * 0.3, (h - 0.4) * 0.3, 0.07),
			L(b, w * 0.15, h * 0.12, 0.09),
			C(240, 200, 110),
			M.SmoothPlastic,
			false
		)
		box(
			"CanvasHill",
			Vector3.new(w - 0.4, (h - 0.4) * 0.35, 0.07),
			L(b, 0, -(h - 0.4) * 0.32, 0.09),
			C(90, 140, 80),
			M.SmoothPlastic,
			false
		)
	end
	function K.lamp(x, z, lit: boolean?)
		local b = at(x, 0, z)
		box("LampBase", Vector3.new(1, 0.2, 1), L(b, 0, 0.1, 0), DGREY, M.Metal, false)
		box("LampPole", Vector3.new(0.15, 5, 0.15), L(b, 0, 2.6, 0), DGREY, M.Metal, false)
		local s = box(
			"LampShade",
			Vector3.new(1.5, 1.1, 1.5),
			L(b, 0, 5.4, 0),
			C(240, 225, 190),
			M.Fabric,
			false
		)
		if lit == false then
			return
		end
		local l = Instance.new("PointLight")
		l.Brightness, l.Range, l.Color, l.Shadows = 0.8, 16, C(255, 214, 160), false
		l.Parent = s
	end
	local ceilingY = 10
	do
		local c = room:FindFirstChild("Fixture_Ceiling_1")
		if c and c:IsA("BasePart") then
			ceilingY = c.Position.Y - base.Position.Y - c.Size.Y / 2 - 0.12
		end
	end
	function K.ceilingLight(x, z, w)
		local p = box(
			"CeilLight",
			Vector3.new(w or 4, 0.2, 1.2),
			at(x, ceilingY, z),
			C(255, 250, 235),
			M.Neon,
			false
		)
		p.CastShadow = false
		local l = Instance.new("PointLight")
		l.Brightness, l.Range, l.Color = 0.7, 20, C(255, 240, 215)
		l.Parent = p
	end
	function K.tv(x, z, rot)
		local b = at(x, 0, z, rot)
		box("TVStand", Vector3.new(5, 1.8, 1.6), L(b, 0, 0.9, 0), DWOOD, M.Wood)
		box(
			"TV",
			Vector3.new(3.6, 2.2, 0.25),
			L(b, 0, 3.1, 0),
			C(25, 25, 28),
			M.SmoothPlastic,
			false
		)
		box(
			"TVScreen",
			Vector3.new(3.3, 1.9, 0.05),
			L(b, 0, 3.1, 0.14),
			C(40, 60, 90),
			M.Glass,
			false
		)
	end
	function K.fridge(x, z, rot)
		local b = at(x, 0, z, rot)
		box(
			"Fridge",
			Vector3.new(2.6, 6.4, 2.4),
			L(b, 0, 3.2, 0),
			C(240, 240, 238),
			M.SmoothPlastic
		)
		box(
			"FridgeHandle",
			Vector3.new(0.12, 1.6, 0.12),
			L(b, 0.9, 4.4, 1.25),
			METAL,
			M.Metal,
			false
		)
		box(
			"FridgeLine",
			Vector3.new(2.5, 0.05, 0.05),
			L(b, 0, 4.0, 1.21),
			C(200, 200, 200),
			M.SmoothPlastic,
			false
		)
	end
	function K.bench(x, z, rot, len, col)
		len, col = len or 6, col or C(60, 110, 150)
		local b = at(x, 0, z, rot)
		box("BenchSeat", Vector3.new(len, 0.3, 1.6), L(b, 0, 1.6, 0), col, M.SmoothPlastic)
		box(
			"BenchBack",
			Vector3.new(len, 1.6, 0.25),
			L(b, 0, 2.6, 0.75),
			col,
			M.SmoothPlastic,
			false
		)
		local n = math.max(1, math.floor(len / 3))
		for i = 0, n do
			box(
				"BenchLeg",
				Vector3.new(0.2, 1.5, 1.2),
				L(b, -len / 2 + 0.3 + i * ((len - 0.6) / n), 0.75, 0),
				DGREY,
				M.Metal,
				false
			)
		end
	end
	function K.cabinet(x, z, rot, n, col)
		n = n or 2
		local b = at(x, 0, z, rot)
		for i = 0, n - 1 do
			local ox = (i - (n - 1) / 2) * 1.9
			box(
				"FileCab",
				Vector3.new(1.8, 4.4, 2),
				L(b, ox, 2.2, 0),
				col or C(130, 138, 140),
				M.Metal
			)
			for d = 0, 2 do
				box(
					"Drawer",
					Vector3.new(1.5, 0.06, 0.05),
					L(b, ox, 1.0 + d * 1.35, 1.02),
					DGREY,
					M.Metal,
					false
				)
			end
		end
	end
	function K.locker(x, z, rot, n, col)
		n = n or 3
		local b = at(x, 0, z, rot)
		for i = 0, n - 1 do
			local ox = (i - (n - 1) / 2) * 2
			box("Locker", Vector3.new(1.9, 7, 2), L(b, ox, 3.5, 0), col or C(90, 120, 140), M.Metal)
			box(
				"LockerVent",
				Vector3.new(1.2, 0.6, 0.05),
				L(b, ox, 6.2, 1.02),
				DGREY,
				M.Metal,
				false
			)
			box(
				"LockerHandle",
				Vector3.new(0.1, 0.6, 0.1),
				L(b, ox + 0.6, 3.6, 1.06),
				METAL,
				M.Metal,
				false
			)
		end
	end
	function K.workbench(x, z, rot, len)
		len = len or 8
		local b = at(x, 0, z, rot)
		box("BenchTop", Vector3.new(len, 0.4, 3), L(b, 0, 3, 0), C(150, 110, 70), M.WoodPlanks)
		for _, s in { -1, 1 } do
			box(
				"BenchLegs",
				Vector3.new(0.4, 2.8, 2.6),
				L(b, s * (len / 2 - 0.4), 1.4, 0),
				DGREY,
				M.Metal
			)
		end
		box(
			"Pegboard",
			Vector3.new(len, 3.5, 0.2),
			L(b, 0, 5.4, -1.4),
			C(170, 150, 110),
			M.Wood,
			false
		)
		local R = Random.new(len * 3)
		local tools = { C(200, 40, 40), C(40, 40, 40), C(230, 180, 40), C(40, 90, 170) }
		for i = 1, 6 do
			box(
				"Tool",
				Vector3.new(0.2, R:NextNumber(0.8, 1.6), 0.15),
				L(b, -len / 2 + 0.8 + i * (len - 1.6) / 7, 5.4, -1.25),
				tools[R:NextInteger(1, 4)],
				M.Metal,
				false
			)
		end
		box(
			"Toolbox",
			Vector3.new(1.8, 0.9, 0.9),
			L(b, len / 4, 3.65, 0.2),
			C(190, 40, 40),
			M.Metal,
			false
		)
	end
	function K.plant(x, z)
		local b = at(x, 0, z)
		box("Pot", Vector3.new(1.4, 1.4, 1.4), L(b, 0, 0.7, 0), C(150, 80, 50), M.Slate, false)
		local f = box(
			"Leaves",
			Vector3.new(2.2, 2.6, 2.2),
			L(b, 0, 2.6, 0),
			C(70, 130, 60),
			M.Grass,
			false
		)
		f.Shape = Enum.PartType.Ball
	end
	function K.board(x, y, z, rot, w, h, col)
		w, h = w or 5, h or 3
		local b = at(x, y, z, rot)
		box("Board", Vector3.new(w, h, 0.15), b, col or C(170, 130, 80), M.Wood, false)
		local R = Random.new(math.floor(x + z))
		local notes = { C(250, 250, 240), C(250, 240, 150), C(200, 230, 250), C(250, 210, 210) }
		for _ = 1, 6 do
			box(
				"Note",
				Vector3.new(R:NextNumber(0.6, 1.1), R:NextNumber(0.7, 1), 0.05),
				L(
					b,
					R:NextNumber(-w / 2 + 0.7, w / 2 - 0.7),
					R:NextNumber(-h / 2 + 0.6, h / 2 - 0.6),
					0.1
				),
				notes[R:NextInteger(1, 4)],
				M.SmoothPlastic,
				false
			)
		end
	end
	function K.computer(x, y, z, rot)
		local b = at(x, y, z, rot)
		box(
			"Monitor",
			Vector3.new(1.8, 1.2, 0.15),
			L(b, 0, 0.9, 0),
			C(30, 30, 32),
			M.SmoothPlastic,
			false
		)
		box(
			"MonitorScreen",
			Vector3.new(1.6, 1, 0.05),
			L(b, 0, 0.9, 0.09),
			C(70, 110, 150),
			M.Glass,
			false
		)
		box(
			"MonitorStand",
			Vector3.new(0.5, 0.3, 0.4),
			L(b, 0, 0.15, 0),
			C(30, 30, 32),
			M.SmoothPlastic,
			false
		)
		box(
			"Keyboard",
			Vector3.new(1.4, 0.08, 0.5),
			L(b, 0, 0.04, 0.7),
			C(40, 40, 44),
			M.SmoothPlastic,
			false
		)
	end
	-- rot 180: хозяин стола сидит на −Z и смотрит на посетителей (+Z)
	function K.desk(x, z, rot, w)
		w = w or 5
		local b = at(x, 0, z, rot)
		box("DeskTop", Vector3.new(w, 0.25, 2.4), L(b, 0, 2.6, 0), C(160, 120, 80), M.Wood)
		box(
			"DeskPedestal",
			Vector3.new(1.6, 2.5, 2.2),
			L(b, w / 2 - 0.9, 1.25, 0),
			C(140, 100, 66),
			M.Wood
		)
		box(
			"DeskPanel",
			Vector3.new(w - 1.8, 2.3, 0.15),
			L(b, -0.9, 1.3, -1.05),
			C(140, 100, 66),
			M.Wood,
			false
		)
		box(
			"DeskLeg",
			Vector3.new(0.2, 2.5, 2.2),
			L(b, -(w / 2 - 0.1), 1.25, 0),
			C(140, 100, 66),
			M.Wood,
			false
		)
	end
	function K.ext(x, y, z, rot)
		box(
			"Extinguisher",
			Vector3.new(0.7, 1.6, 0.7),
			at(x, y, z, rot),
			C(200, 30, 30),
			M.SmoothPlastic,
			false
		)
	end
	function K.crates(x, z, rot)
		local b = at(x, 0, z, rot)
		box("Pallet", Vector3.new(4, 0.5, 4), L(b, 0, 0.25, 0), C(170, 130, 80), M.WoodPlanks)
		local R = Random.new(math.floor(x * 3 + z))
		for i = 0, 3 do
			local s = R:NextNumber(1.4, 1.9)
			box(
				"Crate",
				Vector3.new(s, s, s),
				L(b, ((i % 2) - 0.5) * 2, 0.5 + s / 2, (math.floor(i / 2) - 0.5) * 2)
					* CFrame.Angles(0, math.rad(R:NextNumber(-8, 8)), 0),
				C(190, 150, 100),
				M.Cardboard
			)
		end
		box(
			"CrateTop",
			Vector3.new(1.7, 1.7, 1.7),
			L(b, 0.3, 2.7, 0.2),
			C(180, 140, 90),
			M.Cardboard
		)
	end
	function K.rack(x, z, rot, len)
		len = len or 8
		local b = at(x, 0, z, rot)
		for _, s in { -1, 1 } do
			for _, e in { -1, 1 } do
				box(
					"RackPost",
					Vector3.new(0.25, 8, 0.25),
					L(b, s * (len / 2 - 0.15), 4, e * 0.9),
					C(60, 90, 160),
					M.Metal
				)
			end
		end
		local R = Random.new(math.floor(x + z * 7))
		local boxes = { C(190, 150, 100), C(170, 130, 85), C(210, 180, 130) }
		for lv = 0, 2 do
			local y = 0.4 + lv * 2.7
			box(
				"RackShelf",
				Vector3.new(len, 0.15, 2),
				L(b, 0, y, 0),
				C(200, 120, 40),
				M.Metal,
				false
			)
			local cx = -len / 2 + 0.6
			while cx < len / 2 - 1 do
				local s = R:NextNumber(0.9, 1.6)
				if R:NextNumber() < 0.8 then
					box(
						"Box",
						Vector3.new(s, s * 0.8, 1.5),
						L(b, cx + s / 2, y + 0.08 + s * 0.4, 0),
						boxes[R:NextInteger(1, 3)],
						M.Cardboard,
						false
					)
				end
				cx += s + 0.15
			end
		end
	end
	function K.sofa(x, z, rot, col)
		col = col or C(110, 70, 60)
		local b = at(x, 0, z, rot)
		box("SofaBase", Vector3.new(7, 1.4, 2.8), L(b, 0, 0.9, 0), col, M.Fabric)
		box("SofaBack", Vector3.new(7, 2.2, 0.7), L(b, 0, 2.4, -1.05), col, M.Fabric)
		for _, s in { -1, 1 } do
			box("SofaArm", Vector3.new(0.7, 1.9, 2.8), L(b, s * 3.5, 1.5, 0), col, M.Fabric)
		end
		for _, s in { -1.7, 1.7 } do
			box(
				"SofaCushion",
				Vector3.new(3.2, 0.4, 2.2),
				L(b, s, 1.8, 0.2),
				col:Lerp(Color3.new(1, 1, 1), 0.12),
				M.Fabric,
				false
			)
		end
	end
	function K.cooler(x, z)
		box("WaterCooler", Vector3.new(1.4, 3.6, 1.4), at(x, 1.8, z), C(235, 235, 240))
		box(
			"WaterBottle",
			Vector3.new(1.1, 1.4, 1.1),
			at(x, 4.3, z),
			C(140, 190, 230),
			M.Glass,
			false
		)
	end
	return K
end

local FurnitureArt = { kit = kitFor }
function FurnitureArt.draw(room: Model, kind: string, turn: number, lit: boolean)
	local kit = kitFor(room)
	local r = turn * 90
	if kind == "WinterGlobe" or kind == "WinterPine" or kind == "WinterLantern" then
		local base = kit.at(0, 0, 0, r)
		local function add(name, w, h, d, x, y, z, tint, shape)
			local part = kit.box(
				name,
				Vector3.new(w, h, d),
				base * CFrame.new(x, y, z),
				Color3.fromHex(tint),
				M.SmoothPlastic,
				false
			)
			if shape then
				part.Shape = shape
			end
			return part
		end
		if kind == "WinterGlobe" then
			add("WalnutBase", 1.2, 0.27, 1.2, 0, 0.14, 0, "79503F")
			add("Snow", 1.03, 0.19, 1.03, 0, 0.32, 0, "E6F0EF", Enum.PartType.Ball)
			add("TinyFir", 0.49, 0.74, 0.47, -0.14, 0.57, 0, "356E5B", Enum.PartType.Ball)
			add("TinyCabin", 0.33, 0.32, 0.32, 0.23, 0.43, -0.13, "AC5E4E")
			local globe = add("Crystal", 1.24, 1.24, 1.24, 0, 0.76, 0, "AECBD3", Enum.PartType.Ball)
			globe.Material, globe.Transparency = M.Glass, 0.69
		elseif kind == "WinterPine" then
			add("RedPot", 0.83, 0.55, 0.78, 0, 0.28, 0, "AA4F43")
			for i = 1, 4 do
				local w = 1.55 - i * 0.22
				add("FirTier", w, 0.74, w, 0, 0.52 + 0.35 * i, 0, "315F52", Enum.PartType.Ball)
				add(
					"Bauble",
					0.19,
					0.20,
					0.19,
					math.sin(i * 2) * w * 0.33,
					0.49 + 0.35 * i,
					-w * 0.32,
					"DBAC50",
					Enum.PartType.Ball
				)
			end
			add("Topper", 0.24, 0.30, 0.24, 0, 2.25, 0, "F1C872", Enum.PartType.Ball)
		else
			add("LanternFoot", 1.05, 0.16, 0.85, 0, 0.08, 0, "4B635C")
			add("Stem", 0.13, 1.37, 0.13, 0, 0.8, 0, "705B46")
			for i = 0, 4 do
				local a = math.rad(i * 72)
				local ray = add(
					"StarRay",
					0.27,
					0.80,
					0.25,
					-math.sin(a) * 0.29,
					1.40 + math.cos(a) * 0.29,
					0,
					"ECC471"
				)
				ray.CFrame = ray.CFrame * CFrame.Angles(0, 0, a)
				ray.Material = M.Neon
			end
		end
	elseif kind == "Chair" then
		kit.chair(0, 0, r)
	elseif kind == "Table" then
		kit.table(0, 0, r, 5.7, 3.7)
	elseif kind == "Bed" then
		kit.bed(0, 0, r)
	elseif kind == "Sofa" then
		kit.sofa(0, 0, r)
	elseif kind == "Shelf" then
		kit.shelf(0, 0, r, 3.6, 4.5)
	elseif kind == "Closet" then
		kit.wardrobe(0, 0, r, 3.8)
	elseif kind == "Plant" then
		kit.plant(0, 0)
	elseif kind == "Lamp" then
		kit.lamp(0, 0, lit)
	elseif kind == "Desk" then
		kit.desk(0, 0, r, 5.7)
	elseif kind == "Rug" then
		kit.rug(0, 0, 3.45, 3.45, nil, r)
	end
end
return FurnitureArt
