--!strict
local Factions = require(script.Parent.FactionService)

local Documents = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("civic")
		:WaitForChild("DocumentConstants")
)

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Players = game:GetService("Players")
local Http = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local CS = require(script.Parent.Parent.data.CivicSchema)
local Civic = require(script.Parent.CivicProgression)
local Appearance = require(game.ReplicatedStorage.Shared.civic.AvatarAppearance)
local Catalog = require(script.Parent.PhoneCatalog)
local CardDesigns = require(game.ReplicatedStorage.Shared.civic.BankDesigns)
local Phones = require(script.Parent.StarterPhoneRules)
local Service = {}
local accepted = {
	CivicFinishArrival = true,
	CivicPassportSubmit = true,
	CivicTakePhoto = true,
	CivicBankTicket = true,
	CivicBankOperator = true,
	CivicBankDesign = true,
	CivicBankSign = true,
	CivicBuyPhone = true,
	CivicBuyCase = true,
	CivicShowPassport = true,
	CivicAckNameOffer = true,
}
local function root(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end
local function folded(s: string): string
	local out = {}
	for _, cp in utf8.codes(s) do
		table.insert(
			out,
			utf8.char(
				if cp >= 1040 and cp <= 1071
					then cp + 32
					elseif cp == 1025 then 1105
					elseif cp >= 65 and cp <= 90 then cp + 32
					else cp
			)
		)
	end
	return table.concat(out)
end
local reserved = {
	["владимир путин"] = true,
	["vladimir putin"] = true,
	["илон маск"] = true,
	["elon musk"] = true,
	["дональд трамп"] = true,
	["donald trump"] = true,
}
function Service.filterName(first: any, last: any, userId: number): (string?, string?)
	if not CS.name(first) or not CS.name(last) then
		return nil, L10n.source("Text.53fa6be66d2e")
	end
	local full = first .. " " .. last
	if reserved[folded(full)] then
		return nil, L10n.source("Text.8b2867c78fb0")
	end
	local ok, filtered = pcall(function()
		return TextService:FilterStringAsync(full, userId, Enum.TextFilterContext.PublicChat)
			:GetNonChatStringForBroadcastAsync()
	end)
	if not ok then
		return nil, L10n.source("Text.b4f44c1877b0")
	end
	if filtered ~= full then
		return nil, L10n.source("Text.75501e9b0b72")
	end
	return filtered, nil
end
function Service.signature(value: any): boolean
	if type(value) ~= "table" or #value < 6 or #value > 80 then
		return false
	end
	local distance = 0
	local count = 0
	for i, p in value do
		count += 1
		if type(i) ~= "number" or i % 1 ~= 0 or i < 1 or i > #value then
			return false
		end
		if
			type(p) ~= "table"
			or type(p[1]) ~= "number"
			or type(p[2]) ~= "number"
			or p[1] ~= p[1]
			or p[2] ~= p[2]
			or p[1] < 0
			or p[1] > 1
			or p[2] < 0
			or p[2] > 1
		then
			return false
		end
	end
	if count ~= #value then
		return false
	end
	-- Check the whole array before reading neighbouring points; JSON keys are untrusted.
	for i = 2, #value do
		local a, b = value[i - 1], value[i]
		distance += (Vector2.new(b[1], b[2]) - Vector2.new(a[1], a[2])).Magnitude
	end
	return distance >= 0.2
end
function Service.new(deps: any): any
	local profiles, city, sessions, publish = deps.profiles, deps.city, deps.sessions, deps.publish
	if deps.scene or deps.filterName then
		assert(require(script.Parent.DevAccess).allowed(nil), "Test injection requires Studio TEST")
	end
	local scene = deps.scene
		or city.civicScene
		or require(script.Parent.Parent.world.CivicScenes).create(city)
	local filterName = deps.filterName or Service.filterName
	local portraits = Instance.new("Folder")
	portraits.Name = "CivicPortraits"
	portraits.Parent = game.ReplicatedStorage
	local function captureReplica(player: Player, appearance: any?)
		if not player.Character or not player.Character.Parent then
			return
		end
		local previous = portraits:FindFirstChild(tostring(player.UserId))
		if previous then
			previous:Destroy()
		end
		local h = player.Character:FindFirstChildOfClass("Humanoid")
		if not h then
			return
		end
		if appearance then
			local now = Appearance.capture(h)
			for key, value in appearance do
				if value ~= now[key] then
					return
				end
			end
		end
		local old = player.Character.Archivable
		player.Character.Archivable = true
		local model = player.Character:Clone()
		player.Character.Archivable = old
		if not model then
			return
		end
		for _, v in model:GetDescendants() do
			if
				v:IsA("BaseScript")
				or v:IsA("ModuleScript")
				or v:IsA("Animator")
				or v:IsA("BillboardGui")
			then
				v:Destroy()
			elseif v:IsA("BasePart") then
				v.Anchored, v.CanCollide, v.CanTouch, v.CanQuery = true, false, false, false
			end
		end
		model.Name = tostring(player.UserId)
		model:PivotTo(CFrame.identity)
		model.Parent = portraits
	end
	local documents = Instance.new("RemoteEvent")
	documents.Name, documents.Parent = "CivicDocument", game.ReplicatedStorage
	local api = {}
	local retailWorld = require(script.Parent.Parent.world.RetailWorld)
	if city.manual and workspace:FindFirstChild("Interiors") then
		for _, room in workspace.Interiors:GetChildren() do
			if room:IsA("Model") then
				retailWorld.room(room)
			end
		end
		retailWorld.lift(workspace.Interiors)
		retailWorld.kiosks(workspace.City)
	end
	local lifestyle = require(script.Parent.LifestyleService).new(profiles, sessions, publish)
	local function near(player: Player, pos: Vector3, radius: number): boolean
		local r = root(player)
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		return typeof(pos) == "Vector3"
			and r ~= nil
			and h ~= nil
			and h.Health > 0
			and not h.SeatPart
			and (r.Position - pos).Magnitude <= radius
	end
	local function move(player: Player, position: Vector3)
		local r = root(player)
		if r and player.Character and position then
			r.AssemblyLinearVelocity = Vector3.zero
			local at = position + Vector3.new(0, 3, 0)
			local facing = if city.entryFor and position == scene.Platform
				then city.entryFor("Station", player) or at - Vector3.zAxis
				else (city.locations.Passport or at - Vector3.zAxis) + Vector3.new(0, 3, 0)
			facing = Vector3.new(facing.X, at.Y, facing.Z)
			if city.entryFor and position == scene.Platform then
				facing = at + (at - facing)
			end
			if (facing - at).Magnitude < 0.01 then
				facing = at + Vector3.new(0, 0, -1)
			end
			player.Character:PivotTo(CFrame.lookAt(at, facing))
		end
	end
	local function release(player: Player, session: any)
		local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if human and session.arrivalMovement then
			human.WalkSpeed, human.JumpPower, human.AutoRotate =
				session.arrivalMovement[1], session.arrivalMovement[2], session.arrivalMovement[3]
			human.JumpHeight = session.arrivalMovement[4] or 7.2
		end
		session.arrivalMovement = nil
	end
	local function publicName(player: Player, session: any)
		local data = profiles:get(player.UserId)
		local passport = data and data.Immersion and data.Immersion.Passport
		if not passport then
			return
		end
		local safe = filterName(passport.First, passport.Last, player.UserId)
		if player.Parent and sessions[player] == session then
			captureReplica(player, passport.Appearance)
			session.publicName = safe
			player:SetAttribute("RPName", safe)
			publish(player)
		end
	end
	function api.added(player: Player, session: any)
		profiles:apply(player.UserId, "civic:details:v1", function(data)
			CS.migrate(data)
			if data.Civic.Bank and not data.Immersion.BankCard then
				data.Immersion.BankCard = {
					Id = L10n.source("Text.23ec82781663") .. tostring(player.UserId),
					Design = 1,
					Signed = true,
					Issued = 0,
				}
			end
			return true, "CivicMigrated"
		end)
		profiles:apply(player.UserId, "civic:card-art:v2", function(data)
			CS.migrateCardDesign(data)
			return true, "CardArtMigrated"
		end)
		profiles:apply(player.UserId, "civic:starter-phone:revoke:v1", function(candidate)
			Phones.revokeFree(candidate)
			return true, "PhoneMigrated"
		end)
		local data = profiles:get(player.UserId)
		if not data then
			return
		end
		session.arrivalActive = scene.Platform ~= nil and not data.Immersion.ArrivalSeen
		local function character(char: Model)
			local human = char:WaitForChild("Humanoid", 15) :: Humanoid?
			local r = char:WaitForChild("HumanoidRootPart", 15)
			if not human or not r or sessions[player] ~= session then
				return
			end
			if session.arrivalActive and session.arrivalFrozenHuman ~= human then
				session.arrivalFrozenHuman = human
				session.arrivalMovement =
					{ human.WalkSpeed, human.JumpPower, human.AutoRotate, human.JumpHeight }
				human.WalkSpeed, human.JumpPower, human.AutoRotate, human.JumpHeight =
					0, 0, false, 0
				move(player, scene.Platform)
			end
		end
		session.civicCharacter = player.CharacterAdded:Connect(character)
		if player.CharacterAppearanceLoaded then
			session.civicAppearance = player.CharacterAppearanceLoaded:Connect(function()
				local saved = profiles:get(player.UserId)
				if saved and saved.Immersion.Passport then
					captureReplica(player, saved.Immersion.Passport.Appearance)
				end
			end)
		end
		if player.Character then
			task.spawn(character, player.Character)
		end
		task.spawn(publicName, player, session)
	end
	local function passportApproach(player: Player): Vector3?
		local r = root(player)
		if not r then
			return nil
		end
		if player:GetAttribute("InteriorId") == "Station" then
			return nil
		end
		return if city.entryFor then city.entryFor("Station", player) else nil
	end
	function api.snapshot(player: Player, session: any, data: any): any
		local i = data.Immersion
		local document = if i.Passport then table.clone(i.Passport) else nil
		if document then
			document.FullName = session.publicName
			document.First, document.Last = nil, nil -- Only this session's freshly filtered name is exposed.
		end
		local flow = session.civicFlow
		return {
			CivicFlow = {
				ArrivalSeen = i.ArrivalSeen,
				ArrivalActive = session.arrivalActive == true,
				Platform = scene.Platform,
				PhotoSpot = scene.Photo,
				PassportEntry = if city.entryFor then city.entryFor("Station", player) else nil,
				BankEntry = if city.entryFor then city.entryFor("Bank", player) else nil,
				BankDesk = city.locations.Bank,
				Passport = document,
				NeedsPassportName = data.Civic.Passport and i.Passport == nil,
				OfferPassportName = data.Civic.Passport
					and i.Passport == nil
					and not i.PassportOfferSeen,
				Stage = flow and flow.Stage,
				Ticket = flow and flow.Ticket,
				BankOperator = scene.Operator,
				BankCard = i.BankCard,
				PhoneModel = i.PhoneModel,
				OwnedPhones = i.OwnedPhones or {},
				PhoneCase = i.PhoneCase,
				OwnedPhoneCases = i.OwnedPhoneCases or {},
				CasePrices = Phones.casePrices,
				Phones = Catalog,
				History = i.History,
				PassportApproach = passportApproach(player),
				PhotoToken = flow and flow.PhotoToken,
				Error = session.civicError,
			},
		}
	end
	function api.open(player: Player, session: any, name: string)
		local data = profiles:get(player.UserId)
		if not data then
			return
		end
		if name == "Passport" then
			local draft = session.passportDraft
			if data.Immersion.Passport then
				session.civicFlow = { Stage = "PassportReady" }
			elseif
				not (
					session.civicFlow
					and session.civicFlow.Stage == "PassportPhoto"
					and draft
					and draft.Expires >= os.clock()
				)
			then
				session.civicFlow = { Stage = "PassportForm" }
			end
		elseif name == "Bank" then
			if data.Immersion.BankCard then
				session.civicFlow = { Stage = "BankReady" }
			elseif data.Civic.Passport then
				session.civicFlow = { Stage = "BankDesign" }
			else
				session.civicFlow = { Stage = "BankStart" }
			end
		elseif name == "PhoneShop" then
			session.civicFlow = { Stage = "PhoneShop" }
		elseif name == "ATM" then
			session.civicFlow = { Stage = "ATM" }
		end
		session.civicError = nil
	end
	local function errorMessage(session: any, message: string): string
		session.civicError = message
		return message
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if
			not accepted[action]
			and action ~= "IssuePassport"
			and action ~= "OpenBankAccount"
			and action ~= "BuyPhone"
		then
			return nil
		end
		local data = profiles:get(player.UserId)
		if not data then
			return "ProfileBusy"
		end
		CS.migrate(data)
		session.civicError = nil
		if action == "CivicFinishArrival" then
			if data.Immersion.ArrivalSeen and not session.arrivalActive then
				return "ArrivalSeen"
			end
			local ok, reason = profiles:apply(player.UserId, "civic:arrival:v1", function(candidate)
				candidate.Immersion.ArrivalSeen = true
				return true, "ArrivalSeen"
			end)
			if ok then
				session.arrivalActive = false
				session.arrivalConfirmed = true
				release(player, session)
				move(player, scene.Platform)
			end
			return if ok then L10n.source("Text.5315e6e63017") else reason
		end
		if action == "CivicAckNameOffer" then
			local _, reason = profiles:apply(
				player.UserId,
				"civic:passport-offer:v1",
				function(candidate)
					candidate.Immersion.PassportOfferSeen = true
					return true, "PassportOfferSeen"
				end
			)
			return reason
		end
		if session.arrivalActive then
			return L10n.source("Text.a7002110d8bb")
		end
		if action == "IssuePassport" or action == "OpenBankAccount" or action == "BuyPhone" then
			return L10n.source("Text.7ad231278208")
		end
		if action == "CivicPassportSubmit" then
			if not near(player, city.locations.Passport, 14) then
				return "TooFar"
			end
			if data.Immersion.Passport then
				return L10n.source("Text.0c76dd5f663b")
			end
			local ok, value = pcall(function()
				return Http:JSONDecode(payload)
			end)
			if not ok or type(value) ~= "table" or not CS.birth(value.Birth) then
				return errorMessage(session, L10n.source("Text.b7f018d106c1"))
			end
			if os.clock() < (session.nameNextTry or 0) then
				return errorMessage(session, L10n.source("Text.65323cec0d74"))
			end
			session.nameNextTry = os.clock() + 3
			local safe, message = filterName(value.First, value.Last, player.UserId)
			if not safe then
				return errorMessage(session, message or L10n.source("Text.ce66c734b3e8"))
			end
			if not near(player, city.locations.Passport, 14) or sessions[player] ~= session then
				return L10n.source("Text.b8e6f270776d")
			end
			session.passportDraft = {
				First = value.First,
				Last = value.Last,
				Birth = value.Birth,
				Safe = safe,
				Expires = os.clock() + 120,
			}
			session.civicFlow = { Stage = "PassportPhoto", PhotoToken = Http:GenerateGUID(false) }
			move(player, scene.Photo)
			-- The photo window already explains this step; a toast would pop up after the card.
			return "PassportPhotoStage"
		elseif action == "CivicTakePhoto" then
			local draft = session.passportDraft
			local flow = session.civicFlow
			if
				not draft
				or draft.Expires < os.clock()
				or not flow
				or flow.PhotoToken ~= payload
				or not near(player, scene.Photo, 10)
			then
				return L10n.source("Text.34674834b082")
			end
			local human = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if not human then
				return L10n.source("Text.c056c0ff97a5")
			end
			if flow.ClerkReview then
				return L10n.source("Faction.Review")
			end
			flow.ClerkReview = true
			local clerk = Factions.reviewDocument(player, "Passport")
			flow.ClerkReview = false
			if
				sessions[player] ~= session
				or session.civicFlow ~= flow
				or session.passportDraft ~= draft
				or draft.Expires < os.clock()
				or not near(player, scene.Photo, 10)
				or not human.Parent
			then
				return L10n.source("Text.34674834b082")
			end
			local image = Appearance.capture(human)
			local issued = os.time()
			local ok, reason = profiles:apply(
				player.UserId,
				"civic:passport:v1",
				function(candidate)
					if candidate.Immersion.Passport then
						return false, L10n.source("Text.0c76dd5f663b")
					end
					candidate.Immersion.Passport = {
						First = draft.First,
						Last = draft.Last,
						Birth = draft.Birth,
						Series = Documents.PassportSeries,
						Number = tostring(math.abs(player.UserId)),
						OwnerUserId = player.UserId,
						Issued = issued,
						Appearance = image,
					}
					candidate.Civic.Passport = true
					Civic.event(candidate, "Passport")
					return true, "PassportCreated"
				end
			)
			if ok then
				captureReplica(player)
				session.publicName = draft.Safe
				player:SetAttribute("RPName", draft.Safe)
				session.passportDraft = nil
				session.civicFlow = { Stage = "PassportReady" }
				if reason ~= "Replayed" then
					Factions.completedDocument(clerk, player, "Passport")
				end
			end
			return if ok then L10n.source("Text.ac484385c193") else reason
		elseif action == "CivicBankTicket" or action == "CivicBankOperator" then
			if
				not near(player, city.locations.Bank, 12) and not near(player, scene.Operator, 12)
			then
				return "TooFar"
			end
			if not data.Civic.Passport then
				return L10n.source("Text.36edc6493841")
			end
			api.open(player, session, "Bank")
			return L10n.source("Text.185c57669ae8")
		elseif action == "CivicBankDesign" then
			local flow = session.civicFlow
			local design = tonumber(payload)
			if
				not flow
				or (flow.Stage ~= "BankDesign" and flow.Stage ~= "BankSign")
				or (not near(player, scene.Operator, 12) and not near(
					player,
					city.locations.Bank,
					12
				))
				or not design
				or design % 1 ~= 0
				or design < 1
				or design > CardDesigns.Count
			then
				return L10n.source("Text.7706c7e63980")
			end
			flow.Design = design
		elseif action == "CivicBankSign" then
			return L10n.source("Text.f90b62ca36b1")
		end
		if action == "CivicBankDesign" then
			local flow = session.civicFlow
			local issued = os.time()
			local design = flow.Design
			local saved, reason = profiles:apply(
				player.UserId,
				"civic:bank-card:v1",
				function(candidate)
					if candidate.Immersion.BankCard then
						return false, L10n.source("Text.23d1050ea649")
					end
					if not candidate.Civic.Passport then
						return false, L10n.source("Text.5e3c74c88729")
					end
					candidate.Civic.Bank = true
					candidate.Immersion.BankCard = {
						Id = L10n.source("Text.23ec82781663") .. tostring(player.UserId),
						Design = design,
						DesignVersion = CardDesigns.Version,
						Signed = true,
						Issued = issued,
					}
					Civic.event(candidate, "Bank")
					return true, "CardCreated"
				end
			)
			if saved then
				session.civicFlow = { Stage = "BankReady" }
				scene.Board.Text = L10n.source("Text.6a79cc9b86e9")
			end
			-- The "card is ready" window already says this; skip the duplicate toast.
			return if saved then "BankCardReady" else reason
		elseif action == "CivicBuyPhone" or action == "CivicBuyCase" then
			if not near(player, city.locations.PhoneShop, 14) then
				return "TooFar"
			end
			local choice
			for _, item in Catalog do
				if item.Id == payload then
					choice = item
					break
				end
			end
			if
				not choice
				and (
					action ~= "CivicBuyCase"
					or type(payload) ~= "string"
					or not Phones.casePrices[payload]
				)
			then
				return L10n.source("Text.a421d3c7c6fb")
			end
			local ok, reason = profiles:apply(player.UserId, nil, function(candidate)
				if action == "CivicBuyCase" then
					return Phones.chooseCase(candidate, payload)
				end
				return Phones.choose(candidate, choice.Id, choice.Price)
			end)
			if reason == "NotEnoughMoney" then
				return errorMessage(session, L10n.source("Text.fc6444ac77b9"))
			end
			if reason == "AlreadySelected" then
				return L10n.source("Text.ffee1434a6b6")
			end
			if reason == "NeedPassport" then
				return errorMessage(session, L10n.source("Text.36edc6493841"))
			end
			return if ok then L10n.source("Text.2f864776703b") else reason
		elseif action == "CivicShowPassport" then
			local passport = data.Immersion.Passport
			if not passport or not session.publicName then
				return L10n.source("Text.1a7bd8a767a2")
			end
			if os.clock() < (session.showPassportAt or 0) then
				return L10n.source("Text.076e0af8fb6f")
			end
			local r = root(player)
			local target: Player? = nil
			local distance = 12
			if not r then
				return L10n.source("Text.55ac383eb68b")
			end
			for _, other in Players:GetPlayers() do
				if other ~= player then
					local o = root(other)
					if o and (o.Position - r.Position).Magnitude < distance then
						distance = (o.Position - r.Position).Magnitude
						target = other
					end
				end
			end
			if not target then
				return L10n.source("Text.3621347f69ab")
			end
			session.showPassportAt = os.clock() + 5
			local shown = table.clone(passport)
			shown.First, shown.Last = nil, nil
			shown.FullName = session.publicName
			documents:FireClient(target, shown)
			local Daily = require(script.Parent.DailyQuestRules)
			local day = Daily.day(os.time())
			if
				not data.DailyQuests
				or data.DailyQuests.Day < day
				or data.DailyQuests.Progress.Social == 0
			then
				profiles:apply(player.UserId, "daily:show:" .. day, function(candidate)
					Daily.event(
						candidate,
						"PassportShown",
						day,
						player.UserId,
						(target :: Player).UserId
					)
					return true, "PassportShown"
				end)
			end
			return L10n.source("Text.24530d7a3513")
		end
		return nil
	end
	function api.tick(player: Player, session: any)
		local data = profiles:get(player.UserId)
		lifestyle.sync(player, session, data)
		if data and not data.Civic.Passport and not session.arrivalActive then
			local approach = passportApproach(player)
			local key = tostring(approach)
			if session.approachKey ~= key then
				session.approachKey = key
				publish(player)
			end
		end
	end
	function api.cleanup(player: Player, session: any)
		lifestyle.cleanup(player)
		release(player, session)
		local replica = portraits:FindFirstChild(tostring(player.UserId))
		if replica then
			replica:Destroy()
		end
		if session.civicAppearance then
			session.civicAppearance:Disconnect()
		end
		if session.civicCharacter then
			session.civicCharacter:Disconnect()
		end
		session.passportDraft = nil
	end
	local operatorConnection = scene.OperatorPrompt.Triggered:Connect(function(player)
		local session = sessions[player]
		if session then
			deps.handle(player, "CivicBankOperator", nil)
			publish(player, nil, "Bank")
		end
	end)
	local atmConnection = scene.ATMPrompt.Triggered:Connect(function(player)
		local session = sessions[player]
		if session and near(player, scene.ATM, 12) then
			api.open(player, session, "ATM")
			publish(player, nil, "ATM")
		end
	end)
	function api.destroy()
		lifestyle.destroy()
		operatorConnection:Disconnect()
		atmConnection:Disconnect()
		portraits:Destroy()
		documents:Destroy()
	end
	return api
end
return Service
