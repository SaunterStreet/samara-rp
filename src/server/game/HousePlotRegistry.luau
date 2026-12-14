--!strict
-- A profile owns a home and a preferred address. Street occupancy belongs only to
-- the current server. Each additional household gets its own rural driveway.
local Rules = if script then require(script.Parent.HouseholdRules) else require("./HouseholdRules")
local Registry = {}
function Registry.availableAddress(name: string): boolean
	-- Edition 2 also surveyed Garden042. Its usable driveway ends at the neighbour's fence.
	return name:match("^Garden%d%d%d$") ~= nil and name ~= "Garden042"
end
function Registry.assignments(sites: { string }): any
	local byPlayer, bySite, eligible = {}, {}, {}
	for _, key in sites do
		eligible[key] = true
	end
	local api = {}
	function api.claim(uid: number, preferred: string): string
		if byPlayer[uid] then
			return byPlayer[uid]
		end
		local site = if eligible[preferred] and not bySite[preferred] then preferred else nil
		if not site then
			for _, candidate in sites do
				if not bySite[candidate] then
					site = candidate
					break
				end
			end
		end
		if not site then
			local n = 1
			repeat
				site = ("Rural%03d"):format(n)
				n += 1
			until not bySite[site]
		end
		byPlayer[uid], bySite[site] = site, uid
		return site
	end
	function api.release(uid: number)
		local site = byPlayer[uid]
		if site then
			byPlayer[uid], bySite[site] = nil, nil
		end
	end
	return api
end
function Registry.new(profiles: any, sites: { string }, prices: any): any
	local function complete(
		uid: number,
		id: string,
		action: string,
		revision: number,
		at: number
	): (boolean, string)
		if not Rules.guid(id) then
			return false, "Unavailable"
		end
		local preferred = if #sites > 0 then sites[math.abs(uid) % #sites + 1] else "Garden001"
		return profiles:apply(uid, "home:" .. id, function(data)
			local h = data.Household.Home
			if h.Revision ~= revision then
				return false, "Stale"
			end
			if h.PlotId then
				preferred = h.PlotId
			end
			local why = "Saved"
			if action == "Recover" then
				if h.Tier ~= "House" or h.PlotId or not Rules.active(h, at) then
					return false, "Unavailable"
				end
				h.Revision += 1
				if h.Tenure == "Owned" then
					h.Welcomed = true
				end
			elseif action == "Buy" or action == "Rent" then
				local ok, message = Rules.edit(
					data,
					action,
					{ Tier = "House", Revision = revision },
					prices,
					at,
					"Plot:" .. preferred
				)
				if not ok then
					return false, message
				end
				why = message
			else
				return false, "Unavailable"
			end
			h.PlotId, h.Building = preferred, "Plot:" .. preferred
			data.Household.PlotIntent = nil
			return true, why
		end)
	end
	local api = { begin = complete }
	function api.recover(uid: number): (boolean, string)
		local d = profiles:get(uid)
		local old = d and d.Household.PlotIntent
		if not old then
			return true, ""
		end
		local ok, why = complete(uid, old.Id, old.Action, old.Revision, old.At)
		if ok or not table.find({ "Stale", "Funds", "Unavailable" }, why) then
			return ok, why
		end
		-- Unfinished pre-release intents never charged the profile. Let the owner
		-- choose again if its original terms are no longer valid.
		return profiles:apply(uid, "plot-cancel:" .. old.Id, function(data)
			local pending = data.Household.PlotIntent
			if not pending or pending.Id ~= old.Id then
				return false, "Stale"
			end
			data.Household.PlotIntent = nil
			return true, "Saved"
		end)
	end
	return api
end
return table.freeze(Registry)
