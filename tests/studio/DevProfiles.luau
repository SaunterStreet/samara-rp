--!strict
-- Memory only; pass a cloned Server root to isolate module state.
return function(root: any): any
	local Schema = require(root.data.ProfileSchema)
	local Memory = require(root.data.MemoryAdapter)
	local Store = require(root.data.ProfileStore)
	local Rules = require(root.data.DevProfileRules)
	local Access = require(root.game.DevAccess)
	local passed = 0
	local function check(value: boolean, message: string)
		assert(value, message)
		passed += 1
	end
	local function id(n: number): string
		return string.format("%08x-0000-4000-8000-000000000001", n)
	end
	local function fixture(store: any, userId: number)
		assert(store:open(userId))
		assert(store:apply(userId, "fixture", function(d)
			d.Balance, d.LicenseB, d.Civic.Passport = 65432, true, true
			d.Owned.volna = true
			d.Language = "ru"
			d.AudioMix.Master = 65
			d.AudioMix.Muted = true
			d.Garage.Cars.volna = { Color = 3, Fuel = 12345, Burned = 100, PurchaseSeen = true }
			d.Quests.Story.Done.Passport = true
			d.Immersion.ArrivalSeen = true
			return true, "Fixture"
		end))
	end
	check(Rules.allowed(true, 0, 812), "Unpublished Studio allowed")
	check(Rules.allowed(true, 10773543077, 812), "TEST Studio allowed")
	check(not Rules.allowed(true, 999, 812), "Other Experience denied even in Studio")
	check(not Rules.allowed(false, 0, 812), "Unpublished outside Studio denied")
	check(not Rules.allowed(false, 10773543077, 812), "TEST unlisted live user denied")
	table.insert(Access.DevUserIds, 812)
	check(not Rules.allowed(false, 10773543077, 812), "Listed developers also require Studio")
	table.remove(Access.DevUserIds)
	local memory = Memory.new()
	local store = Store.new(memory)
	fixture(store, 812)
	fixture(store, 813)
	local original = store:get(812)
	local lease = original.Lease.Token
	local ok, reason = store:replaceForDevelopment(812, id(1), false)
	check(ok and reason == "ProfileReset", "Reset accepted")
	local fresh = store:get(812)
	check(Schema.valid(fresh) and fresh.Version == Schema.new().Version, "Reset current schema")
	check(
		fresh.Balance == Schema.new().Balance and next(fresh.Owned) == nil,
		"Money/property reset"
	)
	check(
		not fresh.Civic.Passport and not fresh.LicenseB and next(fresh.Quests.Story.Done) == nil,
		"Documents/license/quests reset"
	)
	check(
		not fresh.Immersion.ArrivalSeen and fresh.Lease.Token == lease,
		"Intro repeats, same lease"
	)
	check(
		fresh.Language == "ru" and fresh.AudioMix.Master == 65 and fresh.AudioMix.Muted,
		"Reset preserves interface language and sound settings"
	)
	local backup = Schema.copy(memory.records.Backup_Player_812)
	check(
		backup.SavedAt > 0 and backup.Profile.Lease == nil and backup.Profile.Balance == 65432,
		"Dated backup precedes replacement, no stale lease"
	)
	check(
		store:get(813).Balance == 65432 and memory.records.Backup_Player_813 == nil,
		"Other player untouched"
	)
	ok, reason = store:replaceForDevelopment(812, id(1), false)
	check(
		ok and reason == "Replayed" and memory.records.Backup_Player_812.Profile.Balance == 65432,
		"Repeat reset never overwrites original backup"
	)
	for i = 1, 140 do
		assert(store:apply(812, "normal:" .. i, function()
			return true, "OK"
		end))
	end
	check(store:devReplayed(812, id(1), false), "Ordinary operation eviction retains DEV receipt")
	ok, reason = store:replaceForDevelopment(812, id(2), true)
	check(ok and reason == "ProfileRestored", "Restore accepted")
	local restored = store:get(812)
	check(
		restored.Balance == 65432
			and restored.Owned.volna
			and restored.Garage.Cars.volna.Fuel == 12345,
		"Restore money/property/fuel"
	)
	check(
		restored.Civic.Passport
			and restored.Quests.Story.Done.Passport
			and restored.Immersion.ArrivalSeen,
		"Restore documents/quests/intro"
	)
	check(
		restored.Lease.Token == lease and restored.DevReplacements.Revision == 2,
		"Restore retains current lease/revision"
	)
	check(
		store:replaceForDevelopment(812, id(2), true)
			and store:get(812).DevReplacements.Revision == 2,
		"Repeat restore has no effect"
	)
	check(
		store:replaceForDevelopment(812, id(1), false) and store:get(812).Balance == 65432,
		"Delayed reset replay after restore is harmless"
	)
	check(
		memory.records.Backup_Player_812.SavedAt == backup.SavedAt,
		"Restore does not consume/replace backup"
	)
	local priorCheck = Access.check
	Access.check = function()
		return false
	end -- denied policy in this isolated module tree
	local denied, deniedReason = store:replaceForDevelopment(812, id(3), false)
	local deniedRestore = store:replaceForDevelopment(812, id(3), true)
	Access.check = priorCheck
	check(not deniedRestore, "Restore also enforces DEV policy")
	check(
		not denied and deniedReason == "DevAccessDenied" and store:get(812).Balance == 65432,
		"Store enforces denied Experience without touching data"
	)
	check(not store:replaceForDevelopment(812, "invalid", false), "Invalid operation ID rejected")
	check(
		not store:replaceForDevelopment(813, id(3), true),
		"Missing backup leaves current profile"
	)
	memory.records.Backup_Player_812.Profile.Balance = -1
	check(
		not store:replaceForDevelopment(812, id(3), true) and store:get(812).Balance == 65432,
		"Corrupt backup never overwrites valid profile"
	)
	memory.records.Backup_Player_812 = backup
	memory.records.Backup_Player_812.UserId = 813
	check(not store:replaceForDevelopment(812, id(3), true), "Another user's backup rejected")
	memory.records.Backup_Player_812.UserId = 812
	assert(store:apply(812, "terminal", function(d)
		d.Transfers.completed_ride =
			{ Role = "Driver", Stage = "Credited", Amount = 10, Wage = 20, Seconds = 10 }
		return true, "OK"
	end))
	check(
		store:replaceForDevelopment(812, id(4), false)
			and store:get(812).Transfers.completed_ride ~= nil,
		"Settled external transaction tombstone survives reset"
	)
	local held = Schema.new()
	held.Transfers.pending_ride = { Role = "Rider", Stage = "Held", Debited = true, Amount = 40 }
	check(not Rules.settled(held), "Unfinished cross-player settlement blocks replacement")
	local function failureCase(mode: string)
		local m = Memory.new()
		local s = Store.new(m)
		fixture(s, 814)
		local update = m.update
		local failed = false
		m.update = function(self: any, key: string, transform: any): any
			if mode == "mutex" and key == "Backup_Player_814" then
				local accepted, message = s:apply(814, "interleaved", function(d)
					d.Balance += 999
					return true, "Unexpected"
				end)
				assert(not accepted and message == "ProfileBusy", "Replacement mutex")
			end
			if mode == "backup" and key == "Backup_Player_814" then
				error("Backup unavailable")
			end
			local result = update(self, key, transform)
			if key == "Backup_Player_814" and mode == "lease" then
				self.records.Player_814.Lease.Token = "another-session"
			end
			if key == "Player_814" and result and result.DevReplacements then
				if mode == "unknown" or (mode == "retry" and not failed) then
					failed = true
					error("Commit response lost")
				end
			end
			return result
		end
		local accepted, message = s:replaceForDevelopment(814, id(9), false)
		if mode == "backup" then
			check(
				not accepted and m.records.Player_814.Balance == 65432,
				"Backup write failure prevents reset"
			)
		elseif mode == "retry" then
			check(
				accepted and message == "ProfileReset" and s:get(814).DevReplacements.Revision == 1,
				"Lost commit reply retried once and requests runtime reconstruction"
			)
		elseif mode == "unknown" then
			check(
				not accepted and message == "OutcomeUnknown" and s:get(814) == nil,
				"Unresolved replacement freezes session"
			)
			check(
				m.records.Backup_Player_814.Profile.Balance == 65432,
				"Unknown result retains original backup"
			)
			m.update = update
			s:close(814)
			local again = Store.new(m)
			assert(again:open(814))
			check(
				again:replaceForDevelopment(814, id(9), false)
					and m.records.Backup_Player_814.Profile.Balance == 65432,
				"Reconnect/replay after unknown commit cannot back up defaults"
			)
		elseif mode == "lease" then
			check(
				not accepted and message == "SessionLost" and m.records.Player_814.Balance == 65432,
				"Lost lease between backup/commit prevents reset"
			)
		elseif mode == "mutex" then
			check(
				accepted and m.records.Backup_Player_814.Profile.Balance == 65432,
				"Backup and replacement share the apply mutex"
			)
		end
	end
	for _, mode in { "backup", "retry", "unknown", "lease", "mutex" } do
		failureCase(mode)
	end
	local retryMemory = Memory.new()
	local retryStore = Store.new(retryMemory)
	fixture(retryStore, 815)
	assert(retryStore:replaceForDevelopment(815, id(20), false))
	local update = retryMemory.update
	local lost = false
	retryMemory.update = function(self: any, key: string, transform: any): any
		local result = update(self, key, transform)
		if key == "Player_815" and result and result.DevReplacements.Revision == 2 and not lost then
			lost = true
			error("Restore reply lost")
		end
		return result
	end
	local restoredOK, restoredMessage = retryStore:replaceForDevelopment(815, id(21), true)
	check(
		restoredOK and restoredMessage == "ProfileRestored" and retryStore:get(815).Balance == 65432,
		"Lost restore reply is idempotent and still requests runtime reconstruction"
	)
	return { Passed = passed, Storage = "Memory only" }
end
