--!strict
local function check(ok: any, message: string?)
	assert(ok, message or "Household scenario failed at line " .. debug.info(2, "l"))
end
local R = require("../../src/server/game/HouseholdRules")
local Family = require("../../src/server/game/FamilyRegistry")
local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local c = {}
	for k, item in v do
		c[k] = copy(item)
	end
	return c
end
local prices = {
	Dorm = { Rent = 300, Buy = 18000 },
	Panel = { Rent = 1200, Buy = 105000 },
	House = { Rent = 4800, Buy = 310000 },
}
local d = { Balance = 300, Household = R.new() }
local function edit(act: string, args: any, rev: number?): boolean
	args.Revision = rev or d.Household.Home.Revision
	return R.edit(d, act, args, prices, 50, "Lobby-1")
end
check(not edit("Buy", { Tier = "Panel" }) and d.Balance == 300)
check(edit("Rent", { Tier = "Dorm" }) and d.Balance == 0 and not edit("Rent", { Tier = "Dorm" }, 0))
check(
	R.active(d.Household.Home, 50 + 7 * 86400 - 1)
		and not R.active(d.Household.Home, 50 + 7 * 86400)
)
d.Balance = 50000
for i = 1, 10 do
	check(edit("Place", { Kind = "Chair", X = -7 + i, Z = -6, R = 0 }))
