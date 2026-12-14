--!strict
-- Only committed profile totals are projected into the global sorted index.
-- Closed-week participation stays in the profile until its award is resolved.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Rules = require(script.Parent.WeeklyRankRules)
local Index = require(script.Parent.Parent.data.WeeklyOrderedIndex)
local Archive = require(script.Parent.WeeklyRankArchive)
local Service = {}
local SETTLE_SECONDS = 300
local function ranked(rows: any)
	table.sort(rows, function(a, b)
		return if a.Value == b.Value then a.UserId < b.UserId else a.Value > b.Value
	end)
	while #rows > 10 do
		table.remove(rows)
	end
	return rows
end
function Service.new(
	profiles: any,
	adapter: any,
	isolated: any?,
	onBadgeChange: ((Player) -> ())?
): any
	assert(
		isolated == nil or Run:IsStudio() and adapter.mode == "StudioMemory",
		"Ranking clocks may only be isolated in Studio memory"
	)
	local users = if isolated then isolated.players else Players
	local timer = if isolated then isolated.tasks else task
	local nowUnix = if isolated then isolated.time else os.time
	local monotonic = if isolated then isolated.clock else os.clock
	local ordered
	if Run:IsStudio() or adapter.mode == "StudioMemory" then
		if adapter.mode ~= "StudioMemory" then
			adapter = require(script.Parent.Parent.data.MemoryAdapter).new()
		end
		adapter.weeklyOrdered = adapter.weeklyOrdered or Index.memory()
		ordered = adapter.weeklyOrdered
	else
		ordered = Index.live()
	end
	local current = Rules.week(nowUnix())
	local serverScores = {}
	local reads = {}
	local names = {}
	local nameOrder = {}
	local pending = {}
	local worker = false
	local awardQueued = {}
	local settlementRunning = false
	local checkingBadges = {}
	local archive = Archive.new(ordered, adapter, Rules, function(week, category)
		for _, job in pending do
			if job.week == week and job.category == category then
				return true
			end
		end
		return false
	end, monotonic)
	local api = {}
	local function reset(at: number)
		local w = Rules.week(at)
		if w ~= current then
			current = w
			table.clear(serverScores)
			table.clear(reads)
			archive:clear()
		end
	end
	local function key(week: number, category: string): string
		return tostring(week) .. ":" .. category
	end
	local function global(week: number, category: string): any?
		local k = key(week, category)
		local slot = reads[k]
		local now = monotonic()
		if slot and (slot.busy or slot.nextRead > now) then
			return slot.rows
		end
		slot = slot or {}
		reads[k] = slot
		slot.busy = true
		local ok, result = pcall(ordered.top, week, category)
		slot.nextRead = monotonic() + (if ok then 30 else 15)
		slot.busy = false
		if ok then
			slot.rows = result
		end
		return if ok then result else nil
	end
	local function drain()
		if worker then
			return
		end
		worker = true
		timer.defer(function()
			while next(pending) do
				local chosen = nil
				local k = nil
				for id, job in pending do
					if not chosen or job.due < chosen.due then
						chosen, k = job, id
					end
				end
				if not chosen then
					break
				end
				local delay = chosen.due - monotonic()
				if delay > 0 then
					timer.wait(math.min(delay, 2))
					continue
				end
				local value = chosen.value
				local ok, projected = pcall(function()
					ordered.raise(chosen.week, chosen.category, chosen.uid, value)
					if chosen.week < Rules.week(nowUnix()) then
						return archive:project(chosen.week, chosen.category, chosen.uid, value)
					end
					return true
				end)
				if ok and projected then
					local page = reads[key(chosen.week, chosen.category)]
					if page and not page.busy then
						page.nextRead = math.min(page.nextRead, monotonic() + 15)
					end
					if value == chosen.value then
						pending[k] = nil
					else
						chosen.due = monotonic() + 2
					end
				else
					chosen.failures += 1
					chosen.due = monotonic() + math.min(120, 2 ^ math.min(7, chosen.failures))
				end
				timer.wait(if Run:IsStudio() then 0.1 else 2)
			end
			worker = false
		end)
	end
	local function enqueue(week: number, category: string, uid: number, value: number)
		local k = key(week, category) .. ":" .. tostring(uid)
		local job = pending[k]
		if job then
			job.value = math.max(value, job.value)
			return
		end
		pending[k] = {
			week = week,
			category = category,
			uid = uid,
			value = value,
			due = monotonic(),
			failures = 0,
		}
		drain()
	end
	local function userName(uid: number): string
		local p = users:GetPlayerByUserId(uid)
		if p then
			return p.DisplayName
		end
		if names[uid] then
			return names[uid]
		end
		if uid <= 0 then
			return "Player" .. tostring(math.abs(uid))
		end
		local ok, value = pcall(users.GetNameFromUserIdAsync, users, uid)
		if not ok then
			return "#" .. tostring(uid)
		end
		if not names[uid] then
			table.insert(nameOrder, uid)
		end
		names[uid] = value
		if #nameOrder > 256 then
			names[table.remove(nameOrder, 1)] = nil
		end
		return value
	end
	local function badges(data: any): any
		local saved = data and data.WeeklyRanking and data.WeeklyRanking.Badges or {}
		local result = {}
		for _, c in Rules.categories do
			result[c] = saved[c] ~= nil
		end
		return result
	end
	-- Recheck only the current badge in each category. A late higher score may
	-- displace it; an earlier earned week of the same category remains usable.
	local function watchBadges(uid: number)
		if checkingBadges[uid] then
			return
		end
		local initial = profiles:get(uid)
		if not initial or not initial.WeeklyRanking or not next(initial.WeeklyRanking.Badges) then
			return
		end
		checkingBadges[uid] = true
		timer.defer(function()
			local ok = pcall(function()
				for category, week in initial.WeeklyRanking.Badges do
					local member = archive:member(week, category, uid)
					if member == false then
						profiles:apply(
							uid,
							"weekly-displaced:" .. week .. ":" .. category,
							function(candidate)
								Rules.displace(candidate, week, category)
								return true, "WeeklyRankingRevised"
							end
						)
					end
				end
			end)
			timer.delay(if ok then 120 else 45, function()
				checkingBadges[uid] = nil
				if users:GetPlayerByUserId(uid) then
					watchBadges(uid)
				end
			end)
		end)
	end
	local function tryAward(uid: number, week: number): boolean
		local data = profiles:get(uid)
		local book = data and data.WeeklyRanking
		local record = book and book.Weeks[tostring(week)]
		if not record then
			return true
		end
		local earned = archive:resolve(week, uid, record)
		if not earned then
			return false
		end
		return profiles:apply(uid, "weekly-badge:" .. tostring(week), function(candidate)
			Rules.award(candidate, week, earned)
			return true, "WeeklyRankingClosed"
		end)
	end
	local function watchAwards(uid: number)
		if awardQueued[uid] then
			return
		end
		local data = profiles:get(uid)
		local book = data and data.WeeklyRanking
		if not book then
			return
		end
		local now = nowUnix()
		local oldest = Rules.week(now)
		for weekKey in book.Weeks do
			local w = tonumber(weekKey)
			if w and w < oldest then
				oldest = w
			end
		end
		if oldest >= Rules.week(now) then
			return
		end
		awardQueued[uid] = true
		timer.delay(math.max(0, Rules.start(oldest + 1) + SETTLE_SECONDS - now), function()
			if not users:GetPlayerByUserId(uid) then
				awardQueued[uid] = nil
				return
			end
			-- A Monday boundary may wake the whole server at once. Keep only
			-- one profile settlement in flight and stagger competing claims.
			local retry = 4 + math.abs(uid) % 7
			if not settlementRunning then
				settlementRunning = true
				local ok, done = pcall(tryAward, uid, oldest)
				settlementRunning = false
				retry = if ok and done then 1 else 45
			end
			timer.delay(retry, function()
				awardQueued[uid] = nil
				if users:GetPlayerByUserId(uid) then
					watchAwards(uid)
				end
			end)
		end)
	end
	profiles:onWeeklyRank(function(uid: number, before: any?, after: any)
		local book = after.WeeklyRanking
		if not book then
			return
		end
		reset(nowUnix())
		local hasPastWeek = false
		local old = before and before.WeeklyRanking
		for w, record in book.Weeks do
			local previous = old and old.Weeks[w]
			local week = tonumber(w) :: number
			hasPastWeek = hasPastWeek or week < current
			local delta = Rules.subtract(record, previous)
			if before and week == current then
				local score = serverScores[uid] or Rules.empty()
				serverScores[uid] = score
				Rules.add(score, delta)
			end
			for _, category in Rules.categories do
				local value = Rules.encode(record, category)
				if value > 0 and (not before or Rules.encode(delta, category) > 0) then
					enqueue(week, category, uid, value)
				end
			end
		end
		local player = users:GetPlayerByUserId(uid)
		if player then
			local previous = old and old.Badges or {}
			local changed = false
			for category, yes in badges(after) do
				if before and yes ~= (previous[category] ~= nil) then
					changed = true
				end
				player:SetAttribute("WeeklyBadge" .. category, yes)
			end
			if changed and onBadgeChange then
				timer.defer(function()
					if users:GetPlayerByUserId(uid) == player then
						onBadgeChange(player)
					end
				end)
			end
		end
		if next(book.Badges) then
			watchBadges(uid)
		end
		if hasPastWeek then
			watchAwards(uid)
		end
	end)
	local function scheduleMonday()
		local at = nowUnix()
		timer.delay(math.max(1, Rules.start(Rules.week(at) + 1) - at + 1), function()
			reset(nowUnix())
			for _, player in users:GetPlayers() do
				watchAwards(player.UserId)
			end
			scheduleMonday()
		end)
	end
	scheduleMonday()
	function api:view(player: Player, scope: string, category: string): any
		local now = nowUnix()
		reset(now)
		local view = {
			WeekStart = Rules.start(current),
			WeekEnd = Rules.start(current + 1),
			Scope = scope,
			Category = category,
			Available = false,
			Rows = {},
			Badges = badges(profiles:get(player.UserId)),
		}
		if (scope ~= "Server" and scope ~= "Global") or not Rules.category(category) then
			return view
		end
		local list
		if scope == "Global" then
			list = global(current, category)
		else
			list = {}
			for uid, totals in serverScores do
				local score = Rules.encode(totals, category)
				if score > 0 then
					table.insert(list, { UserId = uid, Value = score })
				end
			end
			ranked(list)
		end
		if not list then
			return view
		end
		view.Available = true
		for i, v in list do
			local row = Rules.row(v.UserId, v.Value, category)
			row.Name = userName(v.UserId)
			row.Rank = i
			table.insert(view.Rows, row)
		end
		return view
	end
	return api
end
return table.freeze(Service)
