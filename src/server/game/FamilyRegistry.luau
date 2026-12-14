--!strict
-- A member's profile records the intended operation before the shared roster changes.
-- Recovery is safe on either side of either write, including an unknown UpdateAsync outcome.
local Rules = if script then require(script.Parent.HouseholdRules) else require("./HouseholdRules")
local Family = {}
local function userId(value: any): boolean
	return type(value) == "number" and value ~= 0 and value % 1 == 0 and math.abs(value) <= 1e12
end
local function validRecord(raw: any): boolean
	if
		type(raw) ~= "table"
		or raw.Version ~= 1
		or not userId(raw.Founder)
		or type(raw.Colour) ~= "number"
		or Rules.Colours[raw.Colour] == nil
		or type(raw.Name) ~= "string"
		or #raw.Name == 0
		or #raw.Name > 128
		or not utf8.len(raw.Name)
		or (raw.Preset ~= nil and not table.find(Rules.Presets, raw.Preset))
		or type(raw.Members) ~= "table"
		or (raw.Labels ~= nil and type(raw.Labels) ~= "table")
	then
		return false
	end
	local n = 0
	for id, member in raw.Members do
		local uid = if type(id) == "string" then tonumber(id) else nil
		n += 1
		if n > 6 or not userId(uid) or tostring(uid) ~= id or member ~= true then
			return false
		end
	end
	for id, label in raw.Labels or {} do
		if
			not raw.Members[id]
			or type(label) ~= "string"
			or #label > 128
			or not utf8.len(label)
		then
			return false
		end
	end
	return if n == 0
		then raw.Owner == nil
		else userId(raw.Owner) and raw.Members[tostring(raw.Owner)] == true
end
function Family.new(profiles: any, adapter: any): any
	local api = {}
	local function key(id: string): string
		return "Family_" .. id
	end
	function api.get(id: string): any
		if not Rules.guid(id) then
			return nil
		end
		local ok, record = pcall(adapter.get, adapter, key(id))
		return if ok and validRecord(record) then record else nil
	end
	function api.recover(uid: number): (boolean, string)
		local profile = profiles:get(uid)
		local f = profile and profile.Household.Family
		if not f or f.Phase == "Active" then
			return true, "Saved"
		end
		local rejected = false
		local ok, record = pcall(function()
			return adapter:update(key(f.Id), function(raw)
				rejected = false
				if raw ~= nil and not validRecord(raw) then
					-- Keep both the original record and the pending profile intent for recovery.
					return nil
				end
				local member = tostring(uid)
				if f.Phase == "Create" then
					if raw then
						if raw.Founder ~= uid or not raw.Members[member] then
							rejected = true
							return nil
						end
						return raw
					end
					return {
						Version = 1,
						Founder = uid,
						Owner = uid,
						Name = f.Name,
						Colour = f.Colour,
						Preset = f.Preset,
						Members = { [member] = true },
						Labels = { [member] = f.Label },
					}
				elseif f.Phase == "Join" then
					if not raw then
						rejected = true
						return nil
					end
					if raw.Members[member] then
						return raw
					end
					local count = 0
					for _ in raw.Members do
						count += 1
					end
					if not raw.Members[tostring(f.Sponsor)] or count >= 6 then
						rejected = true
						return nil
					end
					raw.Members[member] = true
					raw.Labels = raw.Labels or {}
					raw.Labels[member] = f.Label
					return raw
				elseif f.Phase == "Leave" then
					if not raw then
						rejected = true
						return nil
					end
					raw.Members[member] = nil
					if raw.Labels then
						raw.Labels[member] = nil
					end
					if raw.Owner == uid then
						local nextOwner = nil
						for id in raw.Members do
							local n = tonumber(id)
							if n and (not nextOwner or n < nextOwner) then
								nextOwner = n
							end
						end
						raw.Owner = nextOwner
					end
					return raw
				end
				return nil
			end)
		end)
		if not ok or (record == nil and not rejected) then
			return false, "Retry"
		end
		local saved, why = profiles:apply(
			uid,
			"family:commit:" .. (f.Token or f.Id .. f.Phase),
			function(data)
				local current = data.Household.Family
				if not current or current.Id ~= f.Id or current.Phase ~= f.Phase then
					return false, "Stale"
				end
				if rejected or f.Phase == "Leave" then
					data.Household.Family = nil
				else
					data.Household.Family = { Id = f.Id, Phase = "Active" }
				end
				return true, "Saved"
			end
		)
		return saved and not rejected, if rejected then "Unavailable" else why
	end
	function api.start(uid: number, intent: any): (boolean, string)
		local ok, why = profiles:apply(
			uid,
			"family:intent:" .. (intent.Token or intent.Id .. intent.Phase),
			function(data)
				local current = data.Household.Family
				if intent.Phase == "Leave" then
					if not current or current.Phase ~= "Active" or current.Id ~= intent.Id then
						return false, "Unavailable"
					end
				elseif current then
					return false, "Unavailable"
				end
				data.Household.Family = intent
				return true, "Saved"
			end
		)
		if not ok then
			return false, why
		end
		return api.recover(uid)
	end
	return api
end
return Family
