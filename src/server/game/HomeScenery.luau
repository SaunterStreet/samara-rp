--!strict
local Art = require(game.ReplicatedStorage.Shared.civic.FurnitureArt)
local Scene = {}
local M = Enum.Material
local function c(hex: string): Color3
	return Color3.fromHex(hex)
end
local walls = {
	Sage = { c("A0B29F"), M.Plaster },
	Linen = { c("D9CDB6"), M.SmoothPlastic },
	Blue = { c("ACBEC7"), M.Plaster },
}
local floors = {
	Oak = { c("BB976D"), M.WoodPlanks },
	Walnut = { c("846648"), M.WoodPlanks },
	Stone = { c("C4BDB0"), M.Marble },
}
function Scene.apply(room: any, home: any)
	local wall = home.Wall
		or (
			if home.Tier == "Panel" then "Sage" elseif home.Tier == "Modern" then "Blue" else "Linen"
		)
	local floor = home.Floor
		or (
			if home.Tier == "House"
				then "Walnut"
				elseif home.Tier == "Modern" then "Stone"
				else "Oak"
		)
	if room.wall == wall and room.floor == floor then
		return
	end
	for _, p in room.model:GetChildren() do
		if p:IsA("Part") then
			if p.Name == "Floor" then
				p.Color, p.Material = floors[floor][1], floors[floor][2]
			elseif
				p.Name == "SideWall"
				or p.Name == "EntranceWall"
				or p.Name == "WindowSurround"
			then
				p.Color, p.Material = walls[wall][1], walls[wall][2]
			end
		end
	end
	room.wall, room.floor = wall, floor
