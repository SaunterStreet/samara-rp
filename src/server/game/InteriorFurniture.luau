--!strict
-- Мебель и обстановка для интерьеров, которые остались пустыми после сборки города.
-- Ставится при запуске сервера поверх шаблона из ServerStorage.Interiors (см. InteriorService).
-- Координаты — в пространстве комнаты: Origin = (0,0,0), фасад/дверь на +Z, окна на −Z.
-- Только примитивы (интерьерная отделка), без картинок и надписей с брендами.

local Furniture = {}

local M = Enum.Material
local function C(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local WOOD, DWOOD = C(140, 96, 62), C(96, 64, 42)
local kit = require(game.ReplicatedStorage.Shared.civic.FurnitureArt).kit

local Layouts = {}

function Layouts.Police(K)
	for i = -1, 1 do
		local g = K.box(
			"Glass",
			Vector3.new(4.2, 3.2, 0.15),
			K.at(9 + i * 4.3, 5.3, -4.6),
			C(200, 225, 235),
			M.Glass
		)
		g.Transparency = 0.6
	end
	K.box("GlassTopRail", Vector3.new(13, 0.3, 0.3), K.at(9, 7, -4.6), C(70, 90, 120))
	K.desk(6, -10, 180, 5)
	K.computer(6, 2.75, -10, 180)
	K.chair(6, -12.5, 180, C(40, 40, 44))
	K.desk(13, -10, 180, 5)
	K.computer(13, 2.75, -10, 180)
	K.chair(13, -12.5, 180, C(40, 40, 44))
	K.cabinet(9, -15.6, 0, 3)
	K.cabinet(16, -15.6, 0, 1)
	K.bench(-15.8, 2, -90, 7, C(60, 80, 120))
	K.bench(-15.8, 10, -90, 7, C(60, 80, 120))
	K.board(-17.4, 5.5, 6, 90, 6, 3.5)
	K.picture(-17.4, 6, -7, 90, 3.5, 2.4, C(150, 180, 200))
	K.picture(9, 7.5, -16.6, 0, 4, 2.4, C(170, 190, 210))
	K.locker(-12, -15.8, 0, 4, C(70, 95, 120))
	K.plant(-16, 14)
	K.plant(16, -1)
	K.cooler(-3, -15.5)
	K.desk(-8, -2, 0, 5)
	K.chair(-8, 0.5, 180, C(40, 40, 44))
	K.computer(-8, 2.75, -2, 0)
	K.ext(-17.3, 3, -3, 90)
	for _, x in { -10, 0, 10 } do
		K.ceilingLight(x, -6, 5)
		K.ceilingLight(x, 8, 5)
	end
end

function Layouts.Clinic(K)
	K.computer(-12, 3.6, -9.6, 0)
	K.computer(-6, 3.6, -9.6, 0)
	K.chair(-12, -12, 180, C(60, 130, 150))
	K.chair(-6, -12, 180, C(60, 130, 150))
	K.shelf(-18, -15.6, 0, 5, 6)
	K.bench(-1, -1, 0, 6, C(80, 160, 170))
	K.bench(-1, 6, 0, 6, C(80, 160, 170))
	K.bench(-20.6, 2, -90, 6, C(80, 160, 170))
	K.bench(-20.6, 9, -90, 6, C(80, 160, 170))
	K.bed(18, -10, 90, C(200, 230, 235))
	K.desk(11, -13.5, 0, 5)
	K.computer(11, 2.75, -14, 0)
	K.chair(11, -11, 0, C(60, 130, 150))
	K.chair(13.5, -8.5, 180, C(60, 130, 150))
	K.box(
		"ScreenPanel",
		Vector3.new(0.2, 5, 5),
		K.at(14.5, 2.6, -5),
		C(220, 235, 238),
		M.Fabric,
		false
	)
	K.box(
		"Scale",
		Vector3.new(1.4, 0.3, 1.4),
		K.at(8, 0.15, -4),
		C(235, 235, 235),
		M.SmoothPlastic,
		false
	)
	K.box(
		"ScalePole",
		Vector3.new(0.15, 5.5, 0.15),
		K.at(8, 2.9, -4.6),
		C(200, 200, 200),
		M.Metal,
		false
	)
	K.cabinet(20, -15.6, 0, 1, C(230, 232, 235))
	K.plant(-20, 14)
	K.plant(20, 14)
	K.plant(4, -15)
	K.cooler(0, -15.5)
	K.board(-21.9, 5.5, -6, 90, 5, 3, C(220, 230, 235))
	K.picture(14, 6.5, -16.6, 0, 4, 2.6, C(170, 210, 220))
	K.ext(-22, 3, 6, 90)
	for _, x in { -14, 0, 14 } do
		K.ceilingLight(x, -6, 5)
		K.ceilingLight(x, 8, 5)
	end
	for _, x in { 8, 20 } do
		K.ceilingLight(x, -9, 4)
	end
end

function Layouts.PostOffice(K)
	K.rack(-10, -13.6, 0, 10)
	K.rack(4, -13.6, 0, 8)
	local b = K.at(14, 0, -13.8, 0)
	K.box("Pigeonholes", Vector3.new(6, 6, 1.6), b * CFrame.new(0, 4, 0), C(150, 110, 70), M.Wood)
	for r = 0, 4 do
		for c = 0, 5 do
			K.box(
				"Slot",
				Vector3.new(0.85, 0.9, 0.1),
				b * CFrame.new(-2.5 + c, 1.6 + r * 1.1, 0.8),
				C(90, 60, 40),
				M.Wood,
				false
			)
		end
	end
	K.box("PigeonBase", Vector3.new(6, 1, 1.8), b * CFrame.new(0, 0.5, 0), C(120, 85, 55), M.Wood)
	K.desk(-12, -9, 180, 5)
	K.computer(-12, 2.75, -9, 180)
	K.chair(-12, -11.3, 180, C(40, 60, 110))
	K.desk(8, -9, 180, 5)
	K.computer(8, 2.75, -9, 180)
	K.chair(8, -11.3, 180, C(40, 60, 110))
	K.crates(-3, -9, 15)
	local w = K.at(18.4, 0, 6, -90)
	K.box("POBoxWall", Vector3.new(10, 6, 0.6), w * CFrame.new(0, 4.2, 0), C(170, 140, 90), M.Wood)
	for r = 0, 3 do
		for c = 0, 7 do
			K.box(
				"POBoxDoor",
				Vector3.new(1.05, 1.15, 0.08),
				w * CFrame.new(-4.4 + c * 1.25, 2.2 + r * 1.35, 0.33),
				C(200, 170, 90),
				M.Metal,
				false
			)
		end
	end
	K.table(7, 9, 0, 5, 2.6, 3.4, C(150, 110, 70))
	K.bench(-18.2, 4, -90, 6, C(40, 70, 130))
	K.plant(-17, 13)
	K.plant(17, -1)
	K.board(-18.6, 6, -2, 90, 4, 3)
	K.picture(0, 7, -14.6, 0, 3.6, 2.2, C(200, 170, 120))
	K.box("Postbox", Vector3.new(1.6, 3, 1.4), K.at(3, 1.5, 13.6), C(30, 70, 160), M.Metal)
	K.box(
		"PostboxSlot",
		Vector3.new(1, 0.15, 0.05),
		K.at(3, 2.4, 12.85),
		C(10, 10, 10),
		M.Metal,
		false
	)
	for _, x in { -10, 0, 10 } do
		K.ceilingLight(x, -8, 4)
		K.ceilingLight(x, 6, 4)
	end
end

function Layouts.DispatchOffice(K)
	K.desk(5, -8, 180, 5)
	K.computer(5, 2.75, -8, 180)
	K.chair(5, -10.3, 180, C(40, 40, 44))
	K.desk(12, -8, 180, 5)
	K.computer(12, 2.75, -8, 180)
	K.chair(12, -10.3, 180, C(40, 40, 44))
	local b = K.at(9, 6.5, -15.2, 0)
	K.box("RouteMap", Vector3.new(12, 5, 0.15), b, C(235, 235, 225), M.SmoothPlastic, false)
	for i, c in { C(220, 60, 50), C(50, 110, 200), C(60, 160, 80), C(230, 170, 40) } do
		K.box(
			"Route",
			Vector3.new(10, 0.18, 0.06),
			b * CFrame.new(0, -1.6 + i * 0.75, 0.1) * CFrame.Angles(0, 0, math.rad((i - 2.5) * 9)),
			c,
			M.SmoothPlastic,
			false
		)
	end
	K.cabinet(18, -14.6, 0, 1)
	K.cabinet(1, -14.6, 0, 1)
	K.sofa(-14, -13.5, 0)
	K.table(-12, -6, 0, 4, 2.4, 2, C(150, 110, 70))
	K.tv(-19.9, -6, 90)
	K.locker(-13, 13.8, 180, 3, C(90, 110, 90))
	K.rug(-12, -7, 9, 7, C(120, 90, 60))
	K.box("KettleTable", Vector3.new(3, 2.6, 1.6), K.at(-5, 1.3, -14.4), C(150, 110, 70), M.Wood)
	K.box(
		"Kettle",
		Vector3.new(0.7, 0.9, 0.7),
		K.at(-5.5, 3.05, -14.4),
		C(220, 220, 225),
		M.Metal,
		false
	)
	K.box(
		"Microwave",
		Vector3.new(1.6, 0.9, 1.1),
		K.at(-4.2, 3.05, -14.4),
		C(240, 240, 240),
		M.SmoothPlastic,
		false
	)
	K.plant(-19.5, 13.5)
	K.plant(19.5, 13.5)
	K.picture(-20.6, 6.5, 6, 90, 3.6, 2.4)
	K.ext(20.6, 3, 8, -90)
	for _, x in { -12, 0, 12 } do
		K.ceilingLight(x, -6, 4)
		K.ceilingLight(x, 7, 4)
	end
end

function Layouts.YardOffice(K)
	K.desk(7, -6, 180, 6)
	K.computer(7, 2.75, -6, 180)
	K.chair(7, -8.5, 180, C(40, 40, 44))
	K.chair(5, -2.8, 0, C(150, 110, 70))
	K.cabinet(12.5, -10.8, 0, 2)
	K.board(1, 6, -12, 0, 5, 3, C(170, 130, 80))
	K.picture(14.4, 6.5, -2, -90, 3, 2.2)
	K.locker(-13.8, 3, 90, 3, C(110, 120, 90))
	K.bench(-8, 4.5, 90, 4, C(150, 110, 70))
	K.box(
		"HelmetShelf",
		Vector3.new(5, 0.2, 1.2),
		K.at(-9.5, 6.2, -10.3),
		C(150, 110, 70),
		M.Wood,
		false
	)
	for i = 0, 3 do
		K.box(
			"Helmet",
			Vector3.new(0.9, 0.6, 1.1),
			K.at(-11.3 + i * 1.2, 6.6, -10.3),
			C(250, 190, 30),
			M.SmoothPlastic,
			false
		)
	end
	K.box(
		"VestHook",
		Vector3.new(4, 0.15, 0.3),
		K.at(-1, 5.5, -12.2),
		C(120, 120, 120),
		M.Metal,
		false
	)
	for i = 0, 2 do
		K.box(
			"Vest",
			Vector3.new(1.2, 1.6, 0.2),
			K.at(-2.3 + i * 1.3, 4.6, -12.1),
			C(255, 120, 20),
			M.Fabric,
			false
		)
	end
	K.plant(13, 9)
	K.ext(-14.4, 3, -4, 90)
	for _, x in { -8, 8 } do
		K.ceilingLight(x, -4, 4)
		K.ceilingLight(x, 6, 4)
	end
end

function Layouts.CityHall(K)
	K.desk(-13, -12, 180, 6)
	K.computer(-13, 2.75, -12, 180)
	K.chair(-13, -14.4, 180, C(110, 30, 40))
	K.desk(-3, -12, 180, 6)
	K.computer(-3, 2.75, -12, 180)
	K.chair(-3, -14.4, 180, C(110, 30, 40))
	K.cabinet(-20, -17.1, 0, 3, C(150, 110, 70))
	K.shelf(5, -17.4, 0, 5, 7)
	K.cabinet(11, -17.1, 0, 2, C(150, 110, 70))
	K.table(-15, 13.6, 0, 8, 2, 3.6, C(150, 110, 70))
	K.table(-20.8, 8, 90, 6, 2, 3.6, C(150, 110, 70))
	for _, z in { -7, -1 } do
		K.bench(14, z, 0, 9, C(110, 30, 40))
	end
	K.rug(14, -4, 13, 12, C(130, 40, 45))
	K.rug(-8, 4, 9, 6, C(130, 40, 45))
	K.plant(-22, 16)
	K.plant(22, -16)
	K.plant(22, 9)
	K.plant(-22, -1)
	K.picture(-23.9, 7, -8, 90, 4, 2.8, C(180, 200, 220))
	K.picture(23.9, 7, 2, -90, 4, 2.8, C(200, 180, 140))
	K.board(3, 6, 17.9, 180, 6, 3.4, C(150, 110, 70))
	for _, x in { -15, 0, 15 } do
		K.ceilingLight(x, -8, 5)
		K.ceilingLight(x, 7, 5)
	end
end

function Layouts.ApartmentPanel(K)
	K.bed(-14.7, -9.6, 0, C(170, 90, 90))
	K.wardrobe(-19.9, -8, 90, 4, C(120, 85, 60))
	K.rug(-12, -8, 6, 5, C(110, 70, 120))
	K.picture(-14.7, 6.5, -16.6, 0, 4, 2.4, C(160, 190, 210))
	K.box("Nightstand", Vector3.new(1.6, 1.8, 1.6), K.at(-11.5, 0.9, -15.5), WOOD, M.Wood)
	K.lamp(-8, -15)
	K.tv(-20.1, 8, 90)
	K.rug(-13, 8, 8, 6, C(150, 60, 60))
	K.lamp(-19.5, 14.5)
	K.shelf(-10, 15.8, 180, 4, 6)
	K.plant(-6.5, 14.6)
	K.picture(-12, 7, 16.4, 180, 3.4, 2.2, C(200, 160, 120))
	K.box("CoatRack", Vector3.new(0.3, 6, 0.3), K.at(5.5, 3, 13.5), DWOOD, M.Wood, false)
	for i = 0, 2 do
		K.box(
			"Coat",
			Vector3.new(1, 2, 0.6),
			K.at(5.5 + (i - 1) * 0.5, 4.4, 13.5 + (i - 1) * 0.3),
			({ C(60, 60, 80), C(120, 40, 40), C(90, 90, 70) })[i + 1],
			M.Fabric,
			false
		)
	end
	K.box("ShoeRack", Vector3.new(3, 1.2, 1.2), K.at(-2.5, 0.6, 15.2), WOOD, M.Wood)
	K.rug(1, 2, 3.5, 10, C(120, 80, 50))
	K.box(
		"UpperCabs",
		Vector3.new(11, 2.2, 1.2),
		K.at(14, 6.6, -16.3),
		C(225, 215, 190),
		M.Wood,
		false
	)
	K.fridge(20, -8, -90)
	K.table(14, -5, 0, 4.5, 3, 2.6, C(220, 200, 160))
	for _, c in { { 12.6, -7.2, 0 }, { 15.4, -7.2, 0 }, { 12.6, -2.8, 180 }, { 15.4, -2.8, 180 } } do
		K.chair(c[1], c[2], c[3], C(160, 120, 80))
	end
	K.box(
		"WashingMachine",
		Vector3.new(2.4, 3, 2.4),
		K.at(8.6, 1.5, -9),
		C(240, 240, 240),
		M.SmoothPlastic
	)
	K.box(
		"WMDoor",
		Vector3.new(0.05, 1.4, 1.4),
		K.at(9.82, 1.8, -9),
		C(150, 180, 200),
		M.Glass,
		false
	)
	K.bed(16.8, 9, -90, C(80, 140, 110))
	K.desk(13, 15.6, 0, 4)
	K.chair(13, 13.6, 180, C(60, 90, 140))
	K.computer(13, 2.75, 15.6, 180)
	K.picture(20.6, 6.5, 9, -90, 3, 2, C(220, 190, 120))
	K.plant(20, 15)
	for _, p in { { -13, -9 }, { -13, 8 }, { 1, 0 }, { 14, -6 }, { 14, 9 } } do
		K.ceilingLight(p[1], p[2], 2.5)
	end
end

function Layouts.Dormitory(K)
	K.desk(12, -15.4, 0, 4.5)
	K.chair(12, -13.2, 0, C(60, 90, 140))
	K.shelf(9.1, -11, 90, 3.5, 6)
	K.rug(15.5, -9, 5, 4, C(90, 110, 150))
	K.lamp(10, -3)
	K.plant(23, -15.5)
	K.box(
		"Laptop",
		Vector3.new(1.4, 0.08, 1),
		K.at(11.5, 2.77, -15),
		C(40, 40, 44),
		M.SmoothPlastic,
		false
	)
	K.table(-13, 5, 0, 5, 3, 2.6, C(200, 180, 140))
	for _, c in { { -14.4, 3, 0 }, { -11.6, 3, 0 }, { -14.4, 7, 180 }, { -11.6, 7, 180 } } do
		K.chair(c[1], c[2], c[3], C(120, 150, 170))
	end
	K.board(-13.5, 5.6, -0.6, 0, 5, 3)
	K.picture(-2.5, 6.2, -0.65, 0, 3.4, 2.2, C(170, 200, 210))
	K.picture(9, 6.2, -0.65, 0, 3.4, 2.2, C(210, 180, 140))
	K.bench(13, 13.6, 180, 6, C(90, 110, 140))
	K.box("ShoeRack", Vector3.new(3.4, 1.2, 1.2), K.at(5.5, 0.6, 14.8), WOOD, M.Wood)
	K.plant(22.5, 13.8)
	K.plant(-5, 14)
	K.box(
		"DryingRack",
		Vector3.new(4, 3.6, 1.6),
		K.at(20, 1.8, 8),
		C(220, 220, 225),
		M.Metal,
		false
	)
	for i = 0, 3 do
		K.box(
			"Laundry",
			Vector3.new(0.9, 1.4, 0.08),
			K.at(18.6 + i * 0.95, 3, 8),
			({ C(200, 80, 80), C(80, 120, 200), C(240, 240, 240), C(90, 170, 90) })[i + 1],
			M.Fabric,
			false
		)
	end
	K.ext(-23.6, 3, 4, 90)
	for _, x in { -16, -4, 8, 18 } do
		K.ceilingLight(x, 7, 3.5)
	end
	K.ceilingLight(16, -9, 3)
end

function Layouts.Workshop(K)
	K.rack(-21.4, -8, 90, 10)
	K.rack(21.4, -8, -90, 10)
	K.rack(21.4, 4, -90, 6)
	K.crates(-18, -15, 10)
	K.crates(-12, -15, -5)
	K.crates(18, -15, 0)
	K.locker(-18, 15.8, 180, 4, C(90, 110, 140))
	K.workbench(15, 15.6, 180, 8)
	for _, p in { { -22.4, 3, 6, 90 }, { 22.4, 3, -1, -90 }, { -6, 3, 17.3, 180 } } do
		K.ext(p[1], p[2], p[3], p[4])
	end
	K.box(
		"YellowLineL",
		Vector3.new(0.4, 0.04, 30),
		K.at(-19, 0.07, 0),
		C(240, 200, 40),
		M.SmoothPlastic,
		false
	)
	K.box(
		"YellowLineR",
		Vector3.new(0.4, 0.04, 30),
		K.at(19, 0.07, 0),
		C(240, 200, 40),
		M.SmoothPlastic,
		false
	)
	K.board(8, 6, 17.3, 180, 5, 3)
	for _, x in { -12, 0, 12 } do
		K.ceilingLight(x, -6, 6)
		K.ceilingLight(x, 8, 6)
	end
end

function Furniture.apply(room: Model)
	local layout = Layouts[room.Name]
	if not layout or room:FindFirstChild("Furniture") then
		return
	end
	local ok, err = pcall(layout, kit(room))
	if not ok then
		warn("[InteriorFurniture] " .. room.Name .. ": " .. tostring(err))
	end
end

Furniture.kit = kit
Furniture.Rooms = Layouts
return Furniture
