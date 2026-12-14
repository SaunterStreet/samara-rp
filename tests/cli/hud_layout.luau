--!strict
-- Run with the standalone Luau CLI. Width/height describe the safe canvas.
local Layout = require("../../src/client/ui/HUDLayout")
local function check(viewportWidth: number, viewportHeight: number, touch: boolean)
	local h = viewportHeight - 58
	local w = viewportWidth
	local l = Layout.measure(w, h, touch)
	local boxes = {}
	local function box(name: string, x: number, y: number, width: number, height: number)
		assert(
			x >= 0 and y >= 0 and x + width <= w and y + height <= h,
			name .. " outside safe area"
		)
		for _, b in boxes do
			local overlapX = math.min(x + width, b.x + b.width) - math.max(x, b.x)
			local overlapY = math.min(y + height, b.y + b.height) - math.max(y, b.y)
			assert(overlapX <= 0 or overlapY <= 0, name .. " overlaps " .. b.name)
		end
		table.insert(boxes, { name = name, x = x, y = y, width = width, height = height })
	end
	box("wallet", l.margin, l.margin, l.info, l.infoH)
	box("objective", l.questX, l.questY, l.questWidth, l.questH)
	box("radar", l.margin, l.mapY, l.mapSize, l.mapSize)
	box("gps", l.margin, l.gpsY, l.mapSize, l.gpsH)
	if w < 900 then
		box("clock", l.margin + l.mapSize + l.gap, l.mapY, 51, 24)
	end
	box("phone", l.phoneX, l.margin, l.button, l.button)
	box("menu", l.menuX, l.margin, l.button, l.button)
	box("speed", l.speedX, l.speedY, 148, 46)
	box("camera", l.speedX, l.speedY - 27, 148, 23)
	box("exit", l.exitX, l.pedalY, l.exitW, 48)
	box("more", l.moreX, l.pedalY, l.button, 48)
	if touch then
		box("steer left", l.margin, l.pedalY, 50, 54)
		box("steer right", l.margin + 56, l.pedalY, 50, 54)
		box("brake", l.brakeX, l.pedalY, l.pedalW, 54)
		box("gas", l.accelX, l.pedalY, l.pedalW, 54)
	end
	assert(l.button >= 44 and l.exitW >= 44 and l.questH >= 44)
end
for _, pair in
	{
		{ 360, 640 },
		{ 390, 844 },
		{ 640, 360 },
		{ 844, 390 },
		{ 705, 338 },
		{ 749, 388 },
		{
			1080,
			810,
		},
		{
			810,
			1080,
		},
	}
do
	check(pair[1], pair[2], true)
end
check(1920, 1080, false)
check(1078, 685, false)
print("HUD safe areas, 10 viewport/orientation profiles passed")
