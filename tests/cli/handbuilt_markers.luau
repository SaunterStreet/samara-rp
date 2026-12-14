--!strict
local schema = require("../../src/shared/world/MarkerSchema")
local validator = require("../../src/shared/world/MarkerValidation")
local function row(kind: string, a: any, path: string): any
	return { kind = kind, a = a, path = path }
end
local function run(rows: { any }, rooms: any?): any
	return validator.check(schema, rows, rooms or {})
end
local garages = run({
	row("HomeGarage", { HomeId = "Birch", OwnerUserId = 3 }, "HomeGarage/Birch"),
	row("HomeGarage", { HomeId = "Birch", OwnerUserId = 4 }, "HomeGarage/Linden"),
})
assert(
	#garages.issues == 0 and #garages.rows == 2,
	"Assigned driveway markers can share a preferred house address"
)
local empty = run({})
assert(not empty.ready.Spawn and not empty.ready.Tram and empty.missing["Stop/Tram"][2] == 2)
local doors = run({}, { Workshop = true, Station = true })
assert(doors.ready.Factory and doors.ready.Passport and not doors.ready.Tram)
local added = run({ row("Parking", { Kind = "Dealer", Id = "Bay" }, "Dealer/One") }, {
	Dealer = true,
	PostOffice = true,
	Mechanic = true,
	DrivingSchool = true,
	ApartmentPanel = true,
})
assert(added.ready.Dealer and added.ready.Mechanic)
assert(not added.ready.Postal and added.missing["Address/Postal"][2] == 3)
assert(not added.ready.School and added.missing["Parking/Training"])
local rows = {
	row("Spawn", {}, "Spawn/One"),
	row("Desk", { Id = "Tram" }, "Desk/Tram"),
	row("Parking", { Kind = "Tram", Id = "Depot" }, "Parking/Tram"),
	row("Waypoint", { Route = "Tram", Order = 2 }, "Waypoint/B"),
	row("Waypoint", { Route = "Tram", Order = 1 }, "Waypoint/A"),
	row("Stop", { Route = "Tram", Order = 2, Label = "B" }, "Stop/B"),
	row("Stop", { Route = "Tram", Order = 1, Label = "A" }, "Stop/A"),
}
local complete = run(rows)
assert(complete.ready.Tram and complete.ready.Spawn and #complete.issues == 0)
local ordered = {}
for _, r in complete.rows do
	if r.kind == "Waypoint" then
		table.insert(ordered, r.a.Order)
	end
end
assert(ordered[1] == 1 and ordered[2] == 2)
for _, case in
	{
		row("Stop", { Route = "Tram", Order = 4, Label = "Gap" }, "Stop/D"),
		row("Stop", { Route = "Tram", Order = 2, Label = "Dup" }, "Stop/C"),
		row("Stop", { Route = "Tram", Order = 3 }, "Stop/C"),
		row("Stop", { Route = "Tram", Order = 2.5, Label = "Bad" }, "Stop/C"),
	}
do
	local bad = table.clone(rows)
	table.insert(bad, case)
	local report = run(bad)
	assert(not report.ready.Tram and report.ready.Spawn and #report.issues > 0)
end
local duplicate = run({ row("Spawn", {}, "a"), row("Spawn", {}, "b") })
assert(not duplicate.ready.Spawn and #duplicate.issues == 2)
local wall = row("Spawn", {}, "Spawn/wall")
wall.error = "wall"
assert(not run({ wall }).ready.Spawn)
assert(#run({ row("Desk", { Id = "Unknown" }, "Desk/X") }).issues == 1)
print(
	"PASS manual marker rules: empty, partial, interior, ready, ordering, duplicate, gap, bad attributes, obstruction"
)
local introduction = row("Address", { Job = "DepotIntro", Id = "Workshop" }, "Address/Introduction")
assert(#run({ introduction }).issues == 1)
introduction.a.ParkingPosition = { 2, 1, 6 }
local introOnly = run({ introduction }, { Pizzeria = true })
assert(#introOnly.rows == 1 and #introOnly.issues == 0 and introOnly.missing["Address/Depot"])
