--!strict
-- Two independent services share only this test's in-memory datastore. Advance
-- Monday locally; never impersonate a real player or open a production profile.
return function(root: any)
	assert(game:GetService("RunService"):IsStudio(), "Studio-only isolated settlement test")
	local Store = require(root.data.ProfileStore)
	local Adapter = require(root.data.MemoryAdapter)
	local Index = require(root.data.WeeklyOrderedIndex)
	local Rules = require(root.game.WeeklyRankRules)
	local Service = require(root.game.WeeklyRankingService)
	local Career = require(root.game.CareerRules)
	local Today = require(root.game.TodayRules)
	local adapter = Adapter.new()
	local index = Index.memory()
	local readCount = 0
	adapter.weeklyOrdered = {
		raise = index.raise,
		top = function(w, category)
			readCount += 1
			return index.top(w, category)
		end,
	}
	local clock = 0
	local unix = os.time()
	local current = Rules.week(unix)
	local queue: { any } = {}
	local tasks: any = {}
	function tasks.delay(t, f)
		table.insert(queue, { at = clock + t, thread = coroutine.create(f) })
	end
	function tasks.defer(f)
		tasks.delay(0, f)
	end
	function tasks.wait(t)
		return coroutine.yield(t)
	end
	local function advance(t: number)
		local target = clock + t
		while true do
			local first = nil
			for i, item in queue do
				if first == nil or queue[first].at > item.at then
					first = i
				end
			end
			if not first or queue[first].at > target then
				break
			end
			local item = table.remove(queue, first)
			clock = item.at
			local ok, delay = coroutine.resume(item.thread)
			assert(ok, tostring(delay))
			if coroutine.status(item.thread) ~= "dead" then
				item.at = clock + delay
				table.insert(queue, item)
			end
		end
		clock = target
	end
	local function server()
		local online = {}
		local users: any = {}
		function users:GetPlayerByUserId(id)
			return online[id]
		end
		function users:GetPlayers()
			return online
		end
		local accounts = Store.new(adapter)
		local updates = {}
		local ranks = Service.new(accounts, adapter, {
			players = users,
			tasks = tasks,
			time = function()
				return unix + math.floor(clock)
			end,
			clock = function()
				return clock
			end,
		}, function(p)
			updates[p.UserId] =
				Today.snapshot(accounts:get(p.UserId), math.floor((unix + clock) / 86400))
		end)
		local srv = { accounts = accounts, ranks = ranks, online = online, updates = updates }
		function srv:join(id)
			local p: any = { UserId = id, DisplayName = "Test" .. math.abs(id), attributes = {} }
			p.SetAttribute = function(owner, name, value)
				owner.attributes[name] = value
			end
			online[id] = p
			assert(accounts:open(id), "new session obtains its own lease")
			return p
		end
		function srv:leave(p)
			online[p.UserId] = nil
			assert(accounts:close(p.UserId), "logout releases profile lease")
		end
		return srv
	end
	local a, b = server(), server()
	local uid = -4791
	local player = a:join(uid)
	local function delivery(accounts, receipt)
		return accounts:apply(uid, receipt, function(data)
			Career.applyOperation(data, "Courier")
			return true, "TestCourierReceipt"
		end)
	end
	assert(#a.ranks:view(player, "Global", "Couriers").Rows == 0, "new week starts empty")
	assert(
		a.ranks:view(player, "Global", "Couriers").Available and readCount == 1,
		"repeated global read uses cache"
	)
	assert(delivery(a.accounts, "test-first-delivery"), "first delivery commits")
	assert(delivery(a.accounts, "test-first-delivery"), "duplicate delivery acknowledged safely")
	assert(
		a.ranks:view(player, "Server", "Couriers").Rows[1].Trips == 1,
		"replay cannot count twice"
	)
	-- The deferred global worker has not run at logout.
	a:leave(player)
	assert(#index.top(current, "Couriers") == 0, "lease closes before deferred publication")
	local back = b:join(uid)
	assert(#b.ranks:view(back, "Server", "Couriers").Rows == 0, "a new server counts its own work")
	assert(delivery(b.accounts, "test-second-delivery"), "second server records its own receipt")
	assert(
		b.ranks:view(back, "Server", "Couriers").Rows[1].Trips == 1,
		"second server shows one delivery"
	)
	advance(20)
	assert(
		b.ranks:view(back, "Global", "Couriers").Rows[1].Trips == 2,
		"global standings recover both receipts"
	)
	b:leave(back)
	advance(Rules.start(current + 1) - unix - clock + 360)
	assert(
		adapter:get("Player_" .. uid).WeeklyRanking.Badges.Couriers == nil,
		"offline profile is not overwritten during rollover"
	)
	back = a:join(uid)
	advance(5)
	local saved = a.accounts:get(uid)
	assert(
		saved.WeeklyRanking.Badges.Couriers == current and back.attributes.WeeklyBadgeCouriers,
		"returning player receives earned prior-week badge"
	)
	assert(
		#a.ranks:view(back, "Global", "Couriers").Rows == 0,
		"new Monday selects a different ordered scope"
	)
	assert(
		a.updates[uid].Marks.WeeklyCouriers and not a.updates[uid].Marks.WeeklyTaxi,
		"open workbook receives new weekly award"
	)
	assert(
		a.accounts:apply(uid, nil, function(d)
			return Today.equip(d, "WeeklyCouriers")
		end),
		"workbook can equip the confirmed weekly badge"
	)
	local balance = saved.Balance
	a:leave(back)
	back = b:join(uid)
	advance(5)
	saved = b.accounts:get(uid)
	assert(
		saved.Balance == balance
			and saved.WeeklyRanking.Badges.Couriers == current
			and saved.Today.Equipped == "WeeklyCouriers",
		"reopen keeps cosmetic and unchanged balance"
	)
	for i = 1, 10 do
		index.raise(current, "Couriers", i, 100 + i)
	end
	advance(130)
	local revised = b.accounts:get(uid)
	assert(
		not b.updates[uid].Marks.WeeklyCouriers
			and not revised.Today.Equipped
			and not Today.canEquip(revised, "WeeklyCouriers"),
		"late competing results revoke the worn badge and update the open workbook"
	)
	b:leave(back)
	return "PASS WeeklyRankLifecycle: two servers, global cache, real ProfileStore receipt replay and logout before sorted projection, UTC rollover while offline, award on return, workbook refresh, equipped badge after rejoin, late displacement clears the worn award"
end
