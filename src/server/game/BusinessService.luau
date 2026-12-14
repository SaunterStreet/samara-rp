--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local Text = require(Replicated.Shared.localization.Text)
local R = require(script.Parent.BusinessRules)
local Ledger = require(script.Parent.BusinessLedger)
local Service = {}
local attachFair: ((string, BasePart, TextLabel, () -> boolean) -> ())?
function Service.bindFairCounter(
	id: string,
	part: BasePart,
	title: TextLabel,
	active: () -> boolean
)
	if attachFair then
		attachFair(id, part, title, active)
	end
end

local function atCounter(p: Player, part: BasePart): boolean
	local c = p.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local human = c and c:FindFirstChildOfClass("Humanoid")
	return root ~= nil
		and root:IsA("BasePart")
		and human ~= nil
		and human.Health > 0
		and human.SeatPart == nil
		and (root.Position - part.Position).Magnitude <= 11
end

local function filtered(p: Player, input: any): string?
	if type(input) ~= "string" or #input > 128 or input:find("%c") then
		return nil
	end
	local n = utf8.len(input)
	if not n or n < 1 or n > 32 or not input:find("%S") then
		return nil
	end
	local ok, safe = pcall(function()
		return TextService:FilterStringAsync(input, p.UserId, Enum.TextFilterContext.PublicChat)
			:GetNonChatStringForBroadcastAsync()
	end)
	return if ok
			and type(safe) == "string"
			and #safe <= 160
			and safe:find("[^%s#]")
		then safe
		else nil
end

