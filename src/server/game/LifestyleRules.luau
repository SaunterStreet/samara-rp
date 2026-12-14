--!strict
local Rules = {}
local prices = {
	Coffee = 35,
	Pizza = 65,
	Bag = 80,
	Folder = 35,
	Umbrella = 120,
	Apple = 12,
	Bread = 25,
	Water = 18,
}
Rules.prices = table.freeze(prices)
local garmentPrices = {
	Denim = 80,
	Sweater = 50,
	Jacket = 95,
	Hoodie = 65,
	Varsity = 90,
	Sailor = 55,
	Polo = 45,
	Jeans = 65,
	Chinos = 55,
	Joggers = 50,
	Cargo = 75,
	Shorts = 35,
	Dungarees = 85,
	Flares = 70,
	Trainers = 60,
	Boots = 85,
	Loafers = 65,
	Sandals = 40,
	HighTops = 80,
	DeckShoes = 60,
	SlipOns = 45,
	Beanie = 30,
	Cap = 35,
	Beret = 40,
	Sunhat = 55,
	Bucket = 35,
	Visor = 25,
	Earmuffs = 40,
	Scarf = 30,
	Satchel = 70,
	Tie = 30,
	Backpack = 80,
	BowTie = 25,
	HipBag = 45,
	Crossbody = 65,
}
Rules.garmentPrices = table.freeze(garmentPrices)
function Rules.owned(s: any): any
	if s and s.Wardrobe then
		return table.clone(s.Wardrobe)
	end
	local owned = {}
	if s then
		for _, look in s.Looks do
			for _, style in look do
				if garmentPrices[style] then
					owned[style] = true
				end
			end
		end
	end
	return owned
end
function Rules.migrate(i: any): any
	if not i.Lifestyle then
		i.Lifestyle = { Version = 1, Stock = {}, Looks = {}, Active = 0 }
	end
	return i.Lifestyle
end
function Rules.outfit(catalog: any, look: any): boolean
	if type(look) ~= "table" then
		return false
	end
	for _, key in catalog.Categories do
		if not table.find(catalog.Styles[key], look[key]) then
			return false
		end
	end
	for key, value in look do
		if catalog.Styles[key] then
			continue
		end
		local category = type(key) == "string" and key:match("^(%a+)Tint$")
		if
			not category
			or not catalog.TintCategories[category]
			or not table.find(catalog.Tints, value)
		then
			return false
		end
	end
	return true
end
function Rules.valid(catalog: any, s: any): boolean
	if s == nil then
		return true
	end
	if
		type(s) ~= "table"
		or s.Version ~= 1
		or type(s.Stock) ~= "table"
		or type(s.Looks) ~= "table"
		or type(s.Active) ~= "number"
		or s.Active % 1 ~= 0
		or s.Active < 0
		or s.Active > 3
	then
		return false
	end
	if
		s.Hunger ~= nil
		and (type(s.Hunger) ~= "number" or s.Hunger ~= s.Hunger or s.Hunger < 0 or s.Hunger > 100)
	then
		return false
	end
	if s.Wardrobe ~= nil then
		if type(s.Wardrobe) ~= "table" then
			return false
		end
		for style, owned in s.Wardrobe do
			if not garmentPrices[style] or owned ~= true then
				return false
			end
		end
	end
	for id, amount in s.Stock do
		if
			not prices[id]
			or type(amount) ~= "number"
			or amount % 1 ~= 0
			or amount < 1
			or amount > 12
		then
			return false
		end
	end
	for slot, look in s.Looks do
		if slot ~= "1" and slot ~= "2" and slot ~= "3" then
			return false
		end
		if not Rules.outfit(catalog, look) then
			return false
		end
	end
	return s.Active == 0 or s.Looks[tostring(s.Active)] ~= nil
end
function Rules.buy(data: any, catalog: any, shop: string, id: string): (boolean, string)
	if not prices[id] or not table.find(catalog.Stores[shop] or {}, id) then
		return false, "Invalid"
	end
	local s = Rules.migrate(data.Immersion)
	if (s.Stock[id] or 0) >= 12 then
		return false, "Full"
	end
	if data.Balance < prices[id] then
		return false, "Funds"
	end
	s.Stock[id] = (s.Stock[id] or 0) + 1
	data.Balance -= prices[id]
	return true, "Bought"
end
-- Hunger: 100 is full, 0 is starving. A full stomach lasts about an hour of play.
-- The level drains in server memory and is written to the profile with every meal.
Rules.HungerMax = 100
Rules.HungerSeconds = 36
Rules.nourishment = table.freeze({ Pizza = 40, Bread = 25, Apple = 12, Coffee = 8, Water = 6 })
function Rules.hunger(s: any): number
	local value = s and s.Hunger
	return if type(value) == "number" and value == value
		then math.clamp(value, 0, Rules.HungerMax)
		else Rules.HungerMax
end
function Rules.consume(data: any, catalog: any, id: string, current: number?): (boolean, string)
	local s = Rules.migrate(data.Immersion)
	if not catalog.Items[id] or not catalog.Items[id].food or (s.Stock[id] or 0) < 1 then
		return false, "Empty"
	end
	s.Stock[id] = if s.Stock[id] == 1 then nil else s.Stock[id] - 1
	local now = if type(current) == "number"
		then math.clamp(current, 0, Rules.HungerMax)
		else Rules.hunger(s)
	s.Hunger = math.min(Rules.HungerMax, math.floor(now + (Rules.nourishment[id] or 0) + 0.5))
	return true, "Consumed"
end
function Rules.save(data: any, catalog: any, slot: any, look: any): (boolean, string)
	if
		type(slot) ~= "number"
		or slot % 1 ~= 0
		or slot < 1
		or slot > 3
		or not Rules.outfit(catalog, look)
	then
		return false, "Invalid"
	end
	local s = Rules.migrate(data.Immersion)
	local wardrobe = Rules.owned(s)
	local total = 0
	for _, category in catalog.Categories do
		local style = look[category]
		if garmentPrices[style] and not wardrobe[style] then
			total += garmentPrices[style]
			wardrobe[style] = true
		end
	end
	if total > data.Balance then
		return false, "Funds"
	end
	data.Balance -= total
	s.Wardrobe = wardrobe
	s.Looks[tostring(slot)] = table.clone(look)
	s.Active = slot
	return true, "Saved"
end
return table.freeze(Rules)
