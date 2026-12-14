--!strict
local Rules = {}
local ids = {}
local catalog = if game
	then require(game.ReplicatedStorage.Shared.world.PostcardCatalog)
	else require("../../shared/world/PostcardCatalog")
for _, row in catalog do
	ids[row.Id] = true
end
function Rules.count(value: any): number
	local n = 0
	for id, flag in value or {} do
		if ids[id] and flag == true then
			n += 1
		end
	end
	return n
end
function Rules.valid(value: any): boolean
	if value == nil then
		return true
	end
	if type(value) ~= "table" then
		return false
	end
	for id, flag in value do
		if not ids[id] or flag ~= true then
			return false
		end
	end
	return true
end
function Rules.canCollect(
	distance: number,
	alive: boolean,
	seated: boolean,
	indoors: boolean
): boolean
	return alive and not seated and not indoors and distance >= 0 and distance <= 10
end
function Rules.collect(data: any, id: string): (boolean, string)
	if not ids[id] or not Rules.valid(data.Postcards) then
		return false, "Invalid"
	end
	local cards = data.Postcards or {}
	if cards[id] then
		return false, "AlreadyOwned"
	end
	cards[id] = true
	data.Postcards = cards
	local n = Rules.count(cards)
	return true,
		if n == 5 then "Frame" elseif n == 10 then "Pin" elseif n == 20 then "Item" else "Found"
end
function Rules.snapshot(value: any): any
	local count = Rules.count(value)
	return { Found = table.clone(value or {}), Count = count, Revision = count }
end
return table.freeze(Rules)
