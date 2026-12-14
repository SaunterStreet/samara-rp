--!strict
local Rules = {}
Rules.Tiers = { Dorm = 1, Panel = 2, Modern = 3, House = 4 }
Rules.Radius = { Dorm = 7, Panel = 10, Modern = 13, House = 16 } -- floor coordinates in two-stud cells
Rules.Contents = {
	Chair = { Price = 60, W = 1, D = 1 },
	Table = { Price = 160, W = 3, D = 2 },
	Bed = { Price = 360, W = 2, D = 4 },
	Sofa = { Price = 290, W = 3, D = 2 },
	Shelf = { Price = 180, W = 2, D = 1 },
	Closet = { Price = 260, W = 2, D = 1 },
	Plant = { Price = 70, W = 1, D = 1 },
	Lamp = { Price = 95, W = 1, D = 1 },
	Desk = { Price = 210, W = 3, D = 2 },
	Rug = { Price = 75, W = 2, D = 2 },
	WinterGlobe = { Price = 0, W = 1, D = 1, GiftOnly = true },
	WinterPine = { Price = 0, W = 1, D = 1, GiftOnly = true },
	WinterLantern = { Price = 0, W = 1, D = 1, GiftOnly = true },
}
Rules.Housewarming = 400
Rules.Garden =
	{ Flowers = 55, VegetableBed = 90, OrchardTree = 210, GardenBench = 135, PicnicTable = 245 }
Rules.GardenSlots = 6
Rules.Finishes = { Wall = { "Linen", "Sage", "Blue" }, Floor = { "Oak", "Walnut", "Stone" } }
Rules.Colours = { "#29827C", "#396ACA", "#9066C8", "#B35F75", "#A37325", "#4E8653" }
Rules.Presets = { "Volga", "Orbit", "Sunrise" }
local function int(v: any, lo: number, hi: number): boolean
	return type(v) == "number" and v % 1 == 0 and v >= lo and v <= hi
end
function Rules.new(): any
	return {
		Version = 1,
		Home = {
			Tier = "",
			Tenure = "None",
			Expires = 0,
			Access = "Friends",
			Building = "",
			Revision = 0,
			NextId = 1,
			Items = {},
		},
	}
end
local function dims(row: any): (number, number)
	local def = Rules.Contents[row.Kind]
	return if row.R % 2 == 0 then def.W else def.D, if row.R % 2 == 0 then def.D else def.W
end
local function fits(home: any, row: any, skip: any): boolean
	local radius = Rules.Radius[home.Tier]
	if
		not radius
		or not Rules.Contents[row.Kind]
		or not int(row.R, 0, 3)
		or not int(row.X, -radius, radius)
		or not int(row.Z, -radius, radius)
	then
		return false
	end
	local w, d = dims(row)
	if row.X + w > radius or row.Z + d > radius then
		return false
	end
	-- Keep a clear entrance and exit at the centre of the south wall.
	if row.X < 2 and row.X + w > -2 and row.Z + d > radius - 3 then
		return false
	end
	for _, other in home.Items do
		if other.Id ~= skip then
			local ow, od = dims(other)
			if
				row.X < other.X + ow
				and row.X + w > other.X
				and row.Z < other.Z + od
				and row.Z + d > other.Z
			then
				return false
			end
		end
	end
	return true
end
function Rules.active(home: any, now: number): boolean
	return home.Tenure == "Owned" or (home.Tenure == "Rented" and home.Expires > now)
end
function Rules.guid(id: any): boolean
	return type(id) == "string" and #id == 36 and id:match("^[%x%-]+$") ~= nil
