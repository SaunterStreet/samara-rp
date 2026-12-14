--!strict
-- Shared layout of the apartment stairwell (подъезд). The server builds one physical
-- nine-storey room; each porch makes it its own house on the client: as many floors as
-- the building outside has, its own paint and doors, and its own flat numbers.
local Stairwell = {}

Stairwell.RoomId = "Stairwell"
Stairwell.Levels = 9
Stairwell.LevelHeight = 10
-- Doors on each landing, in numbering order. The ground floor keeps the left wall
-- for the mailboxes.
local GROUND = table.freeze({ 3, 4 })
local UPPER = table.freeze({ 1, 2, 3, 4 })
local slots = {}
for level = 1, Stairwell.Levels do
	slots[level] = if level == 1 then GROUND else UPPER
end
Stairwell.Slots = table.freeze(slots)

function Stairwell.porch(name: string): string?
	return string.match(name, "^TODO_(Porch%d+)_Entrance$")
end

local function index(porch: string): number
	return tonumber(string.match(porch, "%d+")) or 1
end

function Stairwell.perEntrance(floors: number): number
	return #GROUND + #UPPER * (floors - 1)
end

-- Which entrance of its building this porch is (1–3): flats continue from the
-- entrances before it, so neighbouring houses rarely share numbers.
function Stairwell.entrance(porch: string): number
	return index(porch) % 3 + 1
end

-- Storeys from the roof height above the porch door (about 11 studs a storey).
function Stairwell.floors(height: number?, house: string?): number
	if not height or height < 15 then
		return if house == "ApartmentKhrushchev" then 5 else Stairwell.Levels
	end
	return math.clamp(math.floor(height / 11 + 0.5), 3, Stairwell.Levels)
end

function Stairwell.number(porch: string, floors: number, level: number, slot: number): number?
	if level < 0 or level >= floors then
		return nil
	end
	local n = (Stairwell.entrance(porch) - 1) * Stairwell.perEntrance(floors)
	for l = 0, level - 1 do
		n += #Stairwell.Slots[l + 1]
	end
	for i, s in Stairwell.Slots[level + 1] do
		if s == slot then
			return n + i
		end
	end
	return nil
end

function Stairwell.range(porch: string, floors: number): (number, number)
	local first = (Stairwell.entrance(porch) - 1) * Stairwell.perEntrance(floors) + 1
	return first, first + Stairwell.perEntrance(floors) - 1
end

-- Deterministic door for an order ticket within the building's floors.
function Stairwell.pick(ticket: number, floors: number): (number, number)
	local doors = {}
	for level = 1, math.min(floors, Stairwell.Levels) do
		for _, slot in Stairwell.Slots[level] do
			table.insert(doors, { level - 1, slot })
		end
	end
	local d = doors[(ticket * 7) % #doors + 1]
	return d[1], d[2]
end

local PAINTS = {
	{ Color3.fromRGB(92, 132, 122), Color3.fromRGB(70, 104, 96) }, -- hospital green
	{ Color3.fromRGB(86, 116, 150), Color3.fromRGB(64, 90, 120) }, -- blue
	{ Color3.fromRGB(176, 150, 104), Color3.fromRGB(140, 116, 78) }, -- ochre
	{ Color3.fromRGB(130, 140, 146), Color3.fromRGB(100, 108, 114) }, -- grey
	{ Color3.fromRGB(150, 104, 92), Color3.fromRGB(118, 80, 70) }, -- brick red
	{ Color3.fromRGB(110, 140, 96), Color3.fromRGB(84, 110, 72) }, -- olive
}
local TILES = {
	Color3.fromRGB(166, 122, 96),
	Color3.fromRGB(150, 146, 138),
	Color3.fromRGB(140, 92, 72),
	Color3.fromRGB(176, 160, 128),
}
local LEATHER = {
	Color3.fromRGB(86, 52, 38),
	Color3.fromRGB(58, 40, 34),
	Color3.fromRGB(104, 44, 40),
	Color3.fromRGB(70, 72, 76),
	Color3.fromRGB(122, 96, 70),
	Color3.fromRGB(40, 44, 50),
	Color3.fromRGB(96, 70, 52),
}

export type Palette = {
	paint: Color3,
	edge: Color3,
	tile: Color3,
	door: (level: number, slot: number) -> Color3,
}

function Stairwell.palette(porch: string): Palette
	local i = index(porch)
	local paint = PAINTS[(i * 5) % #PAINTS + 1]
	return {
		paint = paint[1],
		edge = paint[2],
		tile = TILES[(i * 3) % #TILES + 1],
		door = function(level: number, slot: number): Color3
			return LEATHER[(i * 11 + level * 3 + slot * 5) % #LEATHER + 1]
		end,
	}
end

return table.freeze(Stairwell)
