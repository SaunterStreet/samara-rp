--!strict
-- Pure data/rules regression. This is not player acceptance.
return function(server: any): any
	local CS = require(server.data.CivicSchema)
	local R = require(server.game.DrivingSchoolRules)
	local passed = 0
	local function check(ok: boolean, message: string)
		assert(ok, message)
		passed += 1
	end
	for old, expected in { 1, 4, 8 } do
		local data = { Balance = 12000, Owned = { volna = true }, Immersion = CS.new() }
		data.Immersion.BankCard = { Id = "fixture", Design = old, Signed = true, Issued = 1 }
		check(CS.valid(data.Immersion), "Legacy profile remains loadable")
		check(CS.migrateCardDesign(data), "Legacy design upgrades")
		check(data.Immersion.BankCard.Design == expected, "Preserve original design identity")
		check(not CS.migrateCardDesign(data), "Upgrade is repeat-safe")
		check(
			CS.valid(data.Immersion) and data.Balance == 12000 and data.Owned.volna,
			"Preserve profile and ownership"
		)
	end
	for design = 1, 11 do
		local immersion = CS.new()
		immersion.BankCard =
			{ Id = "fixture", Design = design, DesignVersion = 2, Signed = true, Issued = 1 }
		check(CS.valid(immersion) == (design <= 10), "Validate new artwork range")
	end
	local bad = { Immersion = CS.new() }
	bad.Immersion.BankCard = { Id = "fixture", Design = 99, Signed = true, Issued = 1 }
	check(
		not CS.migrateCardDesign(bad) and not CS.valid(bad.Immersion),
		"Corrupt artwork is not rewritten"
	)
	check(not CS.migrateCardDesign({ Immersion = false }), "Corrupt immersion stays untouched")
	check(
		not CS.migrateCardDesign({ Immersion = { BankCard = 7 } }),
		"Corrupt card stays untouched"
	)
	check(#R.Questions == 10, "Ten questions")
	for wrong = 0, 3 do
		local exam = { phase = "Theory", question = 1, errors = 0 }
		for i, q in R.Questions do
			check(
				type(q.Scene) == "number" and q.Scene == i and #q.Choices == 3,
				"Illustration and choices match"
			)
			check(not R.theoryAnswer(exam, i + 1, q.Answer), "Reject wrong stage")
			check(
				R.theoryAnswer(exam, i, if i <= wrong then q.Answer % 3 + 1 else q.Answer),
				"Accept one server-checked answer"
			)
			check(not R.theoryAnswer(exam, i, q.Answer), "Reject repeated answer")
			check(R.theoryNext(exam), "Feedback advances once")
		end
		check(
			exam.phase == (if wrong <= 2 then "PracticeReady" else "TheoryFailed"),
			"Error threshold"
		)
	end
	return { Passed = passed, Storage = "No DataStore" }
end