end
function Scene.build(
	m: Model,
	base: CFrame,
	r: number,
	h: number,
	depth: number,
	wallColor: Color3,
	box: any
)
	-- The furnished alcove extends the previous room. Existing paid cells and the doorway stay valid.
	local rear = -r - depth
	local row = Instance.new("Model")
	row.Name = "StarterFurniture"
	row:PivotTo(base)
	row.Parent = m
	local kit = Art.kit(row)
	kit.bed(-math.min(8.9, r - 3.5), rear + 5, 0, c("719688"))
	kit.table(0, rear + 3.1, 0, 5.2, 2.65)
	kit.chair(0, rear + 5.5, 0, c("A8835A"))
	kit.wardrobe(math.min(8.3, r - 3.7), rear + 1.6, 0, 5.6)
	local tier = m:GetAttribute("HomeTier")
	if tier == "Panel" then
		-- Galley cabinetry stays inside the starter alcove, beyond every paid grid cell.
		box("KitchenTile", r - 4.6, 4.4, rear + 0.32, 8.4, 3.2, 0.12, c("DAE4CF"), M.CeramicTiles)
		for k = 0, 2 do
			local x = r - 2.2 - k * 2.9
			box("KitchenCabinet", x, 1.55, rear + 1.9, 2.75, 3.1, 2.8, c("929E89"), M.Wood)
			box("CabinetHandle", x, 2.38, rear + 3.34, 0.73, 0.11, 0.1, c("4D5C58"), M.Metal)
		end
		box("KitchenCounter", r - 5, 3.22, rear + 1.9, 8.65, 0.24, 3.0, c("E9DECB"), M.Marble)
		box("Sink", r - 3, 3.37, rear + 1.9, 2.25, 0.12, 1.50, c("71888C"), M.Metal)
	elseif tier == "Modern" then
		kit.table(-r + 4.9, rear + 3.6, 0, 5.4, 2.65)
		kit.chair(-r + 5, rear + 6.1, 0, c("597C86"))
		for _, x in { -r + 2.8, -r + 7.1, r - 3.8 } do
			box("PendantCord", x, h - 1.2, rear + 4.8, 0.08, 2.2, 0.08, c("474B4C"), M.Metal)
			local lamp =
				box("OpalGlass", x, h - 2.65, rear + 4.8, 1.45, 1.2, 1.45, c("F0D3A3"), M.Neon)
			lamp.Shape = Enum.PartType.Ball
		end
	elseif tier == "House" then
		for _, z in { rear + 3.3, -r + 1, -r + 12, 0, r - 10 } do
			box("ExposedOakBeam", 0, h - 0.36, z, r * 2, 0.64, 0.66, c("8F684A"), M.Wood)
		end
		box("HallBench", r - 5, 1.42, rear + 2.1, 6.2, 0.34, 2.1, c("B68C65"), M.WoodPlanks)
		for _, x in { r - 7.35, r - 2.65 } do
			box("BenchLeg", x, 0.69, rear + 2.1, 0.44, 1.38, 1.72, c("9A775B"), M.Wood)
		end
		box("CoatRail", r - 5, 5.65, rear + 0.38, 6.6, 0.48, 0.2, c("9D795A"), M.Wood)
		for k = 1, 4 do
			box(
				"CoatHook",
				r - 8 + k * 1.25,
				5.53,
				rear + 0.62,
				0.16,
				0.42,
				0.36,
				c("5A665E"),
				M.Metal
			)
		end
	end
	local surround = (r * 2 - 13) / 2
	for _, side in { -1, 1 } do
		box(
			"WindowSurround",
			side * (6.5 + surround / 2),
			h / 2,
			rear,
			surround,
			h,
			0.5,
			wallColor,
			M.Plaster
		)
	end
	box("WindowSurround", 0, 1.65, rear, 13, 3.3, 0.5, wallColor, M.Plaster)
	box("WindowSurround", 0, h - 1.5, rear, 13, 3, 0.5, wallColor, M.Plaster)
	local glass = box("WindowGlass", 0, 6.65, rear, 13, 6.70, 0.18, c("CEE3E1"), M.Glass)
	glass.Transparency = 0.80
	box("WindowLedge", 0, 3.31, rear + 0.21, 13.50, 0.22, 0.94, c("EEE5CE"), M.Wood)
	for _, x in { -6.47, -1.8, 2.35, 6.47 } do
		box("Mullion", x, 6.65, rear + 0.15, 0.17, 6.7, 0.27, c("EFE6D2"), M.Wood)
	end
	box("Transom", 0, 8.37, rear + 0.15, 13, 0.16, 0.27, c("EFE6D2"), M.Wood)
	-- A shallow, non-physical Volga view travels with every private instance below the map.
	local function outside(n, x, y, z, w, hh, d, color, material)
		local p = box(n, x, y, rear - z, w, hh, d, c(color), material)
		p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
		return p
	end
	outside("MorningSky", 0, 11, 22, 4 * r + 58, 42, 0.6, "A4C8D7", M.SmoothPlastic)
	for _, side in { -1, 1 } do
		outside("SkyReturn", side * (r + 1), 8, 10, 0.5, 34, 22, "A4C8D7", M.SmoothPlastic)
	end
	outside("RiverSurface", 0, 2.15, 12, 4 * r + 16, 0.32, 23, "86B7BB", M.SmoothPlastic)
	outside("Riverbank", 0, 2.4, 19.6, 4 * r + 8, 2.6, 1.1, "85A79B", M.Grass)
	for i = 1, 5 do
		local x = (i - 3) * 8.8
		local height = ({ 3.7, 5.6, 4.4, 3.3, 4.8 })[i]
		outside(
			"FarHouse",
			x,
			3.0 + height / 2,
			18.4,
			5 + (i % 3),
			height,
			1.2,
			if i % 2 == 0 then "C7B298" else "D8C8A9",
			M.Concrete
		)
		outside("Roofline", x, 3.05 + height, 18.4, 5.4 + (i % 3), 0.38, 1.49, "817E71", M.Slate)
	end
	for _, x in { -11, 8.5 } do
		outside("PoplarTrunk", x, 3.2, 7.0, 0.39, 5, 0.43, "8A7F64", M.Wood)
		outside("PoplarCrown", x, 6.2, 7.0, 2.5, 5.3, 2.6, "829F78", M.Grass).Shape =
			Enum.PartType.Ball
	end
	local sun = Instance.new("SurfaceLight")
	sun.Face, sun.Angle, sun.Range, sun.Brightness = Enum.NormalId.Back, 135, 22, 0.5
	sun.Color = Color3.fromRGB(244, 242, 217)
	sun.Parent = glass
end
return Scene
