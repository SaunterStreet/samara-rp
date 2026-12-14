--!strict
local WorkChoice = require(game:GetService("ReplicatedStorage").Shared.civic.WorkChoice)

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Server-owned on-foot occupations. Remote payloads identify a current step;
-- locations, answers, time, eligibility and all rewards remain private.
local HttpService = game:GetService("HttpService")
local Career = require(script.Parent.CareerRules)
local Gate = require(script.Parent.OperationGate)
local Civic = require(script.Parent.CivicProgression)
local Service = {}
local MAXIMUM_WORK_SECONDS = 900

local registry = {
	{
		Id = "construction",
		Name = L10n.source("Text.76528d25af5a"),
		Level = 2,
		Event = "ConstructionPaid",
	},
	{ Id = "postal", Name = L10n.source("Text.47cabe21c5a4"), Level = 4, Event = "PostalPaid" },
	{ Id = "mechanic", Name = L10n.source("Text.047ea51dd809"), Level = 5, Event = "MechanicPaid" },
}

local function position(value: any): Vector3?
	local result = if typeof(value) == "Vector3"
		then value
		elseif type(value) == "table" then value.Position
		else nil
	if typeof(result) ~= "Vector3" then
		return nil
	end
	for _, component in { result.X, result.Y, result.Z } do
		if component ~= component or math.abs(component) > 100000 then
			return nil
		end
	end
	return result
end

local function choicesFor(current: any, step: any): { string }
	return if current.hold
		then { L10n.source("Text.dd6ca4031771"), L10n.source("Text.3ffd2dd414b4") }
		else step[3]
end

