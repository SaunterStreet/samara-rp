--!strict
-- Coordinates are relative to a ScreenGui with CoreUISafeInsets.
-- v4: wider status pill, a round radar with a GPS turn strip underneath.
local Layout = {}
function Layout.measure(w: number, h: number, touch: boolean): any
	local margin = if w < 600 then 8 else 12
	local portrait = w < 540
	local compact = touch or w < 850 or h < 540
	local button = 48
	local gap = 6
	local info = if w >= 900 then 228 else 184
	local infoH = 40
	local questWidth = if portrait
		then w - margin * 2
		else math.min(
			if compact then 338 else 460,
			w - info - 2 * button - margin * 4 - gap * 3
		)
	local questX = if portrait
		then margin
		else math.clamp(
			(w - questWidth) / 2,
			info + margin + gap * 2,
			w - margin - 2 * button - gap * 3 - questWidth
		)
	local questY = if portrait then margin + button + gap else margin
	-- Two lines of plain-words hint under the title: a child reads the whole sentence.
	local questH = 70
	-- Short landscape phones keep the radar small enough to clear the steering pads.
	-- A bigger radar: a child should see the green route line without squinting.
	local mapSize = if compact then (if h < 300 then 92 else 118) else 188
	local mapY = if portrait then questY + questH + gap else margin + infoH + gap
	local gpsH = if compact then 26 else 30
	local gpsY = mapY + mapSize + 4
	local exitWidth = if touch then 56 else 82
	local pedalWidth = if compact then 52 else 60
	local pedalRow = h - margin - 54
	local accelX = w - margin - pedalWidth
	local brakeX = accelX - gap - pedalWidth
	local moreX = if touch then brakeX - button - gap else w - margin - button
	local exitX = moreX - gap - exitWidth
	local speedX = w - margin - 148
	local speedY = pedalRow - gap - 46
	return {
		margin = margin,
		gap = gap,
		button = button,
		info = info,
		infoH = infoH,
		portrait = portrait,
		compact = compact,
		questX = questX,
		questY = questY,
		questWidth = questWidth,
		questH = questH,
		mapY = mapY,
		mapSize = mapSize,
		gpsY = gpsY,
		gpsH = gpsH,
		phoneX = w - margin - button * 2 - gap,
		menuX = w - margin - button,
		exitX = exitX,
		moreX = moreX,
		speedX = speedX,
		speedY = speedY,
		pedalY = pedalRow,
		brakeX = brakeX,
		accelX = accelX,
		pedalW = pedalWidth,
		exitW = exitWidth,
	}
end
return Layout
