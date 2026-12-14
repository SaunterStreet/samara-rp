--!strict
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Text = require(Replicated.Shared.localization.Text)
local Pages = require(Replicated.Shared.civic.PhoneActions)
local UI = script.Parent.Parent.ui
local E, Button, Theme = require(UI.Elements), require(UI.Button), require(UI.Theme)
local C, Fonts = Theme.Colors, Theme.Fonts
local products = { "Bun", "Pie", "Tea", "Juice", "Postcard", "Magnet" }
local function tr(id: string, args: any?): string
	return if args then Text.format("Business." .. id, args) else Text.text("Business." .. id)
end
local codes = {
	Pending = true,
	Busy = true,
	Done = true,
	Changed = true,
	Invalid = true,
	Taken = true,
	Unavailable = true,
	Stock = true,
	Funds = true,
	NotOwner = true,
	Near = true,
	Filter = true,
	Price = true,
}
local Client = {}
function Client.start()
	local p = Players.LocalPlayer
	local pg = p:WaitForChild("PlayerGui") :: PlayerGui
	local open = Replicated:WaitForChild("BusinessOpen") :: RemoteEvent
	local remote = Replicated:WaitForChild("BusinessRequest") :: RemoteFunction
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.ResetOnSpawn, gui.ScreenInsets =
		"BusinessKiosks", 2114, false, Enum.ScreenInsets.CoreUISafeInsets
	gui:SetAttribute("LocalizationVerbatim", true)
	gui.Enabled, gui.Parent = false, pg
	local selected: string? = nil
	local page, sku, price = "Directory", "Bun", 24
	local data: any = nil
	local status = ""
	local epoch = 0
	local pending = false
	local scrollY = 0
	local render: () -> ()
	local scroll: ScrollingFrame? = nil
	local function close()
		epoch += 1
		gui.Enabled = false
		gui:ClearAllChildren()
		data, selected, scroll = nil, nil, nil
		pending = false
		pg:SetAttribute("BusinessOverlay", false)
	end
	local function findSite(): any
		for _, s in data.Sites do
			if s.Id == selected then
				return s
			end
		end
		return nil
	end
	local function gotoPage(nextPage: string, id: string?)
		selected = id or selected
		page, scrollY, status = nextPage, 0, ""
		if page == "Site" then
			local row = findSite()
			if row then
				sku, price = row.Product, row.Listing
			end
		end
		render()
	end
	local function fetch(verb: string, q: any?)
		if pending then
			return
		end
		pending = true
		local token = epoch
		task.spawn(function()
			local ok, reply = pcall(function()
				return remote:InvokeServer(verb, q)
			end)
			if token ~= epoch or not gui.Enabled then
				return
			end
			pending = false
			local code = if ok and type(reply) == "table" then reply.Code else "Pending"
			if code == "Ready" then
				status = ""
			elseif codes[code] then
				status = if code == "Price" then "BadPrice" else code
			else
				status = "Pending"
			end
			if ok and type(reply) == "table" and reply.View then
				local first = data == nil
				data = reply.View
				local row = selected and findSite()
				if first and row then
					sku, price = row.Product, row.Listing
				end
			end
			if scroll then
				scrollY = scroll.CanvasPosition.Y
			end
			render()
		end)
	end
	local function act(kind: string, row: any, demand: any?)
		local q = demand or {}
		q.Kind, q.Site, q.Revision, q.Serial = kind, row.Id, row.Revision, data.Serial + 1
		fetch("Act", q)
	end
	local function money(n: number): string
		return Text.money(n)
	end
	render = function()
		if not gui.Enabled then
			return
		end
		scroll = nil
		gui:ClearAllChildren()
		local w, h =
			math.max(150, math.min(570, gui.AbsoluteSize.X - 12)),
			math.max(140, math.min(570, gui.AbsoluteSize.Y - 10))
		local shade = E.frame(gui, "Backdrop", UDim2.new(), UDim2.fromScale(1, 1), C.Ink)
		shade.Active, shade.BackgroundTransparency = true, 0.45
		local card = E.frame(
			shade,
			"Window",
			UDim2.new(0.5, -w / 2, 0.5, -h / 2),
			UDim2.fromOffset(w, h),
			C.Surface
		)
		E.corner(card, 12)
		local row = data and selected and findSite()
		local title = if page == "Site" and row
			then (if row.Title ~= "" then row.Title else tr("Site" .. row.Id))
			else tr(if page == "Directory" then "App" else page)
		E.label(card, title, 14, 2, w - 120, 48, 20, C.Ink, Fonts.Heading)
		local closeButton = Button.create(
			card,
			tr("Close"),
			UDim2.fromOffset(w - 99, 2),
			UDim2.fromOffset(91, 48),
			close,
			true
		)
		closeButton.Name, closeButton.TextSize = "Close", 15
		local top = 54
		if data then
			local tabs = if page == "Site"
					or page == "Select"
					or page == "Sign"
				then { "Back", "Finance", "Bag" }
				else { "Directory", "Finance", "Bag" }
			local span = math.floor((w - 23) / 3)
			for i, key in tabs do
				local button = Button.create(
					card,
					tr(key),
					UDim2.fromOffset(7 + (i - 1) * (span + 4), top),
					UDim2.fromOffset(span, 48),
					function()
						if key == "Back" then
							gotoPage(if page == "Site" then "Directory" else "Site", nil)
						else
							gotoPage(key, nil)
						end
					end,
					key ~= page
				)
				button.Name, button.TextSize = key, 14
			end
			top += 53
		end
		if status ~= "" then
			E.label(
				card,
				tr(status),
				12,
				top,
				w - 24,
				29,
				14,
				if status == "Done" then C.Success else C.Warning,
				Fonts.Strong
			)
			top += 30
		end
		local list = Instance.new("ScrollingFrame")
		list.Name, list.BackgroundTransparency, list.BorderSizePixel, list.ScrollBarThickness =
			"List", 1, 0, 5
		list.Position, list.Size =
			UDim2.fromOffset(8, top), UDim2.fromOffset(w - 16, math.max(30, h - top - 6))
		list.ScrollingDirection = Enum.ScrollingDirection.Y
		list.Parent = card
		scroll = list
		local body = w - 27
		local y = 0
		local function line(value: string, height: number?, strong: boolean?)
			local heightPx = height or 31
			E.label(
				list,
				value,
				5,
				y,
				body - 10,
				heightPx,
				if strong then 17 else 15,
				if strong then C.Ink else C.Muted,
				if strong then Fonts.Strong else Fonts.Body
			)
			y += heightPx
		end
		local function button(id: string, caption: string, callback: () -> (), secondary: boolean?)
			local b = Button.create(
				list,
				caption,
				UDim2.fromOffset(1, y),
				UDim2.fromOffset(body - 2, 48),
				callback,
				secondary
			)
			b.Name, b.TextSize = id, 16
			y += 53
			return b
		end
		if not data then
			line(tr("Load"))
			if not pending then
				button("Reload", tr("Refresh"), function()
					fetch("View")
				end, true)
			end
		elseif page == "Directory" then
			if #data.Sites == 0 then
				line(tr("NoSites"))
			end
			for _, s in data.Sites do
				local caption = if s.Mine
					then tr("Own")
					elseif not s.Occupied then tr("Vacant")
					else money(s.Price)
				button("Site" .. s.Id, tr("Site" .. s.Id) .. " · " .. caption, function()
					gotoPage("Site", s.Id)
				end, not s.Mine)
			end
		elseif page == "Finance" then
			local acc = data.Account
			if acc.Available > 0 and data.Sites[1] then
				button("Withdraw", tr("Take", { money = money(acc.Available) }), function()
					act("Withdraw", data.Sites[1])
				end)
			else
				line(tr("NoEarnings", { money = money(acc.Available) }), 32, true)
			end
			for _, key in { "Gross", "Cost", "Overhead", "Tax", "Fee", "Units" } do
				line(
					tr(key)
						.. "   "
						.. (if key == "Units" then Text.number(acc[key]) else money(acc[key]))
				)
			end
			line(tr("Balance", { money = money(data.Balance) }))
		elseif page == "Bag" then
			local anyItems = false
			for _, id in products do
				local n = data.Goods[id] or 0
				if n > 0 then
					anyItems = true
					line(tr("Product" .. id) .. "   ×" .. Text.number(n), 34, true)
				end
			end
			if not anyItems then
				line(tr("EmptyBag"), 54)
			end
		elseif row and page == "Select" then
			for _, id in products do
				button("Select" .. id, tr("Product" .. id), function()
					sku, price =
						id, if id == row.Product then row.Listing else data.Products[id].Base
					page, scrollY = "Site", 0
					render()
				end, id ~= sku)
			end
		elseif row and page == "Sign" then
			local box = Instance.new("TextBox")
			box.Name, box.Text, box.PlaceholderText = "NameInput", "", tr("SignHint")
			box.Size, box.Position = UDim2.fromOffset(body - 2, 48), UDim2.fromOffset(1, y)
			box.ClearTextOnFocus, box.TextSize, box.FontFace = false, 16, Fonts.Body
			box.TextColor3, box.BackgroundColor3 = C.Ink, C.Canvas
			box.Parent = list
			E.corner(box, 8)
			y += 54
			button("SetSign", tr("SetSign"), function()
				act("Sign", row, { Title = box.Text })
			end)
		elseif row then
			if row.Occupied then
				line(
					tr("Shelf", {
						item = tr("Product" .. row.Product),
						money = money(row.Price),
						count = row.Count,
					}),
					34,
					true
				)
				if row.Mine then
					local prod = data.Products[sku]
					button(
						"ChooseProduct",
						tr("Select") .. " · " .. tr("Product" .. sku),
						function()
							gotoPage("Select", nil)
						end,
						true
					)
					local half = math.floor((body - 8) / 2)
					local function step(delta: number)
						price = math.clamp(price + delta, prod.Low, prod.High)
						if scroll then
							scrollY = scroll.CanvasPosition.Y
						end
						render()
					end
					line(tr("Price", { money = money(price) }), 27, true)
					for i, delta in { -1, 1 } do
						local b = Button.create(
							list,
							if delta < 0 then "−1" else "+1",
							UDim2.fromOffset(1 + (i - 1) * (half + 5), y),
							UDim2.fromOffset(half, 48),
							function()
								step(delta)
							end,
							true
						)
						b.Name = if delta < 0 then "Less" else "More"
					end
					y += 53
					button("List", tr("List"), function()
						act("List", row, { Product = sku, Price = price })
					end)
					line(
						tr("Range", {
							low = money(prod.Low),
							high = money(prod.High),
							base = money(prod.Base),
						}),
						40
					)
					line(tr("Warehouse", { count = row.Stock[sku] or 0 }), 27, true)
					button(
						"Restock",
						tr("Restock", { count = data.Pack, money = money(prod.Cost * data.Pack) }),
						function()
							act("Restock", row, { Product = sku })
						end,
						true
					)
					button("EditSign", tr("Sign"), function()
						gotoPage("Sign", nil)
					end, true)
					line(
						if row.Permanent
							then tr("Permanent")
							else tr("Expires", { date = Text.utcDate(row.Expires) })
					)
				else
					if row.Near and row.Count > 0 then
						button("Purchase", tr("Purchase", { money = money(row.Price) }), function()
							act("Purchase", row, { Product = row.Product, Price = row.Price })
						end)
					elseif not row.Near then
						line(tr("Visit"), 42)
					end
					if not row.Online then
						line(tr("Clerk"), 40)
					end
				end
			else
				line(tr("Available"), 52)
			end
			if not row.Occupied or (row.Mine and not row.Permanent) then
				if row.NearHome or row.Mine then
					button(
						"Rent",
						tr(if row.Mine then "Renew" else "Rent", { money = money(data.Rent) }),
						function()
							act("Rent", row)
						end,
						true
					)
					button("Buy", tr("Buy", { money = money(data.Buy) }), function()
						act("Buy", row)
					end, true)
				else
					line(tr("Visit"), 42)
				end
			end
		end
		if data then
			button("Reload", tr("Refresh"), function()
				fetch("View")
			end, true)
		end
		list.CanvasSize = UDim2.fromOffset(0, y + 4)
		list.CanvasPosition =
			Vector2.new(0, math.clamp(scrollY, 0, math.max(0, y + 4 - list.AbsoluteSize.Y)))
	end
	local function show(id: string?)
		close()
		selected, page, sku, price, scrollY, status =
			id, if id then "Site" else "Directory", "Bun", 24, 0, ""
		gui.Enabled = true
		pg:SetAttribute("BusinessOverlay", true)
		fetch("View")
		render()
	end
	local nav = Pages.connect(pg, function(pageName)
		if pageName == "Business" then
			show(nil)
		end
	end)
	local event = open.OnClientEvent:Connect(function(id)
		show(id)
	end)
	local off = Text.changed(function()
		if gui.Enabled then
			render()
		end
	end)
	local resize = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if gui.Enabled then
			render()
		end
	end)
	return function()
		nav:Disconnect()
		event:Disconnect()
		resize:Disconnect()
		off()
		close()
		gui:Destroy()
	end
end
return Client
