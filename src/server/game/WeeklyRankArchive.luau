--!strict
-- Closed standings can advance when another server recovers a confirmed profile
-- score. UpdateAsync unions the two top tens, including concurrent submissions.
local Archive = {}
local function before(a: any, b: any): boolean
	return if a.Value == b.Value then a.UserId < b.UserId else a.Value > b.Value
end
local function merge(old: any, incoming: any): any
	local scores, rows = {}, {}
	for _, page in { old, incoming } do
		for _, row in page do
			scores[row.UserId] = math.max(scores[row.UserId] or 0, row.Value)
		end
	end
	for uid, value in scores do
		table.insert(rows, { UserId = uid, Value = value })
	end
	table.sort(rows, before)
	while #rows > 10 do
		table.remove(rows)
	end
	return rows
end
local function lookup(rows: any, uid: number): number?
	for _, r in rows do
		if r.UserId == uid then
			return r.Value
		end
	end
	return nil
end
local function same(a: any, b: any): boolean
	if #a ~= #b then
		return false
	end
	for i, r in a do
		if r.UserId ~= b[i].UserId or r.Value ~= b[i].Value then
			return false
		end
	end
	return true
end
function Archive.new(
	ordered: any,
	journal: any,
	rules: any,
	blocked: (number, string) -> boolean,
	clock: (() -> number)?
): any
	local monotonic = clock or os.clock
	local cached, busy = {}, {}
	local archive = {}
	function archive:clear()
		table.clear(cached)
	end
	local function refresh(k: string, week: number, category: string, candidate: any?): any?
		local slot = cached[k]
		local fresh = slot and monotonic() < slot.untilTime
		local rows = if fresh then slot.rows else journal:get(k)
		local sample = if fresh then {} else ordered.top(week, category)
		-- On first settlement the sorted index can lag our successful raise.
		-- Wait for a plausible first page before granting provisional places.
		if not rows and candidate and (lookup(sample, candidate.UserId) or 0) < candidate.Value then
			if #sample < 10 or before(candidate, sample[#sample]) then
				return nil
			end
		end
		if not rows and not candidate and #sample == 0 then
			return nil
		end
		local changes = if candidate then merge(sample, { candidate }) else sample
		local nextRows = merge(rows or {}, changes)
		if not rows or not same(rows, nextRows) then
			nextRows = journal:update(k, function(remote)
				return merge(remote or {}, nextRows)
			end)
		end
		if not nextRows then
			return nil
		end
		cached[k] =
			{ rows = nextRows, untilTime = if fresh then slot.untilTime else monotonic() + 45 }
		return nextRows
	end
	local function page(week: number, category: string, candidate: any?): any?
		local k = "WeeklyWinners_v2_" .. week .. "_" .. category
		if busy[k] then
			return nil
		end
		busy[k] = true
		local ok, result = pcall(refresh, k, week, category, candidate)
		busy[k] = nil
		if not ok then
			error(result)
		end
		return result
	end
	function archive:project(week: number, category: string, uid: number, value: number): boolean
		return page(week, category, { UserId = uid, Value = value }) ~= nil
	end
	function archive:member(week: number, category: string, uid: number): boolean?
		local rows = page(week, category, nil)
		if not rows then
			return nil
		end
		return lookup(rows, uid) ~= nil
	end
	function archive:resolve(week: number, uid: number, record: any): any?
		local earned = {}
		for _, category in rules.categories do
			local value = rules.encode(record, category)
			if value > 0 then
				if blocked(week, category) then
					return nil
				end
				ordered.raise(week, category, uid, value)
				local rows = page(week, category, { UserId = uid, Value = value })
				if not rows then
					return nil
				end
				earned[category] = lookup(rows, uid) ~= nil
			end
		end
		return earned
	end
	return archive
end
return table.freeze(Archive)
