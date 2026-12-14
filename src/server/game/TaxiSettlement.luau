--!strict

-- GAME-CURRENCY settlement only. Called by verified server trip completion,
-- never directly from a Remote. Journal adapter must persist UpdateAsync-style
-- transforms; MemoryAdapter is only an isolated Studio substitute.
local Career = require(script.Parent.CareerRules)
local Civic = require(script.Parent.CivicProgression)
local Config = require(script.Parent.EconomyConfig)
local Daily = require(script.Parent.DailyQuestRules)
local News = require(script.Parent.NewsRules)
local taxiXP = Config.Operations.Taxi.XP
local Social = require(script.Parent.TransportSocialRules)
local Settlement = {}
local locks: { [string]: boolean } = {}
local terminals = { Complete = true, Cancelled = true, Declined = true }
local states = {
	Preparing = true,
	Ready = true,
	Holding = true,
	Held = true,
	Crediting = true,
	Refunding = true,
	Complete = true,
	Cancelled = true,
	Declined = true,
}

local function integer(value: any, minimum: number, maximum: number): boolean
	return type(value) == "number"
		and value == value
		and value >= minimum
		and value <= maximum
		and value % 1 == 0
end

local function validId(value: any): boolean
	return type(value) == "string"
		and #value >= 8
		and #value <= 40
		and string.match(value, "^[%w_-]+$") ~= nil
end

local function validUser(value: any): boolean
	return integer(value, -1000000000000, 1000000000000) and value ~= 0
end

local function copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, child in value do
		result[key] = copy(child)
	end
	return result
end

local function heldAmount(value: any): number
	return value.Escrow or value.Fare
end

local function validTransaction(value: any): boolean
	if
		type(value) ~= "table"
		or value.Version ~= 1
		or not validId(value.Id)
		or not validUser(value.RiderId)
		or not validUser(value.DriverId)
		or value.RiderId == value.DriverId
	then
		return false
	end
	if
		not integer(value.Fare, 0, 1000000)
		or (value.QuotedXP ~= nil and value.QuotedXP ~= taxiXP and value.QuotedXP ~= taxiXP * 2)
		or not integer(value.RequestedFare, value.Fare, 1000000)
		or not integer(value.Seconds, if value.TripEscrow then 0 else 1, 900)
		or not integer(
			value.QuotedWage,
			if value.TripEscrow and not value.WorkFrozen then 0 else value.Fare,
			1000000
		)
	then
		return false
	end
	if value.TripEscrow then
		if
			value.TripEscrow ~= true
			or type(value.WorkFrozen) ~= "boolean"
			or not integer(value.Escrow, value.Fare, 1000000)
		then
			return false
		end
		if not value.WorkFrozen and (value.Seconds ~= 0 or value.Decision == "Commit") then
			return false
		end
		if value.WorkFrozen and value.Seconds < 1 then
			return false
		end
	end
	if
		not states[value.State]
		or (value.Decision ~= nil and value.Decision ~= "Commit" and value.Decision ~= "Cancel")
		or type(value.IndexesReady) ~= "boolean"
	then
		return false
	end
	if
		(
			value.State == "Ready"
			or value.State == "Holding"
			or value.State == "Held"
			or value.State == "Crediting"
			or value.State == "Refunding"
			or value.State == "Complete"
		) and not value.IndexesReady
	then
		return false
	end
	if
		value.State == "Complete"
		and (value.Decision ~= "Commit" or not integer(value.DriverWage, value.Fare, 1000000))
	then
		return false
	end
	if value.State == "Cancelled" and value.Decision ~= "Cancel" then
		return false
	end
	return (value.State ~= "Crediting" or value.Decision == "Commit")
		and (value.State ~= "Refunding" or value.Decision == "Cancel")
end

local function validIndex(value: any, userId: number): boolean
	if
		type(value) ~= "table"
		or value.Version ~= 1
		or value.UserId ~= userId
		or type(value.Pending) ~= "table"
	then
		return false
	end
	local count = 0
	for id, present in value.Pending do
		count += 1
		if count > 32 or not validId(id) or present ~= true then
			return false
		end
	end
	return true
