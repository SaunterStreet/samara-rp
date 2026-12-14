--!strict
return function(): any
	local server = game.ServerScriptService.Server
	local r = require(game.ReplicatedStorage.Shared.world.CityRegistry).active()
	local routes = require(game.ReplicatedStorage.Shared.world.TransitRoutes)
	local fares = require(server.game.TransitPassengerService)
	local social = require(server.game.TransportSocialRules)
	local schema = require(server.data.ProfileSchema)
	local economy = require(server.game.EconomyConfig)
	local n = 0
	local function check(ok: boolean, text: string)
		assert(ok, text)
		n += 1
	end
	check(#r.Minibus.Stops == 5, "Five suburban stops")
	local route = routes.get("Minibus")
	check(
		route.Loop and route.Length > 5000 and #route.Points <= 512,
		"RoadGraph connects a bounded return route"
	)
	for _, stop in r.Minibus.Stops do
		local projection = routes.project(route, Vector3.new(table.unpack(stop.RoutePosition)))
		check(projection ~= nil and projection.Distance < 1, "Every stop is on its actual lane")
	end
	local beforeCorner = routes.project(route, Vector3.new(1525, 0, -598))
	local afterCorner = routes.project(route, Vector3.new(1525, 0, -597), beforeCorner.Progress, 80)
	check(
		math.abs(routes.delta(route, beforeCorner.Progress, afterCorner.Progress)) < 3,
		"A one-stud move at the eastern intersection cannot jump 47 studs of route progress"
	)
	check(
		fares.fare("Minibus") == 60
			and fares.fare("Bus") == 40
			and fares.fare("Trolley") == 40
			and fares.fare("Tram") == 40,
		"Live passenger fares are preserved for all four kinds"
	)
	local norm = economy.Operations.Minibus
	local ordered = require(server.game.TransportWorkService).orderedTransitStops(
		"Minibus",
		{ { Progress = 0 }, { Progress = route.Length / 2 } },
		route,
		route.Length - 30
	)
	check(#ordered == 3 and ordered[1] == ordered[3], "Return to the starting stop before payment")
	local dwell = r.Minibus.Stops[1].DwellSeconds
	for _, stop in r.Minibus.Stops do
		dwell += stop.DwellSeconds
	end
	check(
		norm.CycleSeconds == math.ceil(route.Length / (40 / 1.008 * 0.65) + dwell + 20),
		"Operation norm follows route distance and stops"
	)
	check(
		norm.BasePay
			== math.round(
				economy.TargetPerMinute
					* (1 + economy.PremiumPercent.Minibus / 100)
					* norm.CycleSeconds
					/ 60
			),
		"Piecework uses the minibus career premium"
	)
	local p = schema.new()
	p.Balance = 940
	p.TransitReceipts = { minibus_test_0001 = { Amount = 60, Kind = "Minibus", State = "Boarded" } }
	check(schema.valid(p), "A new receipt is valid without changing old profile schema")
	check(
		fares.closeFare(p, "minibus_test_0001", "Minibus", "Complete", true, 990202),
		"A real completed ride stages the bus-equivalent bonus"
	)
	check(
		p.Balance == 940 and p.TransportSocial.Outbox.Amount == 300,
		"Fare remains paid and bonus is durable"
	)
	local driver = schema.new()
	check(social.credit(driver, 990201, p.TransportSocial.Outbox), "Driver credit")
	check(driver.Balance == 1300 and driver.Career.XP == 1, "Same live-passenger reward as bus")
	check(
		social.credit(driver, 990201, p.TransportSocial.Outbox) and driver.Balance == 1300,
		"No duplicate driver bonus"
	)
	check(
		fares.closeFare(p, "minibus_test_0001", "Minibus", "Complete", true, 990202)
			and p.Balance == 940,
		"No duplicate fare closure"
	)
	p.TransitReceipts = { minibus_test_0002 = { Amount = 60, Kind = "Minibus", State = "Pending" } }
	check(
		fares.closeFare(p, "minibus_test_0002", "Minibus", "Refund", false),
		"Cancel refunds its actual tariff"
	)
	check(p.Balance == 1000, "Sixty rubles refunded")
	p.TransitReceipts = { minibus_test_0003 = { Amount = 40, Kind = "Minibus", State = "Boarded" } }
	check(
		not fares.closeFare(p, "minibus_test_0003", "Minibus", "Complete", true, 990202),
		"Do not accept a city fare for a minibus"
	)
	p.TransitReceipts = { city_old_0001 = { Amount = 40, Kind = "Bus", State = "Pending" } }
	check(
		fares.closeFare(p, "city_old_0001", "Bus", "Refund", false) and p.Balance == 1040,
		"Existing city receipts survive"
	)
	return { passed = n, failed = 0 }
end
