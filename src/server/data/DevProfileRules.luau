--!strict
-- Pure replacement rules. Store owns the lease, backup write and authorization.
local Schema = require(script.Parent.ProfileSchema)
local Business = require(script.Parent.Parent.game.BusinessRules)
local Access = require(script.Parent.Parent.game.DevAccess)
local Rules = {}
function Rules.allowed(studio: boolean, gameId: number, userId: number): boolean
	return Access.check(studio, gameId, userId)
end
function Rules.requestId(id: any): boolean
	return type(id) == "string" and #id == 36 and id:match("^[%x%-]+$") ~= nil
end
function Rules.settled(data: any): boolean
	if data.Business and data.Business.Pending then
		return false
	end
	for _, transfer in data.Transfers or {} do
		if transfer.Stage == "Held" then
			return false
		end
	end
	return next(data.TransitReceipts or {}) == nil
end
function Rules.backup(raw: any, userId: number): any
	if
		type(raw) ~= "table"
		or raw.Version ~= 1
		or raw.UserId ~= userId
		or type(raw.SavedAt) ~= "number"
		or raw.SavedAt % 1 ~= 0
		or raw.SavedAt < 0
		or raw.SavedAt > 1e11
		or type(raw.Revision) ~= "number"
		or raw.Revision % 1 ~= 0
		or raw.Revision < 1
		or raw.Revision > 1e9
		or type(raw.OperationId) ~= "string"
		or not Rules.requestId(raw.OperationId:match("^Reset:(.+)$"))
		or type(raw.SourceToken) ~= "string"
		or #raw.SourceToken < 1
		or #raw.SourceToken > 100
		or type(raw.SourceExpires) ~= "number"
		or raw.SourceExpires % 1 ~= 0
		or raw.SourceExpires < 0
		or raw.SourceExpires > 1e11
		or not Schema.valid(raw.Profile)
		or raw.Profile.Lease ~= nil
	then
		return nil
	end
	return Schema.migrate(raw.Profile)
end
function Rules.replace(
	current: any,
	backup: any,
	operationId: string,
	restore: boolean
): (any, string)
	local journal =
		Schema.copy(current.DevReplacements or { Revision = 0, Order = {}, Receipts = {} })
	if journal.Receipts[operationId] then
		return Schema.copy(current), "Replayed"
	end
	if not Rules.settled(current) then
		return nil, "PendingSettlement"
	end
	local data = if restore then backup and Schema.migrate(backup) else Schema.new()
	if not data or not Rules.settled(data) then
		return nil, "InvalidBackup"
	end
	if not restore then
		-- These are device preferences, so a tester can replay a fresh arrival in their chosen language.
		data.Language = current.Language
		data.AudioMix = Schema.copy(current.AudioMix)
	end
	-- Settled cross-player receipts are operational tombstones, not progress.
	-- Keep them so resetting cannot make login recovery credit a trip twice.
	Business.retainSerial(current, data)
	data.Transfers = data.Transfers or {}
	for key, value in current.Transfers or {} do
		data.Transfers[key] = Schema.copy(value)
	end
	local count = 0
	for _ in data.Transfers do
		count += 1
	end
	if count > 32 then
		return nil, "ReceiptLimit"
	end
	journal.Revision += 1
	journal.Receipts[operationId] = true
	table.insert(journal.Order, operationId)
	while #journal.Order > 128 do
		journal.Receipts[table.remove(journal.Order, 1)] = nil
	end
	data.DevReplacements, data.Lease = journal, Schema.copy(current.Lease)
	return data, if restore then "ProfileRestored" else "ProfileReset"
end
return Rules