end

function Settlement.new(context: any): any
	local journal, profiles = context.journal, context.profiles
	local clock = context.clock or os.time
	assert(
		journal and type(journal.update) == "function" and profiles,
		"Taxi settlement needs journal and profiles"
	)
	local api = {}
	local function transactionKey(id: string): string
		return "TaxiT_" .. id
	end
	local function indexKey(userId: number): string
		return "TaxiU_" .. tostring(userId)
	end
	local function status(transaction: any?, reason: string?, unknown: boolean?): any
		return {
			Id = transaction and transaction.Id,
			State = transaction and transaction.State or "Pending",
			Decision = transaction and transaction.Decision,
			Fare = transaction and transaction.Fare,
			ReservedFare = transaction and heldAmount(transaction),
			Seconds = transaction and transaction.Seconds,
			WorkFrozen = transaction and (not transaction.TripEscrow or transaction.WorkFrozen),
			DriverWage = transaction and transaction.DriverWage,
			Reason = reason or (transaction and transaction.DeclineReason),
			Unknown = unknown == true,
			Pending = not transaction or not terminals[transaction.State],
		}
	end
	local function update(key: string, transform: any): (boolean, any)
		local ok, result = pcall(function()
			return journal:update(key, transform)
		end)
		return ok, if ok then result else nil
	end
	local function read(id: string): (boolean, any)
		local ok, result = update(transactionKey(id), function(raw)
			return raw
		end)
		if not ok or not result then
			return ok, nil
		end
		return true, if validTransaction(result) and result.Id == id then result else nil
	end
	local function change(id: string, transform: any): (boolean, any)
		return update(transactionKey(id), function(raw)
			if not validTransaction(raw) or raw.Id ~= id then
				return nil
			end
			local nextValue = transform(copy(raw))
			assert(validTransaction(nextValue), "Taxi journal transition violated schema")
			return nextValue
		end)
	end
	local function ensureIndex(userId: number, id: string): (boolean, string)
		local reason = "IndexInvalid"
		local ok, result = update(indexKey(userId), function(raw)
			local value = raw or { Version = 1, UserId = userId, Pending = {} }
			if not validIndex(value, userId) then
				return nil
			end
			if not value.Pending[id] then
				local count = 0
				for _ in value.Pending do
					count += 1
				end
				if count >= 32 then
					reason = "IndexFull"
					return nil
				end
			end
			value = copy(value)
			value.Pending[id] = true
			return value
		end)
		if not ok then
			return false, "JournalOutcomeUnknown"
		end
		return result ~= nil, if result then "Indexed" else reason
	end
	local function apply(userId: number, operation: string, mutate: any): (boolean, string)
		local safe, ok, reason = pcall(function()
			return profiles:apply(userId, operation, mutate)
		end)
		return safe and ok == true, if safe then reason else "OutcomeUnknown"
	end
	local function marker(transaction: any, role: string): any
		local data =
			profiles:get(if role == "Rider" then transaction.RiderId else transaction.DriverId)
		local receipt = data and data.Transfers and data.Transfers[transaction.Id]
		local amount = if role == "Rider" then heldAmount(transaction) else transaction.Fare
		if receipt and receipt.Role == role and receipt.Amount == amount then
			return receipt
		end
		return nil
	end
	local function hold(transaction: any, refundInstead: boolean): (boolean, string, any)
		local amount = heldAmount(transaction)
		if not profiles:get(transaction.RiderId) then
			return false, "AwaitingRider", nil
		end
		local ok, reason = apply(
			transaction.RiderId,
			(if refundInstead then "taxi-refund:" else "taxi-hold:") .. transaction.Id,
			function(data)
				data.Transfers = data.Transfers or {}
				local previous = data.Transfers[transaction.Id]
				if previous then
					if previous.Role ~= "Rider" or previous.Amount ~= amount then
						return false, "ReceiptConflict"
					end
					if
						previous.Stage == "Refunded"
						or (not refundInstead and previous.Stage == "Held")
					then
						return true, "ReceiptPresent"
					end
					if previous.Stage ~= "Held" then
						return false, "ReceiptConflict"
					end
				end
				if not previous then
					local count = 0
					for _ in data.Transfers do
						count += 1
					end
					if count >= 32 then
						return false, "ReceiptLimit"
					end
				end
				if not previous and not refundInstead and data.Balance < amount then
					-- Persist a negative hold receipt before declaring a decline.
					-- Otherwise a later lease holder could debit after new income
					-- while an older coordinator was still acknowledging no funds.
					data.Transfers[transaction.Id] = {
						Role = "Rider",
						Stage = "Refunded",
						Amount = amount,
						Debited = false,
					}
					return true, "NotEnoughMoney"
				end
				if refundInstead then
					local debited = previous ~= nil and previous.Stage == "Held"
					local refundable = if debited then amount - (previous.Returned or 0) else 0
					if debited then
						if data.Balance + refundable > Career.MaximumCounter then
							return false, "RiderBalanceLimit"
						end
						data.Balance += refundable
					end
					-- This receipt is also an atomic barrier against a late authorized
					-- hold when cancellation won before the debit was observed.
					data.Transfers[transaction.Id] = {
						Role = "Rider",
						Stage = "Refunded",
						Amount = amount,
						Debited = debited,
						Returned = if debited then amount else 0,
					}
				else
					data.Balance -= amount
					data.Transfers[transaction.Id] = {
						Role = "Rider",
						Stage = "Held",
						Amount = amount,
						Debited = true,
					}
				end
				return true, "ReceiptWritten"
			end
		)
		local receipt = marker(transaction, "Rider")
		return ok and receipt ~= nil, reason, receipt
	end
	local function adjustFare(transaction: any): (boolean, string)
		if not transaction.TripEscrow then
			return true, "NoAdjustment"
		end
		local returned = heldAmount(transaction) - transaction.Fare
		local ok, reason = apply(
			transaction.RiderId,
			"taxi-adjust:" .. transaction.Id,
			function(data)
				local receipt = data.Transfers and data.Transfers[transaction.Id]
				if
					not receipt
					or receipt.Role ~= "Rider"
					or receipt.Stage ~= "Held"
					or receipt.Amount ~= heldAmount(transaction)
				then
					return false, "ReceiptConflict"
				end
				local before = receipt.Returned or 0
				if
					before > returned
					or data.Balance + returned - before > Career.MaximumCounter
				then
					return false, "RiderBalanceLimit"
				end
				data.Balance += returned - before
				receipt.Returned = returned
				return true, "FareAdjusted"
			end
		)
		local receipt = marker(transaction, "Rider")
		return ok
			and receipt ~= nil
			and receipt.Stage == "Held"
			and (receipt.Returned or 0) == returned,
			reason
	end
	local function credit(transaction: any): (boolean, string, any)
		if not profiles:get(transaction.DriverId) then
			return false, "AwaitingDriver", nil
		end
		local ok, reason = apply(
			transaction.DriverId,
			"taxi-credit:" .. transaction.Id,
			function(data)
				data.Transfers = data.Transfers or {}
				local previous = data.Transfers[transaction.Id]
				if previous then
					return previous.Role == "Driver"
						and previous.Stage == "Credited"
						and previous.Amount == transaction.Fare,
						"ReceiptPresent"
				end
				local count = 0
				for _ in data.Transfers do
					count += 1
				end
				if count >= 32 then
					return false, "ReceiptLimit"
				end
				local xpAward = transaction.QuotedXP or taxiXP -- Journals from earlier versions hold the original award.
				if data.Career.XP + xpAward > Career.MaximumCounter then
					return false, "DriverCounterLimit"
				end
				local wage = transaction.QuotedWage -- immutable financial promise, including legacy journals
				if
					wage < transaction.Fare
					or data.Balance + wage > Career.MaximumCounter
					or data.Career.Earned + wage > Career.MaximumCounter
				then
					return false, "DriverCounterLimit"
				end
				local paid = Career.applyTaxiReceipt(data, wage, xpAward)
				data.Transfers[transaction.Id] = {
					Role = "Driver",
					Stage = "Credited",
					Amount = transaction.Fare,
					Wage = paid,
					Seconds = transaction.Seconds,
				}
				Civic.event(data, "TaxiPaid")
				if transaction.TripEscrow and transaction.WorkFrozen then
					Daily.event(
						data,
						"PlayerRide",
						Daily.day(os.time()),
						transaction.DriverId,
						transaction.RiderId
					)
				end
				return true, "DriverCredited"
			end
		)
		local receipt = marker(transaction, "Driver")
		return ok and receipt ~= nil and receipt.Stage == "Credited", reason, receipt
	end
	local function cleanup(transaction: any, active: (() -> boolean)?): boolean
		local complete = true
		for _, role in { "Rider", "Driver" } do
			if active and not active() then
				return false
			end
			local userId = if role == "Rider" then transaction.RiderId else transaction.DriverId
			if not profiles:get(userId) then
				complete = false
				continue
			end
			local ok = apply(userId, "taxi-close:" .. transaction.Id, function(data)
				local receipt = data.Transfers and data.Transfers[transaction.Id]
				if receipt then
					local stage = if transaction.State == "Complete"
						then (if role == "Rider" then "Held" else "Credited")
						else "Refunded"
					if
						receipt.Role ~= role
						or receipt.Amount ~= (if role == "Rider"
							then heldAmount(transaction)
							else transaction.Fare)
						or receipt.Stage ~= stage
					then
						return false, "ReceiptConflict"
					end
					data.Transfers[transaction.Id] = nil
				end
				if receipt and transaction.State == "Complete" and role == "Rider" then
					Civic.event(data, "TaxiRide")
					if transaction.TripEscrow and transaction.WorkFrozen then
						-- The bonus is already in the frozen wage. Only enable the rider's optional tip here.
						Social.finish(data, transaction.Id, transaction.DriverId, 0)
						Daily.event(
							data,
							"PlayerRide",
							Daily.day(os.time()),
							transaction.RiderId,
							transaction.DriverId
						)
					end
				end
				return true, "ReceiptClosed"
			end)
			local after = profiles:get(userId)
			if
				not ok
				or not after
				or (after.Transfers and after.Transfers[transaction.Id]) ~= nil
			then
				complete = false
				continue
			end
			if active and not active() then
				return false
			end
			local indexed, result = update(indexKey(userId), function(raw)
				if raw == nil then
					return { Version = 1, UserId = userId, Pending = {} }
				end
				if not validIndex(raw, userId) then
					return nil
				end
				local value = copy(raw)
				value.Pending[transaction.Id] = nil
				return value
			end)
			if not indexed or not result then
				complete = false
			end
		end
		return complete
	end
	local function run(id: string, active: (() -> boolean)?): any
		-- Every stage rereads a conditionally updated journal record. The bound
		-- covers preparing→held and a committed/refunded recovery in one call.
		for _ = 1, 10 do
			if active and not active() then
				return status(nil, "RecoveryStopped")
			end
			local known, transaction = read(id)
			if active and not active() then
				return status(nil, "RecoveryStopped")
			end
			if not known then
				return status(nil, "JournalOutcomeUnknown", true)
			end
			if not transaction then
				return status(nil, "TransactionMissingOrInvalid")
			end
			if terminals[transaction.State] then
				local result = status(transaction)
				result.CleanupPending = not cleanup(transaction, active)
				return result
			end
			if
				transaction.Decision == "Cancel"
				and (transaction.State == "Preparing" or transaction.State == "Ready")
			then
				local ok, value = change(id, function(current)
					if
						current.Decision == "Cancel"
						and (current.State == "Preparing" or current.State == "Ready")
					then
						current.State = "Cancelled"
					end
					return current
				end)
				if not ok or not value then
					return status(transaction, "JournalOutcomeUnknown", true)
				end
			elseif transaction.State == "Preparing" then
				for _, userId in { transaction.RiderId, transaction.DriverId } do
					local indexed, reason = ensureIndex(userId, id)
					if not indexed then
						if reason == "IndexFull" then
							local ok = change(id, function(current)
								if current.State == "Preparing" then
									current.State, current.DeclineReason = "Declined", "IndexFull"
								end
								return current
							end)
							if not ok then
								return status(transaction, "JournalOutcomeUnknown", true)
							end
							return run(id, active)
						end
						return status(transaction, reason, reason == "JournalOutcomeUnknown")
					end
				end
				local ok, value = change(id, function(current)
					if current.State == "Preparing" then
						current.State, current.IndexesReady = "Ready", true
					end
					return current
				end)
				if not ok or not value then
					return status(transaction, "JournalOutcomeUnknown", true)
				end
			elseif transaction.State == "Ready" then
				local ok, value = change(id, function(current)
					if current.State == "Ready" and current.Decision ~= "Cancel" then
						current.State = "Holding"
					end
					return current
				end)
				if not ok or not value then
					return status(transaction, "JournalOutcomeUnknown", true)
				end
			elseif transaction.State == "Holding" then
				local cancel = transaction.Decision == "Cancel"
				local held, reason, receipt = hold(transaction, cancel)
				if not held then
					return status(transaction, reason, reason == "OutcomeUnknown")
				end
				local ok, value = change(id, function(current)
					if current.State == "Holding" then
						if receipt.Stage == "Refunded" and current.Decision == "Cancel" then
							current.State = "Cancelled"
						elseif receipt.Stage == "Refunded" and receipt.Debited == false then
							current.State, current.DeclineReason = "Declined", "NotEnoughMoney"
						elseif receipt.Stage == "Held" then
							current.State = "Held"
						end
					end
					return current
				end)
				if not ok or not value then
					return status(transaction, "JournalOutcomeUnknown", true)
				end
			elseif transaction.State == "Held" then
				if not transaction.Decision then
					return status(
						transaction,
						if transaction.TripEscrow then "AwaitingWork" else "AwaitingCompletion"
					)
				end
				if transaction.Decision == "Commit" then
					local adjusted, reason = adjustFare(transaction)
					if not adjusted then
						return status(transaction, reason, reason == "OutcomeUnknown")
					end
				end
				local ok, value = change(id, function(current)
					if current.State == "Held" then
						current.State = if current.Decision == "Commit"
							then "Crediting"
							else "Refunding"
					end
					return current
				end)
				if not ok or not value then
					return status(transaction, "JournalOutcomeUnknown", true)
				end
			elseif transaction.State == "Crediting" then
				local paid, reason, receipt = credit(transaction)
				if not paid then
					return status(transaction, reason, reason == "OutcomeUnknown")
				end
				local ok, value = change(id, function(current)
					if current.State == "Crediting" and current.Decision == "Commit" then
						current.State, current.DriverWage = "Complete", receipt.Wage
					end
					return current
				end)
				if not ok or not value then
					return status(transaction, "JournalOutcomeUnknown", true)
				end
			elseif transaction.State == "Refunding" then
				local refunded, reason, receipt = hold(transaction, true)
				if not refunded or receipt.Stage ~= "Refunded" then
					return status(transaction, reason, reason == "OutcomeUnknown")
				end
				local ok, value = change(id, function(current)
					if current.State == "Refunding" and current.Decision == "Cancel" then
						current.State = "Cancelled"
					end
					return current
				end)
				if not ok or not value then
					return status(transaction, "JournalOutcomeUnknown", true)
				end
			end
		end
		return status(nil, "RetryRecovery")
	end
	local function locked(id: string, callback: any): any
		if locks[id] then
			return status(nil, "SettlementBusy")
		end
		locks[id] = true
		local ok, result = pcall(callback)
		locks[id] = nil
		local outcome = if ok then result else status(nil, "OutcomeUnknown", true)
		outcome.Id = outcome.Id or id
		return outcome
	end
	local function prepare(request: any, commitInitially: boolean): any
		if
			type(request) ~= "table"
			or not validId(request.Id)
			or not validUser(request.RiderId)
			or not validUser(request.DriverId)
			or request.RiderId == request.DriverId
			or not integer(request.Fare, 0, 1000000)
			or not integer(request.Seconds, 1, 900)
		then
			return status(nil, "InvalidRequest")
		end
		-- Copy only the validated scalar contract before the first adapter yield.
		request = {
			Id = request.Id,
			RiderId = request.RiderId,
			DriverId = request.DriverId,
			Fare = request.Fare,
			Seconds = request.Seconds,
		}
		return locked(request.Id, function()
			local driver = profiles:get(request.DriverId)
			local xp, remainder =
				if driver then driver.Career.XP else 0,
				if driver then driver.Career.PayRemainder else 0
			local now = clock()
			local xpAward = taxiXP * News.xp("Taxi", now)
			local canQuote = xp + xpAward <= Career.MaximumCounter
			local wage = if canQuote
				then Career.quote(xp, "Taxi", remainder, driver and driver.Career.Operations, now)
				else 0
			local conflict = false
			local counterLimit = false
			local ok, transaction = update(transactionKey(request.Id), function(raw)
				if raw ~= nil then
					if
						not validTransaction(raw)
						or raw.Id ~= request.Id
						or raw.RiderId ~= request.RiderId
						or raw.DriverId ~= request.DriverId
						or raw.RequestedFare ~= request.Fare
						or raw.Seconds ~= request.Seconds
					then
						conflict = true
						return nil
					end
					local value = copy(raw)
					if commitInitially and value.Decision == nil and not terminals[value.State] then
						value.Decision = "Commit"
					end
					return value
				end
				if not canQuote then
					counterLimit = true
					return nil
				end
				return {
					Version = 1,
					Id = request.Id,
					RiderId = request.RiderId,
					DriverId = request.DriverId,
					Fare = math.min(request.Fare, wage),
					RequestedFare = request.Fare,
					Seconds = request.Seconds,
					QuotedWage = wage,
					QuotedXP = xpAward,
					State = "Preparing",
					IndexesReady = false,
					Decision = if commitInitially then "Commit" else nil,
				}
			end)
			if not ok then
				return status(nil, "JournalOutcomeUnknown", true)
			end
			if not transaction then
				return status(
					nil,
					if conflict
						then "TransactionConflict"
						elseif counterLimit then "DriverCounterLimit"
						else "TransactionMissingOrInvalid"
				)
			end
			return run(request.Id)
		end)
	end
	function api.begin(request: any): any
		-- Completed physical trip: persist the commit intent before any hold.
		return prepare(request, true)
	end
	function api.reserve(request: any): any
		-- Explicit financial preparation. A caller must resolve this business
		-- decision; recovery never fabricates trip completion from a held fare.
		return prepare(request, false)
	end
	function api.reserveTrip(request: any): any
		if
			type(request) ~= "table"
			or not validId(request.Id)
			or not validUser(request.RiderId)
			or not validUser(request.DriverId)
			or request.RiderId == request.DriverId
			or not integer(request.Fare, 0, 1000000)
		then
			return status(nil, "InvalidRequest")
		end
		local id, riderId, driverId, fare =
			request.Id, request.RiderId, request.DriverId, request.Fare
		return locked(id, function()
			local conflict = false
			local ok, value = update(transactionKey(id), function(raw)
				if raw then
					if
						not validTransaction(raw)
						or raw.Id ~= id
						or not raw.TripEscrow
						or raw.RiderId ~= riderId
						or raw.DriverId ~= driverId
						or raw.RequestedFare ~= fare
					then
						conflict = true
						return nil
					end
					return raw
				end
				return {
					Version = 1,
					Id = id,
					RiderId = riderId,
					DriverId = driverId,
					Fare = fare,
					Escrow = fare,
					RequestedFare = fare,
					Seconds = 0,
					QuotedWage = 0,
					TripEscrow = true,
					WorkFrozen = false,
					State = "Preparing",
					IndexesReady = false,
				}
			end)
			if not ok then
				return status(nil, "JournalOutcomeUnknown", true)
			end
			if not value then
				return status(
					nil,
					if conflict then "TransactionConflict" else "TransactionMissingOrInvalid"
				)
			end
			return run(id)
		end)
	end
	function api.freezeWorkSeconds(id: any, seconds: any): any
		if not validId(id) or not integer(seconds, 1, 900) then
			return status(nil, "InvalidRequest")
		end
		return locked(id, function()
			local conflict, unavailable = false, false
			local driver: any
			local known, before = read(id)
			if not known then
				return status(nil, "JournalOutcomeUnknown", true)
			end
			if before then
				driver = profiles:get(before.DriverId)
			end
			local xp = if driver then driver.Career.XP else 0
			local remainder = if driver then driver.Career.PayRemainder else 0
			local now = clock()
			local xpAward = taxiXP * News.xp("Taxi", now)
			local wage = if xp + xpAward <= Career.MaximumCounter
				then Career.quote(xp, "Taxi", remainder, driver and driver.Career.Operations, now)
					+ Config.LivePassengerBonus
				else 0
			local ok, transaction = change(id, function(current)
				if not current.TripEscrow then
					conflict = true
				elseif current.WorkFrozen then
					conflict = current.Seconds ~= seconds
				elseif
					current.Decision == "Cancel"
					or terminals[current.State]
					or current.State ~= "Held"
					or wage <= 0
				then
					unavailable = true
				else
					-- Verified physical work and Commit are one durable write: recovery
					-- never estimates labor or loses the completion decision.
					current.WorkFrozen, current.Seconds, current.QuotedWage = true, seconds, wage
					current.QuotedXP = xpAward
					current.Fare = math.min(current.Escrow, wage)
					current.Decision = "Commit"
				end
				return current
			end)
			if not ok then
				return status(before, "JournalOutcomeUnknown", true)
			end
			if not transaction then
				return status(nil, "TransactionMissingOrInvalid")
			end
			if conflict or unavailable then
				return status(transaction, if conflict then "WorkConflict" else "WorkNotAccepted")
			end
			return run(id)
		end)
	end
	function api.cancelTrip(request: any): any
		-- A booking cancelled while its first reserve write was unknown still
		-- needs a durable tombstone, rather than assuming a missing read proves
		-- that an older UpdateAsync can never finish later.
		if
			type(request) ~= "table"
			or not validId(request.Id)
			or not validUser(request.RiderId)
			or not validUser(request.DriverId)
			or request.RiderId == request.DriverId
			or not integer(request.Fare, 0, 1000000)
		then
			return status(nil, "InvalidRequest")
		end
		local id, riderId, driverId, fare =
			request.Id, request.RiderId, request.DriverId, request.Fare
		return locked(id, function()
			local conflict = false
			local ok, value = update(transactionKey(id), function(raw)
				if raw == nil then
					return {
						Version = 1,
						Id = id,
						RiderId = riderId,
						DriverId = driverId,
						Fare = fare,
						Escrow = fare,
						RequestedFare = fare,
						Seconds = 0,
						QuotedWage = 0,
						TripEscrow = true,
						WorkFrozen = false,
						State = "Cancelled",
						IndexesReady = false,
						Decision = "Cancel",
					}
				end
				if
					not validTransaction(raw)
					or raw.Id ~= id
					or not raw.TripEscrow
					or raw.RiderId ~= riderId
					or raw.DriverId ~= driverId
					or raw.RequestedFare ~= fare
				then
					conflict = true
					return nil
				end
				local current = copy(raw)
				if not terminals[current.State] and not current.Decision then
					current.Decision = "Cancel"
				end
				if
					current.Decision == "Cancel"
					and (current.State == "Preparing" or current.State == "Ready")
				then
					current.State = "Cancelled"
				end
				return current
			end)
			if not ok then
				return status(nil, "JournalOutcomeUnknown", true)
			end
			if not value then
				return status(
					nil,
					if conflict then "TransactionConflict" else "TransactionMissingOrInvalid"
				)
			end
			return run(id)
		end)
	end
	local function decide(id: any, decision: string): any
		if not validId(id) then
			return status(nil, "InvalidRequest")
		end
		return locked(id, function()
			local needsWork = false
			local ok, transaction = change(id, function(current)
				if not terminals[current.State] and current.Decision == nil then
					if decision == "Commit" and current.TripEscrow and not current.WorkFrozen then
						needsWork = true
					else
						current.Decision = decision
					end
				end
				return current
			end)
			if not ok then
				return status(nil, "JournalOutcomeUnknown", true)
			end
			if not transaction then
				return status(nil, "TransactionMissingOrInvalid")
			end
			if needsWork then
				return status(transaction, "WorkNotFrozen")
			end
			local result = run(id)
			if transaction.Decision and transaction.Decision ~= decision then
				result.Reason = "DecisionAlready" .. transaction.Decision
			end
			return result
		end)
	end
	function api.complete(id: any): any
		return decide(id, "Commit")
	end
	function api.cancel(id: any): any
		return decide(id, "Cancel")
	end
	function api.recover(
		userId: any,
		abandonUnfinished: boolean?,
		knownOldIds: any?,
		active: (() -> boolean)?
	): ({ any }, any)
		-- The second return is a trusted login snapshot. Old callers still receive
		-- the same result array. Once captured, retries MUST pass only these IDs:
		-- rereading TaxiU with abandon=true could cancel a new live reservation.
		local metadata: any = { IndexKnown = false }
		if not validUser(userId) then
			return { status(nil, "InvalidRequest") }, metadata
		end
		local ids, results = {}, {}
		if knownOldIds ~= nil then
			if type(knownOldIds) ~= "table" then
				return { status(nil, "InvalidRecoveryIds") }, metadata
			end
			local seen, count = {}, 0
			for key, id in knownOldIds do
				count += 1
				if
					count > 32
					or not integer(key, 1, 32)
					or not validId(id)
					or not string.match(id, "^[A-Za-z0-9_-]+$")
					or seen[id]
				then
					return { status(nil, "InvalidRecoveryIds") }, metadata
				end
				seen[id] = true
			end
			for i = 1, count do
				if rawget(knownOldIds, i) == nil then
					return { status(nil, "InvalidRecoveryIds") }, metadata
				end
				table.insert(ids, knownOldIds[i])
			end
		else
			if active and not active() then
				return { status(nil, "RecoveryStopped") }, metadata
			end
			local ok, index = update(indexKey(userId), function(raw)
				return raw
			end)
			if not ok then
				return { status(nil, "JournalOutcomeUnknown", true) }, metadata
			end
			if index ~= nil and not validIndex(index, userId) then
				return { status(nil, "IndexInvalid") }, metadata
			end
			for id in if index then index.Pending else {} do
				table.insert(ids, id)
			end
		end
		table.sort(ids)
		metadata.IndexKnown, metadata.Ids = true, table.clone(ids)
		for _, id in ids do
			if active and not active() then
				table.insert(results, status(nil, "RecoveryStopped"))
				break
			end
			table.insert(
				results,
				locked(id, function()
					local known, transaction = read(id)
					if active and not active() then
						return status(nil, "RecoveryStopped")
					end
					if not known then
						return status(nil, "JournalOutcomeUnknown", true)
					end
					if not transaction then
						return status(nil, "TransactionMissingOrInvalid")
					end
					if transaction.RiderId ~= userId and transaction.DriverId ~= userId then
						return status(transaction, "TransactionUserMismatch")
					end
					if abandonUnfinished == true then
						if
							transaction
							and transaction.TripEscrow
							and not transaction.WorkFrozen
							and not transaction.Decision
							and not terminals[transaction.State]
						then
							local changed = change(id, function(current)
								if
									current.TripEscrow
									and not current.WorkFrozen
									and not current.Decision
									and not terminals[current.State]
								then
									current.Decision = "Cancel"
								end
								return current
							end)
							if not changed then
								return status(transaction, "JournalOutcomeUnknown", true)
							end
						end
					end
					return run(id, active)
				end)
			)
		end
		return results, metadata
	end
	function api.inspect(id: any): any
		if not validId(id) then
			return status(nil, "InvalidRequest")
		end
		local known, transaction = read(id)
		return status(
			transaction,
			if not known
				then "JournalOutcomeUnknown"
				elseif not transaction then "TransactionMissingOrInvalid"
				else nil,
			not known
		)
	end
	return api
end

return Settlement
