--!strict

local HttpService = game:GetService("HttpService")
local Config = require(script.Parent.Parent.game.GameConfig)
local Locale = require(game:GetService("ReplicatedStorage").Shared.localization.LocaleRules)
local Mix = require(game:GetService("ReplicatedStorage").Shared.audio.MixSettings)
local Schema = require(script.Parent.ProfileSchema)
local Weekly = require(script.Parent.Parent.game.WeeklyRankRules)
local Today = require(script.Parent.Parent.game.TodayRules)
local ProfileStore = {}
local CivicSchema = require(script.Parent.CivicSchema)
local DevRules = require(script.Parent.DevProfileRules)
local RunService = game:GetService("RunService")

function ProfileStore.new(adapter: any): any
	local sessions: { [number]: any } = {}
	local store: any = { mode = adapter.mode }
	local onRank: ((number, any?, any) -> ())? = nil
	function store:onWeeklyRank(callback: (number, any?, any) -> ())
		onRank = callback
	end
	local function write(key: string, transform: (any) -> any): (boolean, any)
		local lastError: any = nil
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				return adapter:update(key, transform)
			end)
			if ok then
				return true, result
			end
			lastError = result
			if attempt < 3 then
				task.wait(attempt * 0.15)
			end
		end
		warn("[Profiles] storage operation unresolved: " .. tostring(lastError))
		return false, tostring(lastError)
	end

	function store:open(userId: number): (boolean, string)
		if sessions[userId] then
			return false, "SessionExists"
		end
		local openedAt = os.time()
		local token = HttpService:GenerateGUID(false)
		local session: any = { token = token, busy = true, closing = false, frozen = false }
		sessions[userId] = session
		local reason = "StorageUnavailable"
		local ok, result = write("Player_" .. userId, function(raw)
			local data = if raw == nil then Schema.new() else Schema.migrate(raw)
			if not Schema.valid(data) then
				reason = "InvalidProfile"
				return nil
			end
			if data.Lease and data.Lease.Token ~= token and data.Lease.Expires > os.time() then
				reason = "SessionLocked"
				return nil
			end
			Today.reconcile(data, data, openedAt)
			data.Lease = { Token = token, Expires = os.time() + Config.LeaseSeconds }
			return data
		end)
		session.busy = false
		if not ok or not result then
			sessions[userId] = nil
			if not ok and type(result) == "string" then
				local failure = string.lower(result)
				if
					string.find(failure, "studio", 1, true) and string.find(failure, "api", 1, true)
				then
					return false, "StudioApiDisabled"
				end
			end
			return false, reason
		end
		session.data = result
		if onRank then
			onRank(userId, nil, result)
		end
		return true, "Ready"
	end

	function store:get(userId: number): any
		local session = sessions[userId]
		if not session or session.frozen or session.closing or not session.data then
			return nil
		end
		if session.data.Lease.Expires <= os.time() then
			session.frozen = true
			return nil
		end
		local data = Schema.copy(session.data)
		if session.language then
			data.Language = session.language
		end
		if session.audioMix then
			data.AudioMix = table.clone(session.audioMix)
		end
		return data
	end

	-- Slider gestures update just this player's session. Ordinary profile writes,
	-- lease renewals and logout flush the latest mix in the same UpdateAsync.
	function store:setAudioMix(userId: number, value: any): boolean
		local s = sessions[userId]
		if
			not s
			or not s.data
			or s.closing
			or s.frozen
			or s.replacing
			or s.data.Lease.Expires <= os.time()
			or not Mix.valid(value)
		then
			return false
		end
		s.audioMix = table.clone(value)
		return true
	end

	-- A preference shares the normal profile lease and is flushed on logout even
	-- if the player closes settings while a previous economic write is yielding.
	function store:setLanguage(userId: number, value: any): boolean
		local s = sessions[userId]
		if
			not s
			or not s.data
			or s.closing
			or s.frozen
			or s.replacing
			or s.data.Lease.Expires <= os.time()
			or not Locale.valid(value)
		then
			return false
		end
		s.language = value
		return true
	end

	function store:apply(
		userId: number,
		operationId: string?,
		mutate: ((any) -> (boolean, string))?
	): (boolean, string)
		local session = sessions[userId]
		if not session or session.busy or session.closing or session.frozen then
			return false, "ProfileBusy"
		end
		session.busy = true
		local at = os.time()
		local reason = "SessionLost"
		local mix, language = session.audioMix, session.language
		local ok, result = write("Player_" .. userId, function(raw)
			if
				not Schema.valid(raw)
				or not raw.Lease
				or raw.Lease.Token ~= session.token
				or raw.Lease.Expires <= os.time()
			then
				return nil
			end
			local data = Schema.copy(raw)
			if language then
				data.Language = language
			end
			if mix then
				data.AudioMix = table.clone(mix)
			end
			if operationId and data.Operations[operationId] then
				reason = "Replayed"
			elseif mutate then
				local before = data.Balance
				local accepted, message = mutate(data)
				reason = message
				if not accepted then
					return nil
				end
				Today.reconcile(data, raw, at)
				Weekly.reconcile(data, raw, at)
				CivicSchema.record(data, before, operationId, at)
				if operationId then
					data.Operations[operationId] = true
					table.insert(data.Order, operationId)
					while #data.Order > Config.OperationLimit do
						data.Operations[table.remove(data.Order, 1)] = nil
					end
				end
			else
				reason = "Saved"
			end
			assert(Schema.valid(data), "Mutation violated profile schema")
			data.Lease.Expires = os.time() + Config.LeaseSeconds
			return data
		end)
		session.busy = false
		if ok and result then
			local previous = session.data
			session.data = result
			if onRank and mutate and result.WeeklyRanking then
				onRank(userId, previous, result)
			end
			if session.language == language then
				session.language = nil
			end
			if session.audioMix == mix then
				session.audioMix = nil
			end
			return true, reason
		end
		if not ok or reason == "SessionLost" then
			session.frozen = true -- unknown outcome: stop spending/rewarding; never overwrite with defaults
		end
		return false, if ok then reason else "OutcomeUnknown"
	end

	function store:close(userId: number): boolean
		local session = sessions[userId]
		if not session then
			return true
		end
		session.closing = true
		local deadline = os.clock() + 15
		while session.busy and os.clock() < deadline do
			task.wait(0.05)
		end
		if session.busy then
			return false -- lease expiry handles shutdown; no stale snapshot write
		end
		local ok = write("Player_" .. userId, function(raw)
			if not Schema.valid(raw) or not raw.Lease or raw.Lease.Token ~= session.token then
				return nil
			end
			local data = Schema.copy(raw)
			if session.language then
				data.Language = session.language
			end
			if session.audioMix then
				data.AudioMix = table.clone(session.audioMix)
			end
			data.Lease = nil
			return data
		end)
		sessions[userId] = nil
		return ok
	end

	function store:isIdle(userId: number): boolean
		local s = sessions[userId]
		return s ~= nil and not s.busy and not s.closing and not s.frozen
	end

	function store:devReplayed(userId: number, requestId: string, restore: boolean): boolean
		local data = self:get(userId)
		local id = (if restore then "Restore:" else "Reset:") .. requestId
		return data ~= nil
			and data.DevReplacements ~= nil
			and data.DevReplacements.Receipts[id] == true
	end

	-- Two keys cannot be committed atomically. Persist the backup first; all
	-- retries keep its original snapshot. Unknown outcomes freeze the session.
	function store:replaceForDevelopment(
		userId: number,
		requestId: any,
		restore: boolean
	): (boolean, string)
		if not DevRules.allowed(RunService:IsStudio(), game.GameId, userId) then
			return false, "DevAccessDenied"
		end
		if not DevRules.requestId(requestId) or type(restore) ~= "boolean" then
			return false, "InvalidRequest"
		end
		local session = sessions[userId]
		if not self:isIdle(userId) then
			return false, "ProfileBusy"
		end
		session.busy = true
		session.replacing = true
		local id = (if restore then "Restore:" else "Reset:") .. requestId
		local reason = "SessionLost"
		local function owns(raw: any): boolean
			return Schema.valid(raw)
				and raw.Lease ~= nil
				and raw.Lease.Token == session.token
				and raw.Lease.Expires > os.time()
		end
		local function finish(ok: boolean, result: any, message: string): (boolean, string)
			session.busy, session.replacing = false, false
			if not ok or message == "SessionLost" then
				session.frozen = true
			end
			if ok and result then
				session.audioMix = nil
				session.language = nil
				session.data = result
			end
			return ok and result ~= nil, if not ok then "OutcomeUnknown" else message
		end
		local ok, current = write("Player_" .. userId, function(raw)
			if not owns(raw) then
				return nil
			end
			local data = Schema.copy(raw)
			if session.language then
				data.Language = session.language
			end
			if session.audioMix then
				data.AudioMix = table.clone(session.audioMix)
			end
			data.Lease.Expires = os.time() + Config.LeaseSeconds
			return data
		end)
		if not ok or not current then
			return finish(ok, nil, reason)
		end
		if current.DevReplacements and current.DevReplacements.Receipts[id] then
			return finish(true, current, "Replayed")
		end
		if not DevRules.settled(current) then
			return finish(true, nil, "PendingSettlement")
		end
		local backupKey = "Backup_Player_" .. userId
		local backup: any = nil
		if restore then
			ok = write(backupKey, function(raw)
				backup = DevRules.backup(raw, userId)
				return nil -- read by UpdateAsync; never replace or consume the backup
			end)
			if not ok or not backup then
				return finish(ok, nil, "InvalidBackup")
			end
		else
			local revision = (current.DevReplacements and current.DevReplacements.Revision or 0) + 1
			local snapshot = Schema.copy(current)
			snapshot.Lease = nil
			local savedAt = os.time()
			local stored: any
			ok, stored = write(backupKey, function(raw)
				if raw ~= nil then
					if not DevRules.backup(raw, userId) then
						return nil
					end
					if raw.OperationId == id then
						return raw
					end
					if
						raw.Revision > revision
						or (
							raw.Revision == revision
							and raw.SourceToken ~= session.token
							and raw.SourceExpires > os.time()
						)
					then
						return nil
					end
				end
				return {
					Version = 1,
					UserId = userId,
					SavedAt = savedAt,
					Revision = revision,
					OperationId = id,
					SourceToken = session.token,
					SourceExpires = current.Lease.Expires,
					Profile = snapshot,
				}
			end)
			if not ok or not stored then
				return finish(ok, nil, "BackupUnavailable")
			end
		end
		reason = "SessionLost"
		local result: any
		ok, result = write("Player_" .. userId, function(raw)
			if not owns(raw) then
				return nil
			end
			local data, message = DevRules.replace(raw, backup, id, restore)
			reason = message
			if not data then
				return nil
			end
			assert(Schema.valid(data), "Dev replacement violated profile schema")
			data.Lease.Expires = os.time() + Config.LeaseSeconds
			return data
		end)
		-- A retry can observe our successful commit after its reply was lost.
		-- This invocation still needs runtime reconstruction exactly once.
		if ok and result and reason == "Replayed" then
			reason = if restore then "ProfileRestored" else "ProfileReset"
		end
		return finish(ok, result, reason)
	end

	return store
end

return ProfileStore
