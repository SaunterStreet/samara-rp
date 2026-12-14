--!strict
local RS = game.ReplicatedStorage
local Catalog = require(RS.Shared.civic.LifestyleCatalog)
local Art = require(RS.Shared.civic.LifestyleArt)
local Text = require(RS.Shared.localization.Text)
local Rules = require(script.Parent.LifestyleRules)
local Http = game:GetService("HttpService")
local Service = {}
function Service.new(profiles: any, sessions: any, publish: any): any
	local remote = Instance.new("RemoteEvent")
	remote.Name, remote.Parent = "CityLifestyle", RS
	local sales: { [Player]: any } = {}
	local bound: { [Instance]: RBXScriptConnection } = {}
	local sync
	local function provide(player: Player, session: any, id: string)
		local tools = session.lifestyleTools
		if tools[id] and tools[id].Parent then
			return tools[id]
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		if not backpack then
			return nil
		end
		local t = Art.item(id)
		t:SetAttribute("LifestyleItem", id)
		t.Name = Text.source(Catalog.Items[id].key)
		t.Parent = backpack
		tools[id] = t
		t.Activated:Connect(function()
			if
				not player.Character
				or t.Parent ~= player.Character
				or sessions[player] ~= session
				or session.usingItem
			then
				return
			end
			if id == "Phone" then
				remote:FireClient(player, "Phone")
				return
			end
			if not Catalog.Items[id].food then
				return
			end
			session.usingItem = true
			local ok = profiles:apply(player.UserId, nil, function(data)
				if t.Parent ~= player.Character then
					return false, "WrongItem"
				end
				return Rules.consume(data, Catalog, id, session.hunger)
			end)
			if ok then
				local old = t.Grip
				local tween = game:GetService("TweenService"):Create(
					t,
					TweenInfo.new(0.25),
					{ Grip = old * CFrame.new(0, -0.35, 0.46) * CFrame.Angles(math.rad(-62), 0, 0) }
				)
				tween:Play()
				task.wait(0.48)
				if t.Parent then
					t.Grip = old
				end
			end
			session.usingItem = nil
			if ok then
				local fresh = profiles:get(player.UserId)
				session.hunger =
					Rules.hunger(fresh and fresh.Immersion and fresh.Immersion.Lifestyle)
				player:SetAttribute("Hunger", math.floor(session.hunger + 0.5))
			end
			if ok and sessions[player] == session then
				session.lifestyleKey = nil
				sync(player, session, profiles:get(player.UserId))
				publish(player)
			end
		end)
		return t
	end
	-- The work bag waits in the item bar. The order box goes into the hands when the
	-- order is taken and whenever the courier steps off the moped with it.
	local function holdBox(session: any, character: Model)
		local human = character:FindFirstChildOfClass("Humanoid")
		local box = session.lifestyleTools and session.lifestyleTools.OrderBox
		local orderId = session.order and session.order.id
		if box and box.Parent and human and not human.SeatPart then
			if session.lifestyleBoxFor ~= orderId or session.lifestyleSeated then
				human:EquipTool(box)
			end
			session.lifestyleBoxFor = orderId
		end
		session.lifestyleSeated = human ~= nil and human.SeatPart ~= nil
	end
	sync = function(player: Player, session: any, data: any)
		if not data or not data.Immersion then
			return
		end
		local character = player.Character
		if not character then
			return
		end
		local s = data.Immersion.Lifestyle
		local shift = session.transportWork and session.transportWork.kind
			or session.occupation and session.occupation.kind
			or (session.job and "Courier")
			or (session.taxiShift and "Taxi")
			or (session.factoryJob and "Factory")
			or ""
		local key = tostring(s and s.Active)
			.. ":"
			.. tostring(shift)
			.. ":"
			.. tostring(data.Civic.Phone)
			.. tostring(data.Immersion.PhoneCase)
			.. ":"
			.. tostring(session.order and session.order.id)
		local stock = s and s.Stock or {}
		for id in Rules.prices do
			if stock[id] then
				key ..= id .. stock[id]
			end
		end
		if session.lifestyleChar == character and session.lifestyleKey == key then
			holdBox(session, character)
			return
		end
		if
			not player:FindFirstChildOfClass("Backpack")
			or not character:FindFirstChild("UpperTorso")
		then
			return
		end
		session.lifestyleKey, session.lifestyleChar = key, character
		session.lifestyleTools = session.lifestyleTools or {}
		local allowed = table.clone(stock)
		if data.Civic.Phone then
			allowed.Phone = 1
		end
		if shift == "Courier" or shift == "CarCourier" then
			allowed.Bag = 1
			-- The order itself: a pizza box in the courier's hands until it is handed over.
			if session.order then
				allowed.OrderBox = 1
			end
		elseif shift == "postal" or shift == "Factory" then
			allowed.Folder = 1
		end
		for id, t in session.lifestyleTools do
			if not allowed[id] and not session.usingItem then
				if t.Parent then
					t:Destroy()
				end
				session.lifestyleTools[id] = nil
			end
		end
		for id in allowed do
			local t = provide(player, session, id)
			if id == "Phone" and t then
				local swatch = require(RS.Shared.civic.PhoneCases)[data.Immersion.PhoneCase]
				if swatch and t:FindFirstChild("PhoneBody") then
					t.PhoneBody.Color = Color3.fromHex(swatch)
				end
			end
		end
		holdBox(session, character)
		session.lifestyleShift = shift
		local look = s and s.Looks[tostring(s.Active)]
		if look then
			look = table.clone(look)
			if shift ~= "" then
				look.Head = "Original"
			end
		end
		Art.dress(character, look, shift ~= "")
	end
	local function valid(player: Player, visit: any): boolean
		local char = player.Character
		local r = char and char:FindFirstChild("HumanoidRootPart")
		local human = char and char:FindFirstChildOfClass("Humanoid")
		return r ~= nil
			and r:IsA("BasePart")
			and human ~= nil
			and human.Health > 0
			and not human.SeatPart
			and visit.anchor:IsDescendantOf(workspace)
			and (r.Position - visit.anchor.Position).Magnitude <= 13
			and (not visit.room or player:GetAttribute("InteriorId") == visit.room)
	end
	local function show(player: Player, v: any, status: string?)
		local d = profiles:get(player.UserId)
		if not d then
			return
		end
		local s = d.Immersion.Lifestyle
		v.token = Http:GenerateGUID(false)
		remote:FireClient(player, "Shop", {
			shop = v.kind,
			token = v.token,
			cash = d.Balance,
			prices = Rules.prices,
			garmentPrices = if v.kind == "Clothes" then Rules.garmentPrices else nil,
			owned = if v.kind == "Clothes" then Rules.owned(s) else nil,
			stock = if s then s.Stock else {},
			looks = if s then s.Looks else {},
			active = if s then s.Active else 0,
			status = status,
		})
	end
	local function bind(prompt: Instance)
		if not prompt:IsA("ProximityPrompt") or bound[prompt] then
			return
		end
		local anchor = prompt.Parent
		local kind = prompt:GetAttribute("PXShop")
		if
			not anchor
			or not anchor:IsA("BasePart")
			or (kind ~= "Clothes" and not Catalog.Stores[kind])
		then
			return
		end
		bound[prompt] = prompt.Triggered:Connect(function(player)
			local v = { anchor = anchor, kind = kind, room = prompt:GetAttribute("PXRoom") }
			if
				not sessions[player]
				or not valid(player, v)
				or (sales[player] and sales[player].busy)
			then
				return
			end
			sales[player] = v
			show(player, v)
		end)
	end
	local tags = game:GetService("CollectionService")
	for _, p in tags:GetTagged("PXShop") do
		bind(p)
	end
	local added = tags:GetInstanceAddedSignal("PXShop"):Connect(bind)
	local removed = tags:GetInstanceRemovedSignal("PXShop"):Connect(function(p)
		if bound[p] then
			bound[p]:Disconnect()
			bound[p] = nil
		end
	end)
	remote.OnServerEvent:Connect(function(player, action, token, a, b)
		local visit = sales[player]
		local session = sessions[player]
		if
			not visit
			or not session
			or token ~= visit.token
			or visit.busy
			or not valid(player, visit)
		then
			return
		end
		if action ~= "Buy" and action ~= "Save" then
			return
		end
		visit.busy = true
		-- Keep the current intent and serialize processing even for a quick second purchase.
		local pause = (visit.ready or 0) - os.clock()
		if pause > 0 then
			task.wait(pause)
		end
		visit.ready = os.clock() + 0.3
		local ok, reason = profiles:apply(player.UserId, "retail:" .. token, function(d)
			if not valid(player, visit) or sessions[player] ~= session then
				return false, "TooFar"
			end
			if visit.kind == "Clothes" and action == "Save" then
				return Rules.save(d, Catalog, a, b)
			end
			if action == "Buy" and type(a) == "string" then
				return Rules.buy(d, Catalog, visit.kind, a)
			end
			return false, "Invalid"
		end)
		visit.busy = nil
		if sales[player] ~= visit then
			return
		end
		if ok then
			session.lifestyleKey = nil
			sync(player, session, profiles:get(player.UserId))
			publish(player)
			if action == "Buy" then
				local tool = session.lifestyleTools[a]
				local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if h and tool then
					h:EquipTool(tool)
				end
			end
		end
		show(player, visit, if ok then (if action == "Buy" then "Bought" else "Saved") else reason)
	end)
	-- Hunger drains every few seconds in memory; at zero the player walks slower until
	-- they eat. Food is bought at the Dudo Pizza counter, cafés and the grocery.
	local SLOW, NORMAL = 12, 16
	local hungerLoop = task.spawn(function()
		while true do
			task.wait(5)
			for player, session in sessions do
				if
					typeof(player) ~= "Instance"
					or not player:IsA("Player")
					or not player.Parent
				then
					continue
				end
				if session.hunger == nil then
					local data = profiles:get(player.UserId)
					if not data or not data.Immersion then
						continue
					end
					session.hunger = Rules.hunger(data.Immersion.Lifestyle)
				end
				session.hunger = math.max(0, session.hunger - 5 / Rules.HungerSeconds)
				local shown = math.floor(session.hunger + 0.5)
				if player:GetAttribute("Hunger") ~= shown then
					player:SetAttribute("Hunger", shown)
				end
				local human = player.Character
					and player.Character:FindFirstChildOfClass("Humanoid")
				if human then
					local slowed = human:GetAttribute("HungerSlowed") == true
					if session.hunger <= 0 and not slowed and human.WalkSpeed == NORMAL then
						human.WalkSpeed = SLOW
						human:SetAttribute("HungerSlowed", true)
					elseif session.hunger > 0 and slowed then
						if human.WalkSpeed == SLOW then
							human.WalkSpeed = NORMAL
						end
						human:SetAttribute("HungerSlowed", nil)
					end
				end
			end
		end
	end)
	return {
		sync = sync,
		cleanup = function(p: Player)
			sales[p] = nil
		end,
		destroy = function()
			task.cancel(hungerLoop)
			added:Disconnect()
			removed:Disconnect()
			for _, c in bound do
				c:Disconnect()
			end
			remote:Destroy()
		end,
	}
end
return Service
