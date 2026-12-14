--!strict
-- Invitations are private to their recipient and expire with this server event.
local Rules = {}
Rules.Kinds = table.freeze({ "Housewarming", "Wedding", "FamilyDay", "Courtyard" })
Rules.Duration = 15 * 60
Rules.InviteSeconds = 120
Rules.Capacity = 12

function Rules.create(kind: string, host: number, now: number): any?
	if not table.find(Rules.Kinds, kind) then
		return nil
	end
	return {
		kind = kind,
		host = host,
		ends = now + Rules.Duration,
		guests = {},
		invited = {},
		lastInvite = {},
	}
end

function Rules.invite(event: any, to: number, now: number): boolean
	if
		now >= event.ends
		or to == event.host
		or event.guests[to]
		or now - (event.lastInvite[to] or -1e6) < 30
	then
		return false
	end
	local count = 0
	for _ in event.guests do
		count += 1
	end
	for uid, expires in event.invited do
		if expires <= now then
			event.invited[uid] = nil
		else
			count += 1
		end
	end
	if count >= Rules.Capacity or event.invited[to] then
		return false
	end
	event.invited[to] = math.min(now + Rules.InviteSeconds, event.ends)
	event.lastInvite[to] = now
	return true
end

function Rules.reply(event: any, uid: number, accept: boolean, now: number): boolean
	local expires = event.invited[uid]
	event.invited[uid] = nil
	if not expires or now >= math.min(expires, event.ends) then
		return false
	end
	if accept then
		event.guests[uid] = true
	end
	return true
end

function Rules.remove(event: any, uid: number)
	event.invited[uid], event.guests[uid], event.lastInvite[uid] = nil, nil, nil
end
return table.freeze(Rules)