local function actor(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local human = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not human or human.Health <= 0 then
		return nil, nil
	end
	return root, human
end

local function destroy(object: Instance?)
	if object then
		object:Destroy()
	end
end

local function prop(model: Model, name: string, size: Vector3, frame: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Color = name, size, frame, color
	part.Material, part.Massless = Enum.Material.SmoothPlastic, true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Parent = model
	return part
end

local function carry(player: Player, current: any, kind: string)
	destroy(current.carry)
	local root = actor(player)
	if not root or not player.Character then
		return
	end
	local model = Instance.new("Model")
	model.Name = "OccupationCarry_" .. kind
	local frame = root.CFrame * CFrame.new(0, -0.15, -1.35)
	local color = if kind == "postal"
		then Color3.fromRGB(59, 91, 135)
		elseif kind == "mechanic" then Color3.fromRGB(168, 179, 183)
		else Color3.fromRGB(168, 125, 76)
	local body = prop(model, "CarriedItem", Vector3.new(1.7, 0.7, 0.55), frame, color)
	local strap =
		prop(model, "Strap", Vector3.new(0.18, 0.78, 0.59), frame, Color3.fromRGB(218, 209, 183))
	for _, part in { body, strap } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = root, part, part
	end
	model.Parent, current.carry = player.Character, model
end

local function addAssembly(current: any, target: Vector3, step: number, parent: Instance?)
	if not parent then
		return
	end
	if not current.assembly then
		local model = Instance.new("Model")
		model.Name = "ConstructionSection_" .. current.id
		model.Parent, current.assembly = parent, model
	end
	local frame = CFrame.new(target + Vector3.new(0, 0.3, 0))
	local color = Color3.fromRGB(172, 132, 78)
	if step == 2 then
		local base = prop(current.assembly, "AlignedBase", Vector3.new(5, 0.3, 1.2), frame, color)
		base.Anchored = true
	elseif step == 3 then
		for _, x in { -2, 2 } do
			local post = prop(
				current.assembly,
				"Upright",
				Vector3.new(0.22, 3.8, 0.25),
				frame * CFrame.new(x, 1.9, 0),
				color
			)
			post.Anchored = true
		end
	elseif step == 4 then
		local brace = prop(
			current.assembly,
			"DiagonalBrace",
			Vector3.new(5.1, 0.2, 0.22),
			frame * CFrame.new(0, 1.9, 0) * CFrame.Angles(0, 0, math.rad(39)),
			color
		)
		brace.Anchored = true
	end
end

function Service.new(context: any): any
	local api = {}
	local city, profiles, near = context.city, context.profiles, context.near
	-- Optional trusted server dependency for deterministic isolated tests. It is
	-- never read from a Remote payload or a replicated player attribute.
	local clock = context.clock or os.clock
	local notify = context.notify or function(_player: Player, _message: string) end
	local function definition(kind: any): any
		for _, row in registry do
			if row.Id == kind then
				return row
			end
		end
		return nil
	end
	local function stations(kind: string): any
		local raw = city.occupations and city.occupations[kind]
		if type(raw) ~= "table" or not position(raw.Hub) then
			return nil
		end
		local keys = if kind == "construction"
			then { "Materials", "Assembly", "Inspection" }
			elseif kind == "postal" then { "Sorting", "Registry" }
			else { "Diagnostic", "Parts", "Repair" }
		local result: any = { Hub = position(raw.Hub) }
		for _, key in keys do
			result[key] = position(raw[key])
			if not result[key] then
				return nil
			end
		end
		if kind == "postal" then
			if type(raw.Entrances) ~= "table" or #raw.Entrances < 3 then
				return nil
			end
			result.Entrances = {}
			for i = 1, 3 do
				local point = position(raw.Entrances[i])
				if not point then
					return nil
				end
				for _, previous in result.Entrances do
					if (point - previous.Position).Magnitude < 8 then
						return nil
					end
				end
				table.insert(result.Entrances, {
					Position = point,
					Title = if type(raw.Entrances[i]) == "table"
						then raw.Entrances[i].Title or L10n.source("Text.fa969c728c73") .. " " .. i
						else L10n.source("Text.fa969c728c73") .. " " .. i,
				})
			end
		end
		return result
	end
	local function makeSteps(kind: string, plan: any, serial: number): { any }
		if kind == "construction" then
			local material = ({
				L10n.source("Text.9143eb5dcc80"),
				L10n.source("Text.34896f67adfa"),
				L10n.source("Text.1c8a52eac370"),
			})[serial % 3 + 1]
			return {
				{
					plan.Materials,
					string.format(L10n.source("Text.d369754068b4"), material),
					{
						L10n.source("Text.9143eb5dcc80"),
						L10n.source("Text.34896f67adfa"),
						L10n.source("Text.1c8a52eac370"),
					},
					material,
				},
				{
					plan.Assembly,
					L10n.source("Text.363f3dacc17f"),
					{
						L10n.source("Text.0994dd9af010"),
						L10n.source("Text.718256e951c2"),
						L10n.source("Text.0aae04569c9c"),
					},
					L10n.source("Text.0994dd9af010"),
				},
				{
					plan.Assembly,
					L10n.source("Text.680fef66e7ac"),
					{
						L10n.source("Text.b9ebbe5d3fdd"),
						L10n.source("Text.519756d769b0"),
						L10n.source("Text.f96842b55ce1"),
					},
					L10n.source("Text.b9ebbe5d3fdd"),
				},
				{
					plan.Assembly,
					L10n.source("Text.97be702ee5b2"),
					{
						L10n.source("Text.dd030119fd9a"),
						L10n.source("Text.e1a59470e632"),
						L10n.source("Text.b2e186cd1cb8"),
					},
					L10n.source("Text.dd030119fd9a"),
				},
				{
					plan.Inspection,
					L10n.source("Text.63a990188723"),
					{
						L10n.source("Text.6528282995c4"),
						L10n.source("Text.acc4d710dc7d"),
					},
					L10n.source("Text.6528282995c4"),
				},
			}
		elseif kind == "postal" then
			local sector = ({
				L10n.source("Text.22a1f4af02c4"),
				L10n.source("Text.5a9421821e33"),
				L10n.source("Text.21258761bb3f"),
			})[serial % 3 + 1]
			local steps = {
				{
					plan.Sorting,
					string.format(L10n.source("Text.d5703b549490"), sector),
					{
						L10n.source("Text.22a1f4af02c4"),
						L10n.source("Text.5a9421821e33"),
						L10n.source("Text.21258761bb3f"),
					},
					sector,
				},
			}
			for _, entrance in plan.Entrances do
				table.insert(steps, {
					entrance.Position,
					L10n.source("Text.8397d84ef716") .. entrance.Title,
					{ L10n.source("Text.c71fdc773064") },
					L10n.source("Text.c71fdc773064"),
				})
			end
			table.insert(steps, {
				plan.Registry,
				L10n.source("Text.e50a0740619d"),
				{ L10n.source("Text.75ad371ecd23") },
				L10n.source("Text.75ad371ecd23"),
			})
			return steps
		end
		local issues = {
			{
				L10n.source("Text.c209a475c7eb"),
				L10n.source("Text.9e267f870991"),
				L10n.source("Text.b112a1670cdc"),
			},
			{
				L10n.source("Text.374bd81fb412"),
				L10n.source("Text.8f6d79364323"),
				L10n.source("Text.fdd63166ce85"),
			},
			{
				L10n.source("Text.3d2c583628f6"),
				L10n.source("Text.d26014f340ef"),
				L10n.source("Text.cc75fe98c6c4"),
			},
		}
		local issue = issues[serial % #issues + 1]
		return {
			{
				plan.Diagnostic,
				L10n.source("Text.ad7979097a0a") .. issue[1],
				{
					L10n.source("Text.9e267f870991"),
					L10n.source("Text.8f6d79364323"),
					L10n.source("Text.d26014f340ef"),
				},
				issue[2],
			},
			{
				plan.Parts,
				string.format(L10n.source("Text.dcbb2352bc3f"), issue[2]),
				{
					L10n.source("Text.b112a1670cdc"),
					L10n.source("Text.fdd63166ce85"),
					L10n.source("Text.cc75fe98c6c4"),
				},
				issue[3],
			},
			{
				plan.Repair,
				L10n.source("Text.aac642a74444"),
				{ L10n.source("Text.aa3bce0ad669") },
				L10n.source("Text.aa3bce0ad669"),
			},
			{
				plan.Diagnostic,
				L10n.source("Text.c5cd16672d51"),
				{
					L10n.source("Text.6713b5282080"),
					L10n.source("Text.6d8afdf19f58"),
				},
				L10n.source("Text.6713b5282080"),
			},
		}
	end
	function api.cleanup(_player: Player, session: any)
		local occupation = session.occupation
		if occupation and occupation.task then
			destroy(occupation.task.carry)
			destroy(occupation.task.assembly)
		end
		destroy(session.occupationScene)
		session.occupation, session.occupationScene = nil, nil
	end
	function api.snapshot(session: any, data: any): any
		local rows = {}
		for _, row in registry do
			table.insert(rows, {
				Id = row.Id,
				Name = row.Name,
				Level = row.Level,
				Unlocked = data ~= nil and Career.level(data.Career.XP) >= row.Level,
				Available = stations(row.Id) ~= nil,
				PayText = Career.payText(
					if data then data.Career.XP else 0,
					row.Id,
					data and data.Career.Operations
				),
			})
		end
		local occupation = session.occupation
		local current = occupation and occupation.task
		local step = current and current.steps[current.index]
		return {
			Occupations = rows,
			Occupation = occupation and occupation.kind or nil,
			OccupationTask = if current and step
				then {
					Id = current.id,
					Kind = occupation.kind,
					Index = current.index,
					Count = #current.steps,
					Target = step[1],
					Title = if current.hold then L10n.source("Text.d3af46d7b591") else step[2],
					Choices = table.clone(choicesFor(current, step)),
					Progress = if current.hold then current.hold.verified / 4 else nil,
				}
				else nil,
		}
	end
	local function settle(
		player: Player,
		session: any,
		occupation: any,
		current: any,
		_data: any
	): string
		local seconds = current.finalizedSeconds
		assert(current.finalized and type(seconds) == "number", "Unverified occupation settlement")
		if not Gate.ready(current.economy, clock(), player.UserId) then
			return L10n.source("Text.38b0b01b2105")
		end
		current.paying = true
		local success, ok, reason = pcall(function()
			return profiles:apply(player.UserId, "occupation:" .. current.id, function(candidate)
				current.paid = Career.applyOperation(candidate, occupation.kind)
				Civic.event(candidate, definition(occupation.kind).Event)
				return true, "OccupationPaid"
			end)
		end)
		current.paying = false
		if not success then
			warn("[Occupation] profile operation failed: " .. tostring(ok))
			return "ProfileBusy"
		end
		if not ok then
			return reason
		end
		destroy(current.carry)
		session.occupationScene = current.assembly
		occupation.task = nil
		return L10n.source("Text.d6a591ab9ad4") .. current.paid .. L10n.source("Text.36e495138cb3")
	end
	function api.handle(player: Player, session: any, action: string, payload: any): string?
		if action ~= "JobStart" and action ~= "JobStep" and action ~= "JobEnd" then
			return nil
		end
		if action == "JobEnd" then
			api.cleanup(player, session)
			return L10n.source("Text.7464a3a6fe9b")
		end
		local root, human = actor(player)
		if not root or not human or human.SeatPart then
			return L10n.source("Text.c85d076e6d07")
		end
		local data = profiles:get(player.UserId)
		if not data then
			return "ProfileBusy"
		end
		if action == "JobStart" then
			local row = definition(payload)
			if not row then
				return "InvalidRequest"
			end
			if Career.level(data.Career.XP) < row.Level then
				return L10n.source("Text.6fb2a857c537")
					.. row.Name
					.. L10n.source("Text.d52115634622")
					.. " "
					.. row.Level
					.. "."
			end
			local plan = stations(row.Id)
			if not plan then
				return L10n.source("Text.a2603c091a09")
			end
			if not near(player, plan.Hub, 8) then
				return "TooFar"
			end
			if
				session.job
				or session.factoryJob
				or session.transportJob
				or session.taxiRequestId
				or session.transitRide
			then
				return L10n.source("Text.18cff9f103c2")
			end
			if
				session.occupation
				and (session.occupation.kind ~= row.Id or session.occupation.task)
			then
				return L10n.source("Text.3c6c5abbe5a7")
			end
			destroy(session.occupationScene)
			session.occupationScene = nil
			session.occupationSerial = (session.occupationSerial or 0) + 1
			local now = clock()
			session.occupation = {
				kind = row.Id,
				task = {
					id = HttpService:GenerateGUID(false),
					index = 1,
					steps = makeSteps(row.Id, plan, session.occupationSerial),
					lastTick = now,
					lastPosition = root.Position,
					character = player.Character,
					activeSeconds = 0,
					dwellSeconds = 0,
					paid = 0,
				},
			}
			session.occupation.task.economy = Gate.begin(row.Id, root.Position, now)
			return L10n.source("Text.4c3a7e559cc9")
		end
		if type(payload) ~= "string" or #payload > 320 then
			return "InvalidRequest"
		end
		local occupation = session.occupation
		local current = occupation and occupation.task
		if not current then
			return L10n.source("Text.23cc5a1b877a")
		end
		if current.paying then
			return "ProfileBusy"
		end
		local id, index, choice = string.match(payload, "^([^|]+)|(%d+)|([^|]+)$")
		if id ~= current.id or tonumber(index) ~= current.index then
			return "WrongOrder"
		end
		local step, now = current.steps[current.index], clock()
		choice = WorkChoice.resolve(
			choice,
			if current.hold then "Hold" else "Choose",
			choicesFor(current, step)
		)
		if not choice then
			return "InvalidRequest"
		end
		if current.character ~= player.Character then
			api.cleanup(player, session)
			return L10n.source("Text.d1822fa72375")
		end
		if not near(player, step[1], 8) then
			return "TooFar"
		end
		if current.finalized then
			if choice ~= step[4] then
				return "InvalidRequest"
			end
			return settle(player, session, occupation, current, data)
		end
		if occupation.kind == "mechanic" and current.index == 3 then
			if current.hold then
				if choice == L10n.source("Text.3ffd2dd414b4") then
					current.hold = nil
					return L10n.source("Text.152bf21634ba")
				end
				if choice ~= L10n.source("Text.dd6ca4031771") then
					return "InvalidRequest"
				end
				if
					current.hold.verified < 4
					or (root.Position - current.hold.anchor).Magnitude > 0.75
				then
					return L10n.source("Text.a9bf08cb86ee")
				end
				current.activeSeconds = math.min(MAXIMUM_WORK_SECONDS, current.activeSeconds + 4)
				current.hold = nil
			else
				if choice ~= L10n.source("Text.aa3bce0ad669") then
					return "InvalidRequest"
				end
				current.hold = { anchor = root.Position, verified = 0 }
				current.lastTick, current.lastPosition = now, root.Position
				return L10n.source("Text.11962993779a")
			end
		else
			if current.dwellSeconds < 2 then
				Gate.reject(current.economy, now, player.UserId, "inspection-too-fast")
				return L10n.source("Text.6c9161cd5793")
			end
			if choice ~= step[4] then
				return L10n.source("Text.dad9c333cbae")
			end
			-- The observed stationary inspection was already credited by tick.
			-- Confirmation never adds the same seconds a second time.
		end
		local hold = if occupation.kind == "mechanic" and current.index == 3 then 4 else 2
		-- The trip between the mail room and the street goes through the player's
		-- actual entrance. Never include the storage offset of the interior in
		-- its minimum travel time. The workstation and dwell checks above still
		-- use the real sorting table or registry.
		local first, last = current.index == 1, current.index == #current.steps
		local streetDoor = if occupation.kind == "postal"
				and (first or last)
				and city.entryFor
				and player:GetAttribute("InteriorId") == "PostOffice"
			then city.entryFor("PostOffice", player)
			else nil
		local arrival = if last and streetDoor then streetDoor else step[1]
		if not Gate.step(current.economy, arrival, now, hold, player.UserId) then
			return L10n.source("Text.d8062cd77575")
		end
		Gate.advance(current.economy, if first and streetDoor then streetDoor else step[1], now)
		if occupation.kind == "construction" then
			if current.index == 1 then
				carry(player, current, occupation.kind)
			elseif current.index >= 2 and current.index <= 4 then
				addAssembly(current, current.steps[2][1], current.index, city.occupationVisuals)
				if current.index == 2 then
					destroy(current.carry)
					current.carry = nil
				end
			end
		elseif
			(occupation.kind == "postal" and current.index == 1)
			or (occupation.kind == "mechanic" and current.index == 2)
		then
			carry(player, current, occupation.kind)
		end
		if current.index < #current.steps then
			current.index += 1
			current.lastTick, current.lastPosition, current.dwellSeconds = now, root.Position, 0
			return L10n.source("Text.88cccd4f29dd")
		end
		current.finalized = true
		current.finalizedSeconds = math.min(MAXIMUM_WORK_SECONDS, math.floor(current.activeSeconds))
		return settle(player, session, occupation, current, data)
	end
	function api.tick(player: Player, session: any, _dt: number)
		local occupation = session.occupation
		local current = occupation and occupation.task
		if not current or current.finalized then
			return
		end
		local root, human = actor(player)
		if not root or not human or current.character ~= player.Character then
			api.cleanup(player, session)
			notify(player, L10n.source("Text.21ba88c87fe1"))
			return
		end
		local now = clock()
		local elapsed = now - current.lastTick
		local delta = (root.Position - current.lastPosition).Magnitude
		local step = current.steps[current.index]
		if elapsed > 0 and elapsed <= 0.75 and not human.SeatPart then
			local speed = delta / elapsed
			local progress = (current.lastPosition - step[1]).Magnitude
				- (root.Position - step[1]).Magnitude
			if current.hold then
				if
					near(player, step[1], 8)
					and (root.Position - current.hold.anchor).Magnitude <= 0.75
					and human.MoveDirection.Magnitude < 0.1
				then
					local previous = math.floor(current.hold.verified)
					current.hold.verified = math.min(4, current.hold.verified + elapsed)
					if math.floor(current.hold.verified) ~= previous then
						notify(player)
					end
				else
					current.hold = nil
				end
			elseif
				speed >= 0.75
				and speed <= 25
				and root.AssemblyLinearVelocity.Magnitude <= 25
				and progress > 0.02
			then
				current.activeSeconds = math.min(
					MAXIMUM_WORK_SECONDS,
					current.activeSeconds + math.min(elapsed, delta / 4)
				)
			elseif
				(occupation.kind ~= "mechanic" or current.index ~= 3)
				and near(player, step[1], 8)
				and delta <= 0.08
				and root.AssemblyLinearVelocity.Magnitude < 1
				and human.MoveDirection.Magnitude < 0.1
			then
				-- Walking and stationary work are mutually exclusive samples. Each
				-- step has a finite inspection budget; later idle time is unpaid.
				local verified = math.min(elapsed, 2 - current.dwellSeconds)
				current.dwellSeconds += verified
				current.activeSeconds =
					math.min(MAXIMUM_WORK_SECONDS, current.activeSeconds + verified)
			end
		elseif current.hold then
			current.hold = nil
		end
		current.lastTick, current.lastPosition = now, root.Position
	end
	return api
end

return Service
