--!strict
-- Disposable plain tables; no Roblox profile, player or datastore is used.
return function(root: any)
	local News = require(root.game.NewsRules)
	local Career = require(root.game.CareerRules)
	local Config = require(root.game.EconomyConfig)
	local operations = {
		Factory = "FactorySort",
		Postal = "postal",
		Construction = "construction",
		Mechanic = "mechanic",
	}
	local verified, evening = {}, {}
	local function profile()
		return { Balance = 1000, Career = { XP = 0, Earned = 0, Operations = {}, PayRemainder = 0 } }
	end
	for day = 20500, 20575 do
		local midnight = day * 86400
		local edition = News.snapshot(midnight)
		for _, offer in edition.Demand do
			local op = operations[offer.Job] or offer.Job
			local account = profile()
			local wage = Career.applyOperation(account, op, midnight)
			local base = Config.Operations[op].BasePay * 1.10 -- starting rank
			assert(math.abs(wage - base * (1 + offer.Percent / 100)) < 1.01, "Quoted percentage")
			assert(
				account.Balance == 1000 + wage and account.Career.Earned == wage,
				"Wage credited to balance and earned"
			)
			assert(account.Career.XP == Config.Operations[op].XP, "Base XP at midnight")
			verified[op] = true
		end
		local xpJob = operations[edition.XPJob] or edition.XPJob
		local during, after = profile(), profile()
		if xpJob == "Tram" then
			assert(
				Career.applyTramStop(during, 90, 4, false, edition.XPStart) > 0
					and during.Career.XP == 0,
				"Intermediate tram stop pays money only"
			)
			Career.applyTramStop(during, 90, 4, true, edition.XPStart)
			Career.applyTramStop(after, 90, 4, true, edition.XPEnd)
		else
			Career.applyOperation(during, xpJob, edition.XPStart)
			Career.applyOperation(after, xpJob, edition.XPEnd)
		end
		assert(
			during.Career.XP == 2 * Config.Operations[xpJob].XP
				and after.Career.XP == Config.Operations[xpJob].XP,
			"XP window closes exactly at the boundary"
		)
		evening[xpJob] = true
	end
	local n, nx = 0, 0
	for _ in verified do
		n += 1
	end
	for _ in evening do
		nx += 1
	end
	assert(n == 12 and nx == 12, "Every profession participates")
	local legacy, promised = profile(), profile()
	Career.applyTaxiReceipt(legacy, 425)
	Career.applyTaxiReceipt(promised, 768, Config.Operations.Taxi.XP * 2)
	assert(
		legacy.Balance == 1425 and legacy.Career.XP == Config.Operations.Taxi.XP,
		"Historical receipt at base XP"
	)
	assert(
		promised.Balance == 1768 and promised.Career.XP == Config.Operations.Taxi.XP * 2,
		"Quoted double XP is preserved"
	)
	return "PASS actual city news payroll, 12 jobs, tram stop/terminus and frozen taxi awards"
end