end
function Rules.valid(h: any): boolean
	if type(h) ~= "table" or h.Version ~= 1 or type(h.Home) ~= "table" then
		return false
	end
	local home = h.Home
	if
		not (
			home.Tier == "" and home.Tenure == "None"
			or Rules.Tiers[home.Tier] and (home.Tenure == "Rented" or home.Tenure == "Owned")
		)
		or not int(home.Expires, 0, 1e11)
		or not int(home.NextId, 1, 1e9)
		or not int(home.Revision, 0, 1e9)
		or type(home.Building) ~= "string"
		or #home.Building > 160
		or not table.find({ "All", "Friends", "Nobody" }, home.Access)
		or (home.Wall ~= nil and not table.find(Rules.Finishes.Wall, home.Wall))
		or (home.Floor ~= nil and not table.find(Rules.Finishes.Floor, home.Floor))
		or type(home.Items) ~= "table"
		or #home.Items > 150
	then
		return false
	end
	if
		home.PlotId ~= nil
		and (
			type(home.PlotId) ~= "string"
			or not home.PlotId:match("^Garden%d%d%d$")
			or home.Tier ~= "House"
		)
	then
		return false
	end
	if home.Welcomed ~= nil and type(home.Welcomed) ~= "boolean" then
		return false
	end
	if home.Garden ~= nil then
		if type(home.Garden) ~= "table" then
			return false
		end
		for key, row in home.Garden do
			if
				type(key) ~= "string"
				or not key:match("^[1-6]$")
				or type(row) ~= "table"
				or not Rules.Garden[row.Kind]
				or not int(row.R, 0, 3)
			then
				return false
			end
		end
	end
	if h.PlotIntent ~= nil then
		local r = h.PlotIntent
		if
			type(r) ~= "table"
			or not Rules.guid(r.Id)
			or not table.find({ "Rent", "Buy", "Recover" }, r.Action)
			or not int(r.At, 0, 1e11)
			or not int(r.Revision, 0, 1e9)
		then
			return false
		end
	end
	if home.Stored ~= nil then
		if type(home.Stored) ~= "table" then
			return false
		end
		for kind, qty in home.Stored do
			if not Rules.Contents[kind] or not int(qty, 1, 999) then
				return false
			end
		end
	end
	local seen = {}
	local n = 0
	for i, v in home.Items do
		n += 1
		if
			not int(i, 1, #home.Items)
			or type(v) ~= "table"
			or not int(v.Id, 1, home.NextId - 1)
			or seen[v.Id]
			or not Rules.Contents[v.Kind]
			or not int(v.R, 0, 3)
			or not int(v.X, -16, 16)
			or not int(v.Z, -16, 16)
		then
			return false
		end
		seen[v.Id] = true
	end
	if n ~= #home.Items then
		return false
	end
	local f = h.Family
	return f == nil
		or (
			type(f) == "table"
			and Rules.guid(f.Id)
			and table.find({ "Create", "Join", "Active", "Leave" }, f.Phase) ~= nil
			and (f.Phase ~= "Create" or (type(f.Name) == "string" and #f.Name <= 128 and int(
				f.Colour,
				1,
				#Rules.Colours
			)))
			and (f.Phase ~= "Join" or (type(f.Sponsor) == "number" and f.Sponsor % 1 == 0))
		)