function Service.start(_city: any, profiles: any, adapter: any, publish: (Player) -> ())
	local ledger = Ledger.new(adapter, R)
	local request = Instance.new("RemoteFunction")
	request.Name = "BusinessRequest"
	local open = Instance.new("RemoteEvent")
	open.Name, open.Parent = "BusinessOpen", Replicated
	local counters: { [string]: BasePart } = {}
	local signs: { [string]: TextLabel } = {}
	local booths: { [string]: any } = {}
	local function near(p: Player, id: string, trade: boolean): boolean
		local booth = booths[id]
		return atCounter(p, counters[id])
			or (trade and booth ~= nil and booth.active() and atCounter(p, booth.part))
	end
	local function dress(id: string, s: any)
		local booth = booths[id]
		if not booth then
			return
		end
		local occupied = R.occupied(s, os.time())
		booth.part:SetAttribute("FairProduct", if occupied then s.Product else nil)
		booth.part:SetAttribute("FairStock", if occupied then s.Stock[s.Product] or 0 else 0)
		booth.title:SetAttribute("LocalizationVerbatim", occupied and s.Title ~= "")
		booth.title.Text = if occupied and s.Title ~= ""
			then s.Title
			elseif occupied then Text.source("Business.Site" .. id)
			else Text.source("Fair.Vacant")
		booth.prompt.Enabled = occupied
	end
	local cache: { [string]: any } = {}
	local leases: { [number]: any } = {}
	local tills: { [number]: any } = {}
	local busy: { [Player]: boolean } = {}
	local throttle: { [Player]: any } = {}
	local city = workspace:FindFirstChild("City")
	local group = city and city:FindFirstChild("BusinessKiosks")
	local function site(id: string, fresh: boolean): any
		local old = cache[id]
		if not fresh and old and os.clock() < old.untilAt then
			return old.data
		end
		local s = ledger:site(id)
		ledger:clearSlot(s)
		cache[id] = { data = s, untilAt = os.clock() + 12 }
		dress(id, s)
		local label = signs[id]
		if label then
			local named = R.occupied(s, os.time()) and s.Title ~= ""
			label:SetAttribute("LocalizationVerbatim", named)
			label.Text = if named then s.Title else Text.source("Business.Shop")
		end
		return s
	end
	local function online(uid: number, fresh: boolean): boolean
		if uid == 0 then
			return false
		end
		if Players:GetPlayerByUserId(uid) and profiles:get(uid) then
			return true
		end
		local l = leases[uid]
		if not fresh and l and os.clock() < l.expires then
			return l.online
		end
		local raw
		if fresh then
			-- Cancel the transform after reading the latest lease. This never modifies a foreign profile.
			adapter:update("Player_" .. uid, function(data)
				raw = data
				return nil
			end)
		else
			raw = adapter:get("Player_" .. uid)
		end
		local value = raw ~= nil and raw.Lease ~= nil and raw.Lease.Expires > os.time()
		leases[uid] = { expires = os.clock() + 10, online = value }
		return value
	end
	local products: any = {}
	for sku, def in R.products do
		local low, high = R.bounds(sku)
		products[sku] = { Base = def.base, Cost = def.cost, Low = low, High = high }
	end
	local function snapshot(p: Player): any
		local d = profiles:get(p.UserId)
		if not d then
			return nil
		end
		local b, rows = R.wallet(d), {}
		for _, id in R.sites do
			local part = counters[id]
			if not part then
				continue
			end
			local s = site(id, false)
			local occupied = R.occupied(s, os.time())
			local present = occupied and online(s.Owner, false)
			local mine = occupied and s.Owner == p.UserId
			table.insert(rows, {
				Id = id,
				Revision = s.Revision,
				Occupied = occupied,
				Mine = mine,
				Near = near(p, id, true),
				NearHome = atCounter(p, part),
				Permanent = occupied and s.Permanent,
				Expires = s.Expires,
				Online = present,
				Title = if occupied then s.Title else "",
				Product = s.Product,
				Price = R.offer(s, present),
				Listing = s.Price,
				Count = if occupied then s.Stock[s.Product] or 0 else 0,
				Stock = if mine then s.Stock else nil,
			})
		end
		local savedTill = tills[p.UserId]
		if not savedTill or os.clock() >= savedTill.expires then
			savedTill = { data = ledger:vault(p.UserId), expires = os.clock() + 8 }
			tills[p.UserId] = savedTill
		end
		local v = savedTill.data
		return {
			Sites = rows,
			Products = products,
			Serial = b.Serial,
			Balance = d.Balance,
			Goods = b.Goods,
			Rent = R.rent,
			Buy = R.buy,
			Pack = R.pack,
			Account = {
				Gross = v.Gross,
				Cost = v.Cost,
				Overhead = v.Overhead or 0,
				Fee = v.Fee,
				Tax = v.Tax,
				Available = v.Available,
				Units = v.Units,
			},
		}
	end
	local function act(p: Player, q: any): string
		local id, kind = q.Site, q.Kind
		if not R.site(id) or not counters[id] or type(kind) ~= "string" or not R.actions[kind] then
			return "Invalid"
		end
		local d = profiles:get(p.UserId)
		if not d then
			return "Pending"
		end
		if
			(d.Business and d.Business.Pending)
			or (d.Business and d.Business.Serial >= (tonumber(q.Serial) or -1))
		then
			local ok, why = ledger:recover(profiles, p.UserId)
			cache[id] = nil
			if ok then
				publish(p)
			end
			return if why == "Ready" then "Changed" else why
		end
		local s = site(id, true)
		if q.Revision ~= s.Revision then
			return "Changed"
		end
		local owned = R.occupied(s, os.time()) and s.Owner == p.UserId
		local physical = kind == "Purchase" or ((kind == "Rent" or kind == "Buy") and not owned)
		if physical and not near(p, id, kind == "Purchase") then
			return "Near"
		end
		local sku = q.Product or s.Product
		local price = q.Price or 0
		if
			type(q.Serial) ~= "number"
			or q.Serial % 1 ~= 0
			or type(sku) ~= "string"
			or not R.products[sku]
			or type(price) ~= "number"
			or price % 1 ~= 0
			or price < 0
			or price > 1e9
		then
			return "Invalid"
		end
		local title = ""
		if kind == "Sign" then
			if not owned then
				return "NotOwner"
			end
			local safe = filtered(p, q.Title)
			if not safe then
				return "Filter"
			end
			title = safe
		end
		local present = kind == "Purchase" and online(s.Owner, true)
		if physical and not near(p, id, kind == "Purchase") then
			return "Near"
		end
		local at = os.time()
		local ok, why = profiles:apply(p.UserId, nil, function(data)
			return R.reserve(data, p.UserId, q.Serial, id, s, kind, sku, price, title, present, at)
		end)
		if not ok then
			return why
		end
		tills[p.UserId], tills[s.Owner] = nil, nil
		local done, result = ledger:recover(profiles, p.UserId)
		cache[id] = nil
		if done then
			publish(p)
		end
		return result
	end
	request.OnServerInvoke = function(p: Player, verb: any, q: any)
		local now = os.clock()
		local t = throttle[p] or { left = 6, last = now }
		t.left = math.min(6, t.left + (now - t.last) * 1.5)
		t.last, throttle[p] = now, t
		if t.left < 1 or busy[p] then
			return { Code = "Busy" }
		end
		t.left -= 1
		if verb ~= "View" and (verb ~= "Act" or type(q) ~= "table") then
			return { Code = "Invalid" }
		end
		busy[p] = true
		local ok, result = pcall(function()
			local code = "Ready"
			if verb == "Act" then
				code = act(p, q)
			else
				local d = profiles:get(p.UserId)
				local pending = d and d.Business and d.Business.Pending
				if pending or (d and d.Business and d.Business.Credit > 0 and d.Balance < 1e9) then
					local done, reason = ledger:recover(profiles, p.UserId)
					if pending then
						cache[pending.Site] = nil
					end
					tills[p.UserId] = nil
					code = reason
					if done then
						publish(p)
					end
				end
			end
			return { Code = code, View = snapshot(p) }
		end)
		busy[p] = nil
		if not ok then
			warn("[Business] Unresolved store or profile operation", p.UserId, result)
		end
		return if ok then result else { Code = "Pending" }
	end
	for _, id in R.sites do
		local m = group and group:FindFirstChild(id)
		local part = m and m:FindFirstChild("Counter")
		if not part or not part:IsA("BasePart") or part:GetAttribute("BusinessSite") ~= id then
			continue
		end
		counters[id] = part
		local label = m and m:FindFirstChild("Title", true)
		if label and label:IsA("TextLabel") then
			signs[id] = label
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"BusinessPrompt", Text.source("Business.Open"), Text.source("Business.Site" .. id)
		prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0, 8, false
		prompt.Triggered:Connect(function(p)
			if atCounter(p, part) then
				open:FireClient(p, id)
			end
		end)
		prompt.Parent = part
	end
	attachFair = function(id, part, title, active)
		if not counters[id] then
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"FairShopPrompt", Text.source("Business.Open"), Text.source("Business.Site" .. id)
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Enabled = 8, false, false
		prompt.Parent = part
		local booth = { part = part, title = title, active = active, prompt = prompt }
		booths[id] = booth
		prompt.Triggered:Connect(function(p)
			if booths[id] == booth and active() and atCounter(p, part) then
				open:FireClient(p, id)
			end
		end)
		part.Destroying:Once(function()
			if booths[id] == booth then
				booths[id] = nil
			end
		end)
		task.defer(function()
			if booths[id] ~= booth then
				return
			end
			local ok, s = pcall(site, id, false)
			if ok and booths[id] == booth then
				dress(id, s)
			end
		end)
	end
	local function joined(p: Player)
		task.spawn(function()
			while p.Parent == Players do
				local data = profiles:get(p.UserId)
				if data then
					if
						not data.Business
						or (not data.Business.Pending and data.Business.Credit == 0)
					then
						return
					end
					local ok, done = pcall(ledger.recover, ledger, profiles, p.UserId)
					if ok and done then
						publish(p)
						return
					end
				end
				task.wait(6)
			end
		end)
	end
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(p)
		throttle[p], leases[p.UserId], tills[p.UserId] = nil, nil, nil
	end)
	for _, p in Players:GetPlayers() do
		joined(p)
	end
	request.Parent = Replicated
	if next(counters) then
		task.spawn(function()
			while group and group.Parent do
				for id in counters do
					-- Refresh persisted placards while the server is inhabited; no work per frame.
					if #Players:GetPlayers() > 0 then
						pcall(site, id, false)
					end
				end
				for uid, l in leases do
					if l.expires < os.clock() then
						leases[uid] = nil
					end
				end
				task.wait(75)
			end
		end)
	end
end
return table.freeze(Service)
