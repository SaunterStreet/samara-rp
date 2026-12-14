--!strict

-- Login recovery is independent of Ready/other jobs. The initial taxi-only gate
-- opens after one trusted index snapshot; retries never discover newer trips.
local Recovery = {}
local maximumAttempts = 12

function Recovery.blocks(state: any, action: string): boolean
	return (state == nil or not state.IndexKnown)
		and (string.sub(action, 1, 4) == "Taxi" or action == "OpenTaxi" or action == "PhoneTaxi")
end

function Recovery.stop(state: any)
	if state then
		state.Stopped = true
	end
end

function Recovery.start(context: any): any
	assert(
		type(context.recover) == "function"
			and type(context.isCurrent) == "function"
			and type(context.schedule) == "function",
		"Taxi login recovery needs scoped server callbacks"
	)
	local state: any = {
		IndexKnown = false,
		Pending = true,
		Attempts = 0,
		RetryExhausted = false,
		Stopped = false,
	}
	local function active(): boolean
		return not state.Stopped and context.isCurrent()
	end
	local advance: () -> ()
	advance = function()
		if not active() then
			state.Stopped = true
			return
		end
		state.Attempts += 1
		local ok, rows, metadata =
			pcall(context.recover, context.userId, true, state.OldIds, active)
		if not active() then
			state.Stopped = true
			return
		end
		if ok and metadata and metadata.IndexKnown == true and not state.IndexKnown then
			state.OldIds = table.freeze(table.clone(metadata.Ids))
			state.IndexKnown = true
		end
		state.Pending = not state.IndexKnown or not ok
		if ok then
			for _, row in rows do
				if row.Pending or row.Unknown or row.CleanupPending then
					state.Pending = true
				end
			end
		end
		if state.Pending and state.Attempts >= maximumAttempts then
			-- Keep the journal and Pending truth. Reconnect starts a new scoped
			-- budget; an unknown index keeps only taxi gated, never other jobs.
			state.RetryExhausted = true
		end
		if context.changed then
			context.changed(state)
		end
		if state.Pending and not state.RetryExhausted then
			context.schedule(math.min(30, 2 ^ (state.Attempts - 1)), advance)
		end
	end
	context.schedule(0, advance)
	return state
end

return Recovery