end
local saved = copy(d)
check(R.valid(saved.Household) and #saved.Household.Home.Items == 10 and saved.Balance == 49400)
local beforeFinish = copy(d)
check(
	edit("Finish", { Surface = "Wall", Finish = "Sage" })
		and edit("Finish", { Surface = "Floor", Finish = "Walnut" })
)
check(
	d.Balance == beforeFinish.Balance
		and #d.Household.Home.Items == #beforeFinish.Household.Home.Items
)
check(d.Household.Home.NextId == beforeFinish.Household.Home.NextId and R.valid(d.Household))
check(
	not edit("Finish", { Surface = "Floor", Finish = "Injected" })
		and not edit("Finish", { Surface = "Items", Finish = "Walnut" })
)
local corrupt = copy(d.Household)
corrupt.Home.Wall = "Forged"
check(not R.valid(corrupt) and R.valid(beforeFinish.Household))
check(not edit("Place", { Kind = "Chair", X = -6, Z = -6, R = 0 }))
check(not edit("Place", { Kind = "Unknown", X = 1, Z = 1, R = 0 }))
check(not edit("Move", { Id = 1, X = 0, Z = 0, R = 44 }))
check(not edit("Move", { Id = 1, X = 0, Z = 6, R = 0 }), "exit kept clear")
check(edit("Move", { Id = 1, X = 0, Z = 0, R = 1 }) and edit("Remove", { Id = 1 }))
check(
	d.Balance == saved.Balance and not edit("Remove", { Id = 1 }) and #d.Household.Home.Items == 9
)
check(edit("Buy", { Tier = "Dorm" }) and not edit("Rent", { Tier = "Dorm" }))
check(edit("Access", { Access = "Nobody" }))
check(R.admitted("Nobody", true, false, false, false))
check(R.admitted("Nobody", false, true, false, false))
check(not R.admitted("Nobody", false, false, true, false))
check(R.admitted("Nobody", false, false, false, true))
check(R.admitted("Friends", false, false, true, false))
check(not R.admitted("Friends", false, false, false, false))
check(R.admitted("All", false, false, false, false))
d.Balance = 1000000
check(edit("Buy", { Tier = "House" }))
for x = -15, 15 do
	for z = -15, 0 do
		if #d.Household.Home.Items < 150 then
			edit("Place", { Kind = "Chair", X = x, Z = z, R = 0 })
		end
	end
end
check(#d.Household.Home.Items == 150 and R.valid(d.Household))
check(not edit("Place", { Kind = "Chair", X = 12, Z = 1, R = 0 }))
local profiles: any = { records = {} }
function profiles:get(uid: number): any
	return self.records[uid]
end
function profiles:apply(uid: number, _id: any, mut: any): (boolean, string)
	local next_ = copy(self.records[uid])
	local ok, why = mut(next_)
	if ok then
		check(R.valid(next_.Household))
		self.records[uid] = next_
	end
	return ok, why
end
local adapter: any = { rows = {} }
function adapter:get(key: string): any
	return copy(self.rows[key])
end
function adapter:update(key: string, transform: any): any
	local next_ = transform(self:get(key))
	if next_ then
		self.rows[key] = copy(next_)
	end
	if self.loseReply then
		self.loseReply = false
		error("lost commit acknowledgement")
	end
	return next_
end
for uid = 1, 8 do
	profiles.records[uid] = { Household = R.new() }
end
local reg = Family.new(profiles, adapter)
local id = "00000000-0000-4000-a000-123456789abc"
adapter.loseReply = true
check(not reg.start(1, { Id = id, Phase = "Create", Name = "Orbit", Preset = "Orbit", Colour = 2 }))
check(profiles:get(1).Household.Family.Phase == "Create")
reg = Family.new(profiles, adapter)
check(reg.recover(1))
for uid = 2, 6 do
	check(reg.start(uid, { Id = id, Phase = "Join", Sponsor = 1 }))
end
check(
	not reg.start(7, { Id = id, Phase = "Join", Sponsor = 1 })
		and profiles:get(7).Household.Family == nil
)
local n = 0
for _ in reg.get(id).Members do
	n += 1
end
check(n == 6)
adapter.loseReply = true
check(not reg.start(1, { Id = id, Phase = "Leave" }))
reg = Family.new(profiles, adapter)
check(reg.recover(1))
check(reg.get(id).Owner == 2 and not reg.get(id).Members["1"])
check(not reg.start(7, { Id = id, Phase = "Join", Sponsor = 1 }))
check(reg.start(7, { Id = id, Phase = "Join", Sponsor = 2 }))
local key = "Family_" .. id
local healthy = copy(adapter.rows[key])
adapter.rows[key].Owner = 999999
check(
	reg.get(id) == nil and not reg.start(8, { Id = id, Phase = "Join", Sponsor = 2 }),
	"Corrupt shared family is not presented or overwritten"
)
check(adapter.rows[key].Owner == 999999 and profiles:get(8).Household.Family.Phase == "Join")
adapter.rows[key] = healthy
check(
	not reg.recover(8) and profiles:get(8).Household.Family == nil,
	"Recovery resumes after record is valid again"
)
print(
	"PASS households: funds, replay, lease expiry, 10 items and 150 maximum, collisions, door locks, 6 slots, durable join/leave and lost writes"
)

-- All owners keep their home even when every existing urban plot is occupied.
local PlotRegistry = require("../../src/server/game/HousePlotRegistry")
local now = os.time()
local ids, sites = {}, {}
for i = 1, 14 do
	ids[i] = ("00000000-0000-4000-a000-%012d"):format(i)
	if i <= 12 then
		sites[i] = ("Garden%03d"):format(i)
	end
	profiles.records[100 + i] = { Balance = 400000, Household = R.new() }
end
local plots = PlotRegistry.new(profiles, sites, prices)
local occupancy = PlotRegistry.assignments(sites)
check(not PlotRegistry.availableAddress("Garden042") and PlotRegistry.availableAddress("Garden003"))
local migrated = PlotRegistry.assignments({ "Garden003" })
check(migrated.claim(41, "Garden042") == "Garden003")
check(migrated.claim(42, "Garden042") == "Rural001")
local physical = {}
for i = 1, 14 do
	local uid = 100 + i
	local ok, why = plots.begin(uid, ids[i], "Buy", 0, now)
	local d = profiles:get(uid)
	check(ok and why == "Housewarming" and d.Balance == 90400 and d.Household.Home.PlotId)
	local addr = occupancy.claim(uid, "Garden001")
	check(not physical[addr] and occupancy.claim(uid, "Garden002") == addr)
	physical[addr] = uid
	if i == 13 then
		check(addr == "Rural001")
	elseif i == 14 then
		check(addr == "Rural002")
	end
end
occupancy.release(101)
check(occupancy.claim(801, "Garden001") == "Garden001")
check(occupancy.claim(113, "Garden001") == "Rural001")
occupancy.release(113)
check(occupancy.claim(999, "Garden001") == "Rural001")
local independent = PlotRegistry.assignments(sites)
check(independent.claim(113, "Garden001") == "Garden001")
local first = profiles:get(101)
local house = first.Household.Home
check(not plots.begin(101, ids[14], "Buy", 0, now) and first.Balance == 90400)
local function garden(
	act: string,
	slot: number,
	kind: string,
	turn: number,
	revision: number?
): boolean
	return R.edit(
		first,
		act,
		{ Revision = revision or house.Revision, Slot = slot, Kind = kind, R = turn },
		prices,
		now,
		nil
	)
end
check(
	garden("GardenPlace", 2, "OrchardTree", 1)
		and first.Balance == 90190
		and house.Garden["2"].Kind == "OrchardTree"
)
check(not garden("GardenPlace", 2, "GardenBench", 0) and not garden("GardenPlace", 7, "Flowers", 0))
check(
	not garden("GardenPlace", 2, "OrchardTree", 2, 1) and not garden("GardenPlace", 1, "BadKind", 0)
)
check(
	garden("GardenPlace", 2, "OrchardTree", 3)
		and first.Balance == 90190
		and house.Garden["2"].R == 3
)
check(
	garden("GardenRemove", 2, "", 0)
		and not garden("GardenRemove", 2, "", 0)
		and R.valid(first.Household)
)
local legacy = copy(first)
legacy.Household.Home.PlotId = nil
legacy.Household.Home.Welcomed = nil
legacy.Household.Home.Items = { { Kind = "Chair", Id = 1, R = 0, X = -6, Z = -6 } }
legacy.Household.Home.NextId = 2
profiles.records[201] = legacy
check(plots.begin(201, ids[1], "Recover", legacy.Household.Home.Revision, now))
local restored = profiles:get(201)
check(
	restored.Household.Home.PlotId
		and restored.Balance == legacy.Balance
		and restored.Household.Home.Items[1].Kind == "Chair"
		and restored.Household.Home.Welcomed
)
print(
	"PASS estates: simultaneous joins, release, reconnect, two servers, 13th/14th owners, old furniture, single housewarming and garden edits"
)
