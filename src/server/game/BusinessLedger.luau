--!strict
local Ledger = {}
-- Inject the pure rules so the same protocol is exercised with fault-injecting
-- independent adapters in CLI tests. No imported profile is ever written here.
function Ledger.new(adapter: any, R: any, timeSource: (() -> number)?): any
	local clock = timeSource or os.time
	local api = {}
	local function siteKey(id: string): string
		return "BizSite_v1_" .. id
	end
	local function vaultKey(uid: number): string
		return "BizTill_v1_" .. uid
	end
	local function journalKey(t: any): string
		return "BizReceipt_v1_" .. R.id(t)
	end
	function api:site(id: string): any
		return adapter:get(siteKey(id)) or R.fresh()
	end
	function api:vault(uid: number): any
		return adapter:get(vaultKey(uid)) or R.vault()
	end
	local function publish(r: any): any
		if r.Seller ~= 0 then
			adapter:update(vaultKey(r.Seller), function(raw)
				local v = raw or R.vault()
				R.post(v, r)
				return v
			end)
		end
		local outcome = adapter:update(journalKey(r), function(old)
			return old or r
		end)
		assert(outcome.Accepted and outcome.Version == r.Version, "Conflicting kiosk receipt")
		adapter:update(siteKey(r.Site), function(s)
			if not s or not s.Last or s.Last.Version ~= r.Version then
				return nil
			end
			s.Last = nil
			return s
		end)
		return outcome
	end
	function api:execute(t: any): any?
		if t.Kind == "Withdraw" then
			local saved = adapter:update(vaultKey(t.Uid), function(raw)
				local v = raw or R.vault()
				if v.LastDraw and v.LastDraw.Serial >= t.Serial then
					return v
				end
				local amount = math.min(v.Available, t.Price)
				v.Available -= amount
				v.LastDraw = { Serial = t.Serial, Value = amount, Accepted = true }
				return v
			end)
			return if saved.LastDraw.Serial == t.Serial then saved.LastDraw else nil
		end
		for _ = 1, 5 do
			local slot, conflict = nil, false
			adapter:update(siteKey(t.Site), function(raw)
				local s = raw or R.fresh()
				slot, conflict = nil, false
				if s.Last then
					slot = s.Last
					return nil
				end
				local accepted = R.change(s, t, clock())
				if accepted then
					slot = accepted
					return s
				end
				conflict = true
				return nil
			end)
			if slot then
				local settled = publish(slot)
				if slot.Uid == t.Uid and slot.Serial == t.Serial then
					return settled
				end
			elseif conflict then
				-- An advanced revision without our outstanding site slot implies
				-- that any prior success was journaled before it was cleared.
				return adapter:update(journalKey(t), function(existing)
					return existing or { Accepted = false, Serial = t.Serial, Value = 0 }
				end)
			end
		end
		return nil
	end
	function api:recover(profiles: any, uid: number): (boolean, string)
		local d = profiles:get(uid)
		if not d then
			return false, "Pending"
		end
		local t = d.Business and d.Business.Pending
		if not t then
			if d.Business and d.Business.Credit > 0 and d.Balance < 1000000000 then
				return profiles:apply(uid, nil, function(nextData)
					R.flush(nextData)
					return true, "Done"
				end)
			end
			return true, "Ready"
		end
		local r = self:execute(t)
		if not r then
			return false, "Pending"
		end
		local ok, why = profiles:apply(uid, nil, function(nextData)
			return R.finish(nextData, t, r)
		end)
		return ok, if ok then (if r.Accepted then "Done" else "Changed") else why
	end
	-- Another server can finish a committed sale even when its buyer logged out.
	function api:clearSlot(s: any)
		if s.Last then
			publish(s.Last)
		end
	end
	return api
end
return table.freeze(Ledger)
