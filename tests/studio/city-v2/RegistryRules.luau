--!strict
-- Pure coordinate regressions; never opens a profile or advances gameplay.
local Tests = {}
function Tests.run(Registry: any, layout: any): number
	local registry = Registry.fromLayout(layout)
	local count = 0
	local function check(ok: boolean, message: string)
		assert(ok, message)
		count += 1
	end
	for id, site in registry.Sites do
		check(registry.inside(id, site.Frame.Position + Vector3.new(0, 3, 0)), id .. " floor")
		check(not registry.inside(id, site.Entry), id .. " entry is outside collision shell")
		check(
			not registry.inside(id, site.Frame.Position + Vector3.new(0, 15, 0)),
			id .. " upper floor"
		)
		check((site.Entry - registry.Spawn).Magnitude <= 300, id .. " beginner walking radius")
	end
	-- The two opposite-facing entrances caught the old fixed-world interior checks.
	check(
		(registry.Sites.Passport.Entry - Vector3.new(-757, 2, -612.707)).Magnitude < 0.01,
		"East-facing passport entry"
	)
	check(
		(registry.Sites.Bank.Entry - Vector3.new(-643, 2, -629.631)).Magnitude < 0.01,
		"West-facing bank entry"
	)
	check(
		registry.inside("Bank", registry.Sites.Bank.Desk + Vector3.new(0, 3, 0)),
		"Bank terminal inside"
	)
	check(not registry.inside("Unknown", registry.Spawn), "Unknown building is not an interior")
	check(math.abs(registry.WorkParking.Position.Y - 4.8) < 0.01, "Moped initial parking clearance")
	check(registry.WorkParking.UpVector:Dot(Vector3.yAxis) > 0.999, "Parking stays upright")
	check(
		#registry.NPCWaypoints >= registry.NPCCount and registry.NPCCount == 4,
		"Bounded pedestrian routes"
	)
	check(registry.Square[3] == 120 and registry.Square[4] == 80, "Compact station plaza")
	check(layout.cluster.coverage >= 0.6, "Dense perimeter block")
	check(
		#layout.cluster.infill >= 20,
		"Square has surrounding streets, not five isolated buildings"
	)
	return count
end
return Tests
