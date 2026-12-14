--!strict
-- Isolated memory profiles and owned fixture instances. Never opens a DataStore.
return function(serverRoot: any): any
	local Server = serverRoot or game.ServerScriptService.Server
	local CS = require(Server.data.CivicSchema)
	local Schema = require(Server.data.ProfileSchema)
	local Store = require(Server.data.ProfileStore)
	local Memory = require(Server.data.MemoryAdapter)
	local Civic = require(Server.game.CivicService)
	local passed = 0
	local function check(ok: boolean, message: string)
		assert(ok, message)
		passed += 1
	end
	for _, value in { "Артём", "Ёж", "Ivan", "Волжский" } do
		check(CS.name(value), "Valid RP word")
	end
	for _, value in
		{
			"А",
			"123",
			"Иван123",
			"John Doe",
			"Иван-Иван",
			"Имя_",
			"aaaaaaaaaaaaaaaaa",
			utf8.char(0x1f600),
			string.char(255),
		}
	do
		check(not CS.name(value), "Reject invalid RP word")
	end
	check(CS.birth({ Day = 29, Month = 2, Year = 2000 }), "Leap date")
	check(not CS.birth({ Day = 29, Month = 2, Year = 2001 }), "Reject non-leap date")
	check(not CS.birth({ Day = 31, Month = 4, Year = 2000 }), "Reject nonexistent date")
	check(not CS.birth({ Day = 1, Month = 1, Year = 2026 }), "Only fictional preset years")
	local old = Schema.new()
	old.Immersion = nil
	old.Civic.Passport = true
	old.Civic.Bank = true
	old.Civic.Phone = true
	old.Balance = 23456
	old.Owned.volna = true
	local migrated = Schema.migrate(old)
	check(migrated.Immersion.ArrivalSeen, "Legacy arrival does not replay")
	check(
		migrated.Civic.Passport and migrated.Immersion.Passport == nil,
		"Legacy passport asks for name without losing completion"
	)
	check(
		migrated.Immersion.PhoneModel == "Onsong"
			and migrated.Balance == 23456
			and migrated.Owned.volna,
		"Legacy phone/money/car preserved"
	)
	check(
		Civic.signature({
			{ 0, 0.1 },
			{ 0.1, 0.2 },
			{ 0.2, 0.4 },
			{ 0.3, 0.2 },
			{ 0.5, 0.6 },
			{
				0.8,
				0.2,
			},
		}),
		"Valid signature shape"
	)
	check(not Civic.signature({}), "Reject empty signature")
	check(
		not Civic.signature({ { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 } }),
		"Reject tap spam"
	)
	check(not Civic.signature({
		{ 0, 0 },
		{ 0.1, 0.2 },
		{ 0.2, 0.3 },
		{ 0.3, 0.4 },
		{ 0.5, 0.6 },
		{
			math.huge,
			0,
		},
	}), "Reject non-finite ink")
	check(not Civic.signature({
		[1] = { 0, 0 },
		[2] = { 0.1, 0.2 },
		[3] = { 0.2, 0.3 },
		[4] = { 0.3, 0.4 },
		[5] = { 0.5, 0.6 },
		[6] = { 0.9, 1 },
		bad = { 0, 0 },
	}), "Reject keyed ink")
	local sparse: any =
		{ { 0, 0 }, { 0.1, 0.2 }, { 0.2, 0.3 }, { 0.3, 0.4 }, { 0.5, 0.6 }, { 0.9, 1 } }
	sparse[3] = nil
	local sparseOk, sparseResult = pcall(Civic.signature, sparse)
	check(sparseOk and not sparseResult, "Sparse untrusted ink is rejected without throwing")
	local adapter = Memory.new()
	local profiles = Store.new(adapter)
	local userId = 90222
	check(profiles:open(userId), "Open memory profile")
	local fixture = Instance.new("Folder")
	fixture.Name = "Phase2CivicFixture"
	fixture.Parent = game.ServerStorage
	local character = Instance.new("Model")
	character.Name = "FixtureResident"
	character.Parent = fixture
	local r = Instance.new("Part")
	r.Name = "HumanoidRootPart"
	r.Anchored = true
	r.Position = Vector3.new(10000, 3, 10000)
	r.Parent = character
	character.PrimaryPart = r
	local h = Instance.new("Humanoid")
	h.Parent = character
	local added = Instance.new("BindableEvent")
	added.Parent = fixture
	local appearance = Instance.new("BindableEvent")
	appearance.Parent = fixture
	local attributes = {}
	local player: any = {
		UserId = userId,
		Name = "Fixture",
		DisplayName = "Fixture",
		Character = character,
		CharacterAdded = added.Event,
		CharacterAppearanceLoaded = appearance.Event,
		Parent = fixture,
		SetAttribute = function(_, key, value)
			attributes[key] = value
		end,
	}
	local operator = Instance.new("ProximityPrompt")
	operator.Parent = r
	local atm = Instance.new("ProximityPrompt")
	atm.Parent = r
	local session: any = {}
	local sessions = { [player] = session }
	local pos = Vector3.new(10000, 1, 10000)
	local scene = {
		Platform = pos,
		Exit = pos,
		Photo = pos,
		Operator = pos,
		ATM = pos,
		Board = { Text = "" },
		OperatorPrompt = operator,
		ATMPrompt = atm,
	}
	local api = Civic.new({
		profiles = profiles,
		city = { locations = { Passport = pos, Bank = pos, PhoneShop = pos } },
		sessions = sessions,
		scene = scene,
		publish = function() end,
		handle = function() end,
		filterName = function(first, last)
			if first == "Blocked" then
				return nil, "Rejected"
			end
			return first .. " " .. last, nil
		end,
	})
	api.added(player, session)
	check(session.arrivalActive == true, "New profile gets arrival")
	added:Fire(character)
	task.wait()
	api.handle(player, session, "CivicFinishArrival", nil)
	check(
		profiles:get(userId).Immersion.ArrivalSeen and not session.arrivalActive,
		"Skip/end persists"
	)
	check(h.WalkSpeed == 16, "Duplicate character notification cannot save frozen walking speed")
	r.Position = pos + Vector3.new(4, 3, 0)
	api.handle(player, session, "CivicFinishArrival", nil)
	check(
		(r.Position - (pos + Vector3.new(4, 3, 0))).Magnitude < 0.01,
		"Replay cannot teleport player"
	)
	api.open(player, session, "Passport")
	local before = profiles:get(userId).Balance
	local payload = game.HttpService:JSONEncode({
		First = "Blocked",
		Last = "Resident",
		Birth = { Day = 12, Month = 6, Year = 2000 },
	})
	api.handle(player, session, "CivicPassportSubmit", payload)
	check(
		profiles:get(userId).Immersion.Passport == nil and session.passportDraft == nil,
		"Filter rejection creates no passport or draft"
	)
	session.nameNextTry = 0
	api.handle(
		player,
		session,
		"CivicPassportSubmit",
		game.HttpService:JSONEncode({
			First = "Артём",
			Last = "Волжский",
			Birth = { Day = 12, Month = 6, Year = 2000 },
		})
	)
	check(session.civicFlow.Stage == "PassportPhoto", "Valid filtered identity advances to camera")
	local photoToken = session.civicFlow.PhotoToken
	api.open(player, session, "Passport")
	check(
		session.civicFlow.Stage == "PassportPhoto" and session.civicFlow.PhotoToken == photoToken,
		"Reopening the nearby desk cannot discard the photo step"
	)
	api.handle(player, session, "CivicTakePhoto", "forged-token")
	check(profiles:get(userId).Immersion.Passport == nil, "Photo token is server-owned")
	local token = session.civicFlow.PhotoToken
	adapter.failAfter = 1
	local photoResult = api.handle(player, session, "CivicTakePhoto", token)
	local data = profiles:get(userId)
	check(
		data.Civic.Passport
			and data.Immersion.Passport.First == "Артём"
			and data.Immersion.Passport.Number == tostring(userId),
		"Passport survives unknown commit outcome once: " .. tostring(photoResult)
	)
	check(
		data.Balance == before and attributes.RPName == "Артём Волжский",
		"Identity saves without extra money or unfiltered name"
	)
	api.handle(player, session, "CivicTakePhoto", token)
	check(
		profiles:get(userId).Immersion.Passport.Number == data.Immersion.Passport.Number,
		"Passport replay preserves document"
	)
	api.open(player, session, "Bank")
	api.handle(player, session, "CivicBankSign", "[]")
	check(not profiles:get(userId).Civic.Bank, "Cannot skip bank stages")
	api.handle(player, session, "CivicBankTicket", nil)
	local ticket = session.civicFlow.Ticket
	check(session.civicFlow.Stage == "BankCalled", "A new ticket is called immediately")
	api.handle(player, session, "CivicBankTicket", nil)
	check(session.civicFlow.Ticket == ticket, "One queue ticket")
	session.civicFlow.QueuedAt = os.clock() - 3
	api.tick(player, session)
	check(
		session.civicFlow.Stage == "BankCalled" and scene.Board.Text:find(ticket, 1, true) ~= nil,
		"Server calls number on board"
	)
	r.Position = pos + Vector3.new(100, 3, 0)
	api.handle(player, session, "CivicBankOperator", nil)
	check(session.civicFlow.Stage == "BankCalled", "Operator requires server proximity")
	r.Position = pos + Vector3.new(0, 3, 0)
	api.handle(player, session, "CivicBankOperator", nil)
	api.handle(player, session, "CivicBankDesign", "99")
	check(session.civicFlow.Stage == "BankDesign", "Reject arbitrary card design")
	api.handle(player, session, "CivicBankDesign", "2")
	check(
		profiles:get(userId).Civic.Bank and profiles:get(userId).Immersion.BankCard.Design == 2,
		"Card issued after ticket, operator proximity and a valid design, without a gesture"
	)
	api.handle(player, session, "CivicBankDesign", "3")
	check(
		profiles:get(userId).Balance == before
			and profiles:get(userId).Immersion.BankCard.Design == 2,
		"Bank replay gives no money and cannot change the issued design"
	)
	api.handle(player, session, "CivicBuyPhone", "free-phone")
	check(not profiles:get(userId).Civic.Phone, "Reject unknown product")
	r.Position = pos + Vector3.new(100, 3, 0)
	api.handle(player, session, "CivicBuyPhone", "Onsong")
	check(not profiles:get(userId).Civic.Phone, "Purchase requires shop proximity")
	r.Position = pos + Vector3.new(0, 3, 0)
	adapter.failAfter = 1
	api.handle(player, session, "CivicBuyPhone", "Onsong")
	check(
		profiles:get(userId).Balance == before - 600
			and profiles:get(userId).Immersion.PhoneModel == "Onsong",
		"One canonical debit after lost response"
	)
	api.handle(player, session, "CivicBuyPhone", "YouPhone")
	check(profiles:get(userId).Balance == before - 600, "Repeated purchase cannot charge again")
	check(
		#profiles:get(userId).Immersion.History == 1
			and profiles:get(userId).Immersion.History[1].Amount == -600,
		"One history row for one debit"
	)
	check(Schema.valid(profiles:get(userId)), "Final record validates")
	api.cleanup(player, session)
	api.destroy()
	profiles:close(userId)
	fixture:Destroy()
	return { Passed = passed, Storage = "MemoryAdapter; filter fake in isolated rules test" }
end
