--!strict
-- Absolute high-water scores make a retry after an unknown write outcome safe.
local Index = {}
function Index.memory(): any
	local groups = {}
	local function get(week: number, category: string)
		local k = tostring(week) .. category
		groups[k] = groups[k] or {}
		return groups[k]
	end
	return {
		raise = function(week: number, category: string, userId: number, score: number)
			local v = get(week, category)
			v[userId] = math.max(v[userId] or 0, score)
		end,
		top = function(week: number, category: string)
			local rows = {}
			for uid, score in get(week, category) do
				if score > 0 then
					table.insert(rows, { UserId = uid, Value = score })
				end
			end
			table.sort(rows, function(a, b)
				return if a.Value == b.Value then a.UserId < b.UserId else a.Value > b.Value
			end)
			while #rows > 10 do
				table.remove(rows)
			end
			return rows
		end,
	}
end
function Index.live(): any
	assert(
		not game:GetService("RunService"):IsStudio(),
		"Ordered ranking uses only memory in Studio"
	)
	local stores = game:GetService("DataStoreService")
	local function store(week: number, category: string): OrderedDataStore
		return stores:GetOrderedDataStore("SamaraWeeklyRank_v1", tostring(week) .. "_" .. category)
	end
	return {
		raise = function(week: number, category: string, userId: number, value: number)
			store(week, category):UpdateAsync(tostring(userId), function(old)
				return if type(old) == "number" and old >= value then nil else value
			end)
		end,
		top = function(week: number, category: string)
			local rows = {}
			local page = store(week, category):GetSortedAsync(false, 10, 1):GetCurrentPage()
			for _, v in page do
				local userId = tonumber(v.key)
				if userId then
					table.insert(rows, { UserId = userId, Value = v.value })
				end
			end
			return rows
		end,
	}
end
return table.freeze(Index)