end
function Rules.edit(
	data: any,
	action: string,
	args: any,
	prices: any,
	now: number,
	building: string?
): (boolean, string)
	local h = data.Household.Home
	if type(args) ~= "table" or args.Revision ~= h.Revision or h.Revision >= 1e9 then
		return false, "Stale"
	end
	local cost, reward = 0, 0
	if action == "Buy" or action == "Rent" then
		local tier = args.Tier
		if
			not Rules.Tiers[tier]
			or not building
			or #building == 0
			or (Rules.Tiers[h.Tier] or 0) > Rules.Tiers[tier]
			or (
				h.Tier == tier
				and (h.Tenure == "Owned" or (action == "Rent" and Rules.active(h, now)))
			)
		then
			return false, "Unavailable"
		end
		cost = prices[tier][action]
		if data.Balance < cost then
			return false, "Funds"
		end
		if action == "Buy" and not h.Welcomed then
			if h.Tenure ~= "Owned" then
				reward = Rules.Housewarming
			end
			h.Welcomed = true
		end
		h.Tier, h.Tenure, h.Expires, h.Building =
			tier,
			if action == "Buy" then "Owned" else "Rented",
			if action == "Rent" then now + 7 * 86400 else 0,
			building
	elseif not Rules.active(h, now) then
		return false, "NoHome"
	elseif action == "GardenPlace" or action == "GardenRemove" then
		if h.Tier ~= "House" or not h.PlotId or not int(args.Slot, 1, Rules.GardenSlots) then
			return false, "Unavailable"
		end
		local key = tostring(args.Slot)
		local current = h.Garden and h.Garden[key]
		if action == "GardenRemove" then
			if not current then
				return false, "Unavailable"
			end
			h.Garden[key] = nil
		else
			if not Rules.Garden[args.Kind] or not int(args.R, 0, 3) then
				return false, "Unavailable"
			end
			if current and current.Kind == args.Kind then
				if current.R == args.R then
					return false, "Unavailable"
				end
			else
				if current then
					return false, "NoSpace"
				end
				cost = Rules.Garden[args.Kind]
			end
			if data.Balance < cost then
				return false, "Funds"
			end
			h.Garden = h.Garden or {}
			h.Garden[key] = { Kind = args.Kind, R = args.R }
		end
	elseif action == "Finish" then
		local surface = args.Surface
		if not Rules.Finishes[surface] or not table.find(Rules.Finishes[surface], args.Finish) then
			return false, "Unavailable"
		end
		h[surface] = args.Finish
	elseif action == "Access" then
		if not table.find({ "All", "Friends", "Nobody" }, args.Access) then
			return false, "Unavailable"
		end
		h.Access = args.Access
	elseif action == "Place" or action == "Move" or action == "Remove" then
		local index = nil
		if action ~= "Place" then
			for i, v in h.Items do
				if v.Id == args.Id then
					index = i
					break
				end
			end
			if not index then
				return false, "Unavailable"
			end
		end
		if action == "Remove" then
			local kind = h.Items[index :: number].Kind
			if Rules.Contents[kind].GiftOnly then
				local stored = h.Stored or {}
				if (stored[kind] or 0) >= 999 then
					return false, "Limit"
				end
				stored[kind] = (stored[kind] or 0) + 1
				h.Stored = stored
			end
			table.remove(h.Items, index :: number)
		else
			local kind = if index then h.Items[index].Kind else args.Kind
			if not Rules.Contents[kind] then
				return false, "Unavailable"
			end
			local item = {
				Kind = kind,
				Id = if index then args.Id else h.NextId,
				X = args.X,
				Z = args.Z,
				R = args.R,
			}
			if not fits(h, item, if index then item.Id else nil) then
				return false, "NoSpace"
			end
			if index then
				h.Items[index] = item
			else
				if #h.Items >= 150 or h.NextId >= 1e9 then
					return false, "Limit"
				end
				local free = if h.Stored then h.Stored[kind] or 0 else 0
				if Rules.Contents[kind].GiftOnly and free <= 0 then
					return false, "Unavailable"
				end
				cost = if free > 0 then 0 else Rules.Contents[kind].Price
				if data.Balance < cost then
					return false, "Funds"
				end
				if free > 0 then
					h.Stored[kind] = if free == 1 then nil else free - 1
				end
				table.insert(h.Items, item)
				h.NextId += 1
			end
		end
	else
		return false, "Unavailable"
	end
	data.Balance += reward - cost
	h.Revision += 1
	return true, if reward > 0 then "Housewarming" else "Saved"
end
function Rules.admitted(
	access: string,
	owner: boolean,
	family: boolean,
	friend: boolean,
	invited: boolean
): boolean
	return owner or family or invited or access == "All" or (access == "Friends" and friend)
end
return table.freeze(Rules)
