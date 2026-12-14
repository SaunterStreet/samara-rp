--!strict
-- Only catalogue indices cross the network. Plates contain fictional combinations.
local Finish = {}
Finish.Plates = table.freeze({ "", "А 007 МР", "В 063 ОТ", "К 777 СА", "М 555 ВО" })
Finish.Stickers = table.freeze({ "None", "River", "Sun" })
Finish.RimCount = 5
Finish.Default = table.freeze({ Rim = 1, Tint = 1, Plate = 1, Coat = 1 })
function Finish.valid(looks: any): boolean
	if type(looks) ~= "table" then
		return false
	end
	for key, max in { Rim = Finish.RimCount, Tint = 3, Plate = #Finish.Plates } do
		local n = looks[key]
		if type(n) ~= "number" or n % 1 ~= 0 or n < 1 or n > max then
			return false
		end
	end
	if looks.Coat ~= nil and looks.Coat ~= 1 and looks.Coat ~= 2 then
		return false
	end
	local sticker = looks.Sticker
	return sticker == nil
		or (
			type(sticker) == "number"
			and sticker % 1 == 0
			and sticker >= 1
			and sticker <= #Finish.Stickers
		)
end
function Finish.plate(id: string, userId: number, index: number): string
	if index ~= 1 then
		return Finish.Plates[index] .. "  |  63"
	end
	local seed = math.abs(userId) % 999
	for i = 1, #id do
		seed = (seed * 31 + string.byte(id, i)) % 999
	end
	return string.format("С %03d РА  |  63", seed + 1)
end
return table.freeze(Finish)
