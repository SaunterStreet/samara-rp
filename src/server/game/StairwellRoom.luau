--!strict
-- Builds the shared apartment stairwell (подъезд) in code so it stays in source control:
-- ground-floor lobby with mailboxes, five landings and switchback flights, numbered
-- leatherette flat doors with bells. Door numbers are written by each client.
local Layout = require(game:GetService("ReplicatedStorage").Shared.world.Stairwell)
local Room = {}

local V = Vector3.new
local H = Layout.LevelHeight
local TOP = Layout.Levels * H
local PLASTER = Color3.fromRGB(232, 229, 218)
local PAINT = Color3.fromRGB(92, 132, 122)
local PAINT_EDGE = Color3.fromRGB(70, 104, 96)
local CONCRETE = Color3.fromRGB(150, 147, 140)
local TILE = Color3.fromRGB(166, 122, 96)
local RAIL = Color3.fromRGB(58, 62, 64)
local WOOD = Color3.fromRGB(112, 70, 44)
local LEATHER = {
	Color3.fromRGB(86, 52, 38),
	Color3.fromRGB(58, 40, 34),
	Color3.fromRGB(104, 44, 40),
	Color3.fromRGB(70, 72, 76),
}

function Room.build(): Model
	local model = Instance.new("Model")
	model.Name = Layout.RoomId
	local function P(
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material?,
		collide: boolean?,
		parent: Instance?
	): BasePart
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored, p.CanCollide, p.CanTouch = true, collide ~= false, false
		p.CanQuery = collide ~= false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CastShadow = size.Magnitude > 3
		p.Parent = parent or model
		return p
	end
	local function at(x: number, y: number, z: number): CFrame
		return CFrame.new(x, y, z)
	end

	local origin = P("Origin", V(1, 1, 1), at(0, 0.5, 0), PLASTER, nil, false)
	origin.Transparency = 1

	-- Shell: walls with a painted dado on every landing and mid landing.
	for _, side in { -1, 1 } do
		P("Wall", V(1, TOP + 1, 26), at(side * 8.5, TOP / 2, 0), PLASTER, Enum.Material.Plaster)
	end
	P("Wall", V(18, TOP + 1, 1), at(0, TOP / 2, 12.5), PLASTER, Enum.Material.Plaster)
	-- Front wall around the entrance opening.
	P("Wall", V(7, TOP + 1, 1), at(-5, TOP / 2, -12.5), PLASTER, Enum.Material.Plaster)
	P("Wall", V(7, TOP + 1, 1), at(5, TOP / 2, -12.5), PLASTER, Enum.Material.Plaster)
	P(
		"Wall",
		V(4, TOP + 1 - 7.4, 1),
		at(0, 7.4 + (TOP + 1 - 7.4) / 2, -12.5),
		PLASTER,
		Enum.Material.Plaster
	)
	-- Each client lowers the ceiling to its own building's top floor.
	P("Ceiling", V(18, 1, 26), at(0, TOP + 0.5, 0), PLASTER, Enum.Material.Plaster)
	P("GroundFloor", V(16, 1, 24), at(0, -0.5, 0), TILE, Enum.Material.CeramicTiles)

	local function dado(y0: number, z0: number, z1: number)
		local len = z1 - z0
		for _, side in { -1, 1 } do
			P(
				"Dado",
				V(0.08, 4.2, len),
				at(side * 7.96, y0 + 2.1, (z0 + z1) / 2),
				PAINT,
				nil,
				false
			)
			P(
				"DadoEdge",
				V(0.1, 0.18, len),
				at(side * 7.95, y0 + 4.25, (z0 + z1) / 2),
				PAINT_EDGE,
				nil,
				false
			)
		end
	end
	for k = 0, Layout.Levels - 1 do
		local y = k * H
		dado(y, -12, 0)
		for _, half in (if k == 0 then { -1, 1 } else { 0 }) :: { number } do
			-- The lobby keeps the entrance opening free.
			local w = if half == 0 then 16 else 6.4
			local cx = half * 4.8
			P("Dado", V(w, 4.2, 0.08), at(cx, y + 2.1, -11.96), PAINT, nil, false)
			P("DadoEdge", V(w, 0.18, 0.1), at(cx, y + 4.25, -11.95), PAINT_EDGE, nil, false)
		end
		if k < Layout.Levels - 1 then
			dado(y + 5, 0, 12)
			P("Dado", V(16, 4.2, 0.08), at(0, y + 5 + 2.1, 11.96), PAINT, nil, false)
			P("DadoEdge", V(16, 0.18, 0.1), at(0, y + 5 + 4.25, 11.95), PAINT_EDGE, nil, false)
		end
	end

	-- Landings, mid landings and flights.
	local function flight(name: string, x0: number, x1: number, y0: number, rising: number)
		-- rising = +1: climbs toward +Z from Z=0 to Z=8; -1: climbs toward -Z from Z=8 to Z=0.
		local width = x1 - x0
		local cx = (x0 + x1) / 2
		local ramp = Instance.new("WedgePart")
		ramp.Name, ramp.Size = name .. "Ramp", V(width, 5, 8)
		local pos = V(cx, y0 + 2.5, 4)
		ramp.CFrame = CFrame.lookAt(pos, pos + V(0, 0, -rising))
		ramp.Anchored, ramp.Transparency, ramp.CanTouch = true, 1, false
		ramp.Parent = model
		for i = 0, 9 do
			local z = if rising > 0 then 0.4 + i * 0.8 else 7.6 - i * 0.8
			local top = y0 + (i + 1) * 0.5
			P(
				"Step",
				V(width, 0.5, 0.8),
				at(cx, top - 0.25, z),
				CONCRETE,
				Enum.Material.Concrete,
				false
			)
			P(
				"Nosing",
				V(width, 0.08, 0.1),
				at(cx, top - 0.02, z - rising * 0.37),
				Color3.fromRGB(96, 92, 86),
				Enum.Material.Metal,
				false
			)
		end
		-- Sloped slab under the steps so the flight reads as solid concrete from below.
		local centre = V(cx, y0 + 1.75, 4)
		P(
			"Soffit",
			V(width, 0.6, math.sqrt(89)),
			CFrame.lookAt(centre, centre + V(0, 5, 8 * rising)),
			CONCRETE,
			Enum.Material.Concrete,
			false
		)
		-- Handrail over the inner edge (X = 0).
		local edge = if x0 < 0 then x1 - 0.1 else x0 + 0.1
		local a = V(edge, y0 + 3.2, if rising > 0 then 0 else 8)
		local b = V(edge, y0 + 5 + 3.2, if rising > 0 then 8 else 0)
		local rail = P(
			"Handrail",
			V(0.25, 0.18, (b - a).Magnitude),
			CFrame.lookAt((a + b) / 2, b),
			WOOD,
			Enum.Material.Wood,
			false
		)
		rail.CastShadow = false
		for j = 0, 8 do
			local t = j / 8
			local base = a:Lerp(b, t) - V(0, 3.2, 0)
			P(
				"Baluster",
				V(0.1, 3.1, 0.1),
				at(base.X, base.Y + 1.55, base.Z),
				RAIL,
				Enum.Material.Metal,
				false
			)
		end
	end
	for k = 0, Layout.Levels - 1 do
		local y = k * H
		if k > 0 then
			P("Landing", V(16, 0.8, 12), at(0, y - 0.4, -6), TILE, Enum.Material.CeramicTiles)
			-- Whitewashed underside, as seen from the landing below.
			P(
				"LandingCeiling",
				V(16, 0.05, 12),
				at(0, y - 0.83, -6),
				PLASTER,
				Enum.Material.Plaster,
				false
			)
			P(
				"Skirting",
				V(16, 0.35, 0.12),
				at(0, y + 0.17, -11.92),
				WOOD,
				Enum.Material.Wood,
				false
			)
		end
		if k < Layout.Levels - 1 then
			flight("FlightUp", 0.4, 7.6, y, 1)
			P(
				"MidLanding",
				V(15.2, 0.8, 4),
				at(0, y + 5 - 0.4, 10),
				TILE,
				Enum.Material.CeramicTiles
			)
			P(
				"MidCeiling",
				V(15.2, 0.05, 4),
				at(0, y + 5 - 0.83, 10),
				PLASTER,
				Enum.Material.Plaster,
				false
			)
			flight("FlightDown", -7.6, -0.4, y + 5, -1)
			-- Invisible divider between the flights.
			local divider =
				P("FlightDivider", V(0.4, 13, 7.8), at(0, y + 6.5, 4.1), RAIL, nil, true)
			divider.Transparency = 1
			-- Window over the mid landing.
			local wy = y + 5 + 4
			P(
				"WindowFrame",
				V(5.4, 3.8, 0.3),
				at(0, wy, 11.9),
				Color3.fromRGB(240, 238, 230),
				Enum.Material.Wood,
				false
			)
			local glass = P(
				"WindowGlass",
				V(4.8, 3.2, 0.1),
				at(0, wy, 11.85),
				Color3.fromRGB(168, 205, 226),
				Enum.Material.Glass,
				false
			)
			glass.Transparency, glass.Reflectance = 0.25, 0.1
			local sky = P(
				"WindowSky",
				V(4.8, 3.2, 0.1),
				at(0, wy, 11.98),
				Color3.fromRGB(190, 222, 240),
				Enum.Material.Neon,
				false
			)
			sky.CastShadow = false
			P(
				"Mullion",
				V(0.15, 3.2, 0.12),
				at(0, wy, 11.8),
				Color3.fromRGB(240, 238, 230),
				Enum.Material.Wood,
				false
			)
			P(
				"Sill",
				V(5.8, 0.25, 0.7),
				at(0, wy - 2, 11.6),
				Color3.fromRGB(230, 228, 220),
				nil,
				false
			)
			P(
				"Radiator",
				V(3.6, 1.6, 0.35),
				at(0, y + 5 + 1.2, 11.7),
				Color3.fromRGB(220, 220, 214),
				Enum.Material.Metal,
				false
			)
			for r = -4, 4 do
				P(
					"RadiatorFin",
					V(0.12, 1.5, 0.45),
					at(r * 0.4, y + 5 + 1.2, 11.65),
					Color3.fromRGB(205, 205, 198),
					Enum.Material.Metal,
					false
				)
			end
			local wall = P(
				"MidLamp",
				V(0.8, 0.5, 0.4),
				at(-3.5, y + 5 + 4.6, 11.75),
				Color3.fromRGB(255, 244, 214),
				Enum.Material.Neon,
				false
			)
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color, light.Shadows =
				12, 0.45, Color3.fromRGB(255, 232, 196), false
			light.Parent = wall
		else
			-- Top floor: guard rail where the next flight would start.
			P("TopRail", V(0.2, 0.18, 7.2), at(4, y + 3.2, 0.2), WOOD, Enum.Material.Wood, false).CFrame = CFrame.new(
				4,
				y + 3.2,
				0.2
			) * CFrame.Angles(0, math.pi / 2, 0)
			local guard = P("TopGuard", V(7.4, 4, 0.3), at(4, y + 2, 0.2), RAIL, nil, true)
			guard.Transparency = 1
			for j = 0, 6 do
				P(
					"Baluster",
					V(0.1, 3.1, 0.1),
					at(0.8 + j, y + 1.55, 0.2),
					RAIL,
					Enum.Material.Metal,
					false
				)
			end
		end
		-- Landing ceiling lamp.
		local lampY = y + H - 1.1
		P("LampCord", V(0.08, 0.6, 0.08), at(0, lampY + 0.5, -6), RAIL, nil, false)
		local bulb = P(
			"LampShade",
			V(1.1, 0.5, 1.1),
			at(0, lampY, -6),
			Color3.fromRGB(255, 246, 220),
			Enum.Material.Neon,
			false
		)
		bulb.Shape = Enum.PartType.Ball
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Color, light.Shadows =
			16, 0.55, Color3.fromRGB(255, 230, 190), false
		light.Parent = bulb
		-- Floor number painted on the wall facing the stairs, beside the radiator.
		local plate = P("FloorNumber", V(1.6, 2, 0.05), at(4, y + 6, -11.94), PAINT, nil, false)
		plate.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.LightInfluence = Enum.NormalId.Back, Vector2.new(160, 200), 1
		gui.Parent = plate
		local label = Instance.new("TextLabel")
		label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		label.Text, label.TextScaled, label.Font = tostring(k + 1), true, Enum.Font.GothamBlack
		label.TextColor3, label.AutoLocalize = PAINT_EDGE, false
		label.Parent = gui
		if k > 0 then
			P(
				"Radiator",
				V(3.2, 1.6, 0.35),
				at(-4, y + 1.2, -11.7),
				Color3.fromRGB(220, 220, 214),
				Enum.Material.Metal,
				false
			)
		end
	end

	-- Flat doors.
	local doors = Instance.new("Folder")
	doors.Name, doors.Parent = "FlatDoors", model
	local positions = { [1] = { -1, -9 }, [2] = { -1, -3 }, [3] = { 1, -9 }, [4] = { 1, -3 } }
	for level, slots in Layout.Slots do
		local y = (level - 1) * H
		for _, slot in slots do
			local side, z = positions[slot][1], positions[slot][2]
			local face = -side -- door faces into the landing
			local x = side * 7.9
			local group = Instance.new("Model")
			group.Name = string.format("Flat_%d_%d", level - 1, slot)
			group.Parent = doors
			local rot = CFrame.Angles(0, if side < 0 then -math.pi / 2 else math.pi / 2, 0)
			local function D(
				name: string,
				size: Vector3,
				offset: Vector3,
				color: Color3,
				material: Enum.Material?
			): BasePart
				return P(
					name,
					size,
					CFrame.new(x + face * offset.Z, y + offset.Y, z + offset.X) * rot,
					color,
					material,
					false,
					group
				)
			end
			D(
				"Frame",
				V(3.9, 7.4, 0.2),
				V(0, 3.7, 0.05),
				Color3.fromRGB(68, 50, 40),
				Enum.Material.Wood
			)
			local leaf = D(
				"AptDoor",
				V(3.3, 6.9, 0.18),
				V(0, 3.45, 0.16),
				LEATHER[(level + slot) % #LEATHER + 1],
				Enum.Material.Fabric
			)
			leaf.CanQuery = true
			leaf:SetAttribute("Level", level - 1)
			leaf:SetAttribute("Slot", slot)
			-- Quilted leatherette: diagonal rows of brass studs.
			for row = 0, 5 do
				for col = 0, 2 do
					local u = -1.1 + col * 1.1 + (row % 2) * 0.55
					if u < 1.4 then
						D(
							"Stud",
							V(0.12, 0.12, 0.06),
							V(u, 1 + row * 1, 0.27),
							Color3.fromRGB(196, 160, 90),
							Enum.Material.Metal
						)
					end
				end
			end
			D(
				"Handle",
				V(0.5, 0.12, 0.14),
				V(1.15, 3.4, 0.3),
				Color3.fromRGB(196, 170, 110),
				Enum.Material.Metal
			)
			D(
				"Peephole",
				V(0.14, 0.14, 0.06),
				V(0, 5.6, 0.27),
				Color3.fromRGB(196, 170, 110),
				Enum.Material.Metal
			)
			D("Bell", V(0.28, 0.38, 0.1), V(2.25, 4.1, 0.08), Color3.fromRGB(236, 232, 220), nil)
			D(
				"BellButton",
				V(0.12, 0.12, 0.06),
				V(2.25, 4.15, 0.15),
				Color3.fromRGB(190, 60, 50),
				nil
			)
			local plate = D(
				"NumberPlate",
				V(0.9, 0.5, 0.06),
				V(0, 7.75, 0.1),
				Color3.fromRGB(30, 34, 38),
				Enum.Material.Metal
			)
			local gui = Instance.new("SurfaceGui")
			gui.Name, gui.Face, gui.CanvasSize, gui.LightInfluence =
				"AptNumber", Enum.NormalId.Front, Vector2.new(180, 100), 0.6
			gui.Parent = plate
			local label = Instance.new("TextLabel")
			label.Name, label.Size, label.BackgroundTransparency =
				"Number", UDim2.fromScale(1, 1), 1
			label.Text, label.TextScaled, label.Font = "", true, Enum.Font.GothamBold
			label.TextColor3, label.AutoLocalize = Color3.fromRGB(240, 220, 160), false
			label.Parent = gui
			D(
				"Mat",
				V(3.4, 0.06, 1.6),
				V(0, 0.03, 0.9),
				Color3.fromRGB(110, 70, 60),
				Enum.Material.Fabric
			).CFrame = CFrame.new(
				x + face * 1.0,
				y + 0.03,
				z
			) * rot
		end
	end

	-- Ground-floor lobby: mailboxes, entrance door, notice board.
	for row = 0, 2 do
		for col = 0, 5 do
			local zc = -5 + col * 0.72
			P(
				"Mailbox",
				V(0.5, 0.62, 0.66),
				at(-7.7, 2.6 + row * 0.68, zc),
				Color3.fromRGB(74, 104, 132),
				Enum.Material.Metal,
				false
			)
			P(
				"MailSlot",
				V(0.06, 0.06, 0.4),
				at(-7.42, 2.75 + row * 0.68, zc),
				Color3.fromRGB(28, 34, 40),
				nil,
				false
			)
		end
	end
	P(
		"NoticeBoard",
		V(0.15, 2.4, 2.4),
		at(-7.85, 4.4, -10),
		Color3.fromRGB(196, 168, 120),
		Enum.Material.Wood,
		false
	)
	for i = 0, 3 do
		P(
			"Notice",
			V(0.05, 0.9, 0.7),
			at(-7.76, 4.85 - (i % 2) * 1.0, -10.5 + math.floor(i / 2) * 1.0 + (i % 2) * 0.2),
			Color3.fromRGB(246, 244, 236),
			nil,
			false
		)
	end
	-- "Подъезд 2 · кв. 19–36", written by each client for its own porch.
	local entrance = P(
		"EntrancePlate",
		V(0.06, 0.9, 3.4),
		at(-7.88, 5.3, -3.2),
		Color3.fromRGB(28, 52, 92),
		Enum.Material.Metal,
		false
	)
	local sign = Instance.new("SurfaceGui")
	sign.Name, sign.Face, sign.CanvasSize, sign.LightInfluence =
		"EntranceSign", Enum.NormalId.Right, Vector2.new(400, 106), 0.6
	sign.Parent = entrance
	local text = Instance.new("TextLabel")
	text.Name, text.Size, text.BackgroundTransparency = "Text", UDim2.fromScale(1, 1), 1
	text.Text, text.TextScaled, text.Font = "", true, Enum.Font.GothamBold
	text.TextColor3, text.AutoLocalize = Color3.fromRGB(240, 240, 236), false
	text.Parent = sign
	-- Housing directory (the board itself is added by HouseholdWorld).
	local directory =
		P("DirectoryAnchor", V(0.45, 2.4, 1.6), at(-7.7, 4.4, -7.4), PLASTER, nil, false)
	directory.Transparency = 1
	local exit = P(
		"Exit",
		V(3.6, 7, 0.3),
		at(0, 3.5, -11.85),
		Color3.fromRGB(44, 54, 58),
		Enum.Material.Metal,
		false
	)
	exit.CanQuery = true
	P(
		"ExitFrame",
		V(4.2, 7.5, 0.25),
		at(0, 3.75, -11.95),
		Color3.fromRGB(30, 36, 40),
		Enum.Material.Metal,
		false
	)
	P(
		"Intercom",
		V(0.6, 0.9, 0.15),
		at(2.6, 4.2, -11.85),
		Color3.fromRGB(60, 64, 68),
		Enum.Material.Metal,
		false
	)
	P(
		"DoorMat",
		V(3.6, 0.06, 2),
		at(0, 0.03, -10.6),
		Color3.fromRGB(70, 60, 54),
		Enum.Material.Fabric,
		false
	)
	local spawn =
		P("SpawnIn", V(1, 1, 1), CFrame.lookAt(V(-2, 3, -3.5), V(-2, 3, 4)), PLASTER, nil, false)
	spawn.Transparency = 1
	model.PrimaryPart = origin
	return model
end

return table.freeze(Room)
