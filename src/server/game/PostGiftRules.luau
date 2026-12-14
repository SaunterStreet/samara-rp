--!strict
local catalog = if game
	then require(game.ReplicatedStorage.Shared.civic.PostGiftCatalog)
	else require("../../shared/civic/PostGiftCatalog")
local lifestyle = if game
	then require(script.Parent.LifestyleRules)
	else require("./LifestyleRules")
local Today = if game then require(script.Parent.TodayRules) else require("./TodayRules")
local Rules = { Interval = 20 * 60 * 60 }
local byId = {}
for _, item in catalog do
	byId[item.Id] = item
end
function Rules.new(): any
	return { LastAt = 0, Received = {}, Claims = 0 }
end
local function integer(n: any, max: number): boolean
	return type(n) == "number" and n >= 0 and n <= max and n % 1 == 0
end
function Rules.valid(p: any): boolean
	if p == nil then
		return true
	end
	if
		type(p) ~= "table"
		or not integer(p.LastAt, 1e11)
		or not integer(p.Claims, 1e9)
		or type(p.Received) ~= "table"
	then
		return false
	end
	local n = 0
	for id, value in p.Received do
		if not byId[id] or value ~= true then
			return false
		end
		n += 1
	end
	return n <= p.Claims
		and (if p.Claims == 0 then p.Last == nil and p.LastAt == 0 else p.Received[p.Last] == true)
end
function Rules.atCounter(
	interior: unknown,
	health: number,
	seated: boolean,
	distance: number
): boolean
	return interior == "PostOffice"
		and health > 0
		and not seated
		and distance >= 0
		and distance <= 8.5
end
function Rules.status(p: any, now: number): any
	local at = if p and p.Claims > 0 then p.LastAt + Rules.Interval else 0
	return { Ready = now >= at, NextAt = at, Last = if p then p.Last else nil }
end
function Rules.claim(data: any, now: number, roll: number): (boolean, string)
	-- This pure guard is repeated inside the profile transaction. Coordinates never come from the phone.
	if not Today.unlocked(data) then
		return false, "Locked"
	end
	if not integer(now, 1e11) or not integer(roll, 2 ^ 31 - 1) then
		return false, "Invalid"
	end
	local p = data.PostGift or Rules.new()
	if not Rules.status(p, now).Ready then
		return false, "Waiting"
	end
	if p.Claims >= 1e9 then
		return false, "Full"
	end
	local owned = lifestyle.owned(data.Immersion.Lifestyle)
	local home = data.Household.Home
	local stored = home.Stored or {}
	local furniture = {}
	for _, v in home.Items do
		furniture[v.Kind] = true
	end
	local fresh, repeatable = {}, {}
	for _, item in catalog do
		local already = p.Received[item.Id]
		if item.Kind == "Wear" then
			already = already or owned[item.Id]
		elseif item.Kind == "Furniture" then
			if (stored[item.Id] or 0) >= 999 then
				continue
			end
			table.insert(repeatable, item)
			already = already or furniture[item.Id] or (stored[item.Id] or 0) > 0
		end
		if not already then
			table.insert(fresh, item)
		end
	end
	local choices = if #fresh > 0 then fresh else repeatable
	if #choices == 0 then
		return false, "Full"
	end
	local result = choices[1 + (roll % #choices)]
	if result.Kind == "Wear" then
		owned[result.Id] = true
		lifestyle.migrate(data.Immersion).Wardrobe = owned
	elseif result.Kind == "Furniture" then
		stored[result.Id] = (stored[result.Id] or 0) + 1
		home.Stored = stored
	end
	p.Last, p.LastAt, p.Claims = result.Id, now, p.Claims + 1
	p.Received[result.Id] = true
	data.PostGift = p
	return true, result.Id
end
return table.freeze(Rules)
