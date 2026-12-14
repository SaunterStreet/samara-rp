--!strict
-- Profile decisions use server timestamps, verified contacts and sensor observations.
local R = {}
R.Roles = {
	DPS = { Level = 3, Cap = 4, Kind = "Patrol", Office = "Police", Car = "volna", Base = 34 },
	Medic = { Level = 2, Cap = 4, Kind = "Ambulance", Office = "Clinic", Car = "kurgan", Base = 95 },
	Clerk = { Level = 2, Cap = 3, Kind = "CivicCar", Office = "CityHall", Car = "volna", Base = 44 },
}
local function integer(v: any, hi: number): boolean
	return type(v) == "number" and v >= 0 and v <= hi and v % 1 == 0
end
function R.new(now: number?): any
	return {
		Role = "",
		Tasks = 0,
		RP = false,
		JoinedAt = now or os.time(),
		SuspendedUntil = 0,
		LastFineAt = 0,
		Log = {},
		Strikes = 0,
	}
end
function R.valid(f: any): boolean
	if
		type(f) ~= "table"
		or type(f.Role) ~= "string"
		or (f.Role ~= "" and not R.Roles[f.Role])
		or type(f.RP) ~= "boolean"
		or type(f.Log) ~= "table"
		or #f.Log > 40
	then
		return false
	end
	for _, k in { "JoinedAt", "SuspendedUntil", "LastFineAt", "Strikes", "Tasks" } do
		if not integer(f[k], 10000000000) then
			return false
		end
	end
	for index, row in f.Log do
		if
			not integer(index, #f.Log)
			or index < 1
			or type(row) ~= "table"
			or type(row.Id) ~= "string"
			or #row.Id > 128
			or type(row.Kind) ~= "string"
			or #row.Kind > 40
			or not integer(
				math.abs(if type(row.Other) == "number" then row.Other else math.huge),
				10000000000000
			)
			or not integer(row.At, 10000000000)
		then
			return false
		end
	end
	return true
end
function R.note(f: any, id: string, kind: string, other: number, now: number): boolean
	for _, row in f.Log do
		if row.Id == id then
			return false
		end
	end
	table.insert(f.Log, { Id = id, Kind = kind, Other = other, At = now })
	if #f.Log > 40 then
		table.remove(f.Log, 1)
	end
	return true
end
function R.protected(f: any, now: number): boolean
	return not f or not f.RP or now - f.JoinedAt < 600
end
function R.apply(f: any, role: string, level: number, count: number, now: number): (boolean, string)
	local spec = R.Roles[role]
	if not spec or f.Role ~= "" and f.Role ~= role then
		return false, "LeaveFirst"
	end
	if f.SuspendedUntil > now then
		return false, "Suspended"
	end
	if level < spec.Level then
		return false, "Level"
	end
	if count >= spec.Cap then
		return false, "Full"
	end
	f.Role, f.RP = role, true
	return true, "Accepted"
end
function R.rank(tasks: number): number
	return if tasks >= 35 then 4 elseif tasks >= 15 then 3 elseif tasks >= 5 then 2 else 1
end
function R.reward(
	data: any,
	id: string,
	other: number,
	now: number,
	multiplier: number,
	role: string
): (boolean, string)
	local f = data.Faction
	if f.Role ~= role or not R.Roles[role] then
		return false, "OffDuty"
	end
	local amount = math.round(R.Roles[role].Base * multiplier * (1 + (R.rank(f.Tasks) - 1) * 0.1))
	if
		data.Balance + amount > 1000000000
		or data.Career.Earned + amount > 1000000000
		or data.Career.XP > 999999995
	then
		return false, "Limit"
	end
	if not R.note(f, id, "Paid", other, now) then
		return false, "Duplicate"
	end
	f.Tasks += 1
	data.Balance += amount
	data.Career.Earned += amount
	data.Career.XP += 5
	return true, "Paid"
end
function R.canStop(f: any, now: number, driver: boolean, road: boolean, distance: number): boolean
	return not R.protected(f, now) and driver and road and distance <= 115
end
function R.fine(
	f: any,
	now: number,
	evidence: any,
	stopped: boolean,
	driver: boolean,
	road: boolean,
	distance: number
): (boolean, string)
	if not R.canStop(f, now, driver, road, distance) or distance > 28 or not stopped then
		return false, "CannotFine"
	end
	if
		not evidence
		or evidence.At > now
		or now - evidence.At > 90
		or (evidence.Reason ~= "Speed" and evidence.Reason ~= "Red")
	then
		return false, "NoEvidence"
	end
	if f.LastFineAt > 0 and now - f.LastFineAt < 300 then
		return false, "FineLimit"
	end
	f.LastFineAt = now
	return true, "Issued"
end
function R.strike(f: any, id: string, other: number, now: number): boolean
	if f.Role == "" or not R.note(f, id, "Misconduct", other, now) then
		return false
	end
	f.Strikes += 1
	if f.Strikes < 3 then
		return false
	end
	f.Role, f.Tasks, f.Strikes, f.SuspendedUntil = "", 0, 0, now + 1800
	R.note(f, "dismiss:" .. id, "Dismissed", 0, now)
	return true
end
local encounterRole = { Stopped = "DPS", Inspected = "DPS", Treated = "Medic", Document = "Clerk" }
function R.caseId(contact: string): string
	return (contact:gsub(":docs$", ""))
end
function R.reportable(f: any, now: number): { any }
	local rows, seen = {}, {}
	for i = #f.Log, 1, -1 do
		local row = f.Log[i]
		if row.Kind == "Filed" then
			seen[R.caseId(row.Id:sub(7))] = true
		end
		local role = if row.Kind:sub(1, 2) == "By" then encounterRole[row.Kind:sub(3)] else nil
		local id = R.caseId(row.Id)
		if role and not seen[id] and row.At <= now and now - row.At <= 1800 then
			seen[id] = true
			table.insert(rows, { Id = id, Other = row.Other, Role = role })
		end
	end
	return rows
end
function R.file(f: any, contact: string, now: number): (boolean, string)
	local id = R.caseId(contact)
	for _, row in R.reportable(f, now) do
		if row.Id == id then
			return R.note(f, "filed:" .. id, "Filed", row.Other, now), "Reported"
		end
	end
	return false, "NoContact"
end
function R.report(f: any, contact: string, other: number, now: number): (boolean, string)
	local id = R.caseId(contact)
	for _, row in f.Log do
		if
			R.caseId(row.Id) == id
			and row.Other == other
			and row.At <= now
			and now - row.At <= 1800
			and encounterRole[row.Kind]
		then
			for _, prior in f.Log do
				if prior.Kind == "Complaint" and R.caseId(prior.Id:sub(8)) == id then
					return false, "Duplicate"
				end
			end
			return R.note(f, "report:" .. id, "Complaint", other, now), "Reported"
		end
	end
	return false, "NoContact"
end
function R.crash(before: number, after: number, seconds: number, surfaceHit: boolean): boolean
	return seconds > 0
		and seconds <= 0.65
		and before >= 38
		and before - after >= 22
		and (before - after) / seconds >= 68
		and surfaceHit
end
function R.delivered(
	tookAt: number,
	now: number,
	travel: number,
	nearClinic: boolean,
	aboard: boolean
): boolean
	return aboard and nearClinic and travel >= 25 and now - tookAt >= 3
end
return table.freeze(R)
