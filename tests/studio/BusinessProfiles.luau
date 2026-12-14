--!strict
-- Standalone, separate StudioMemory store; no player, published datastore or world mutation.
return function(root: any)
	assert(game:GetService("RunService"):IsStudio(), "Unpublished Studio integration")
	local Profile = require(root.data.ProfileStore)
	local Memory = require(root.data.MemoryAdapter)
	local Rules = require(root.game.BusinessRules)
	local Ledger = require(root.game.BusinessLedger)
	local adapter = Memory.new()
	local shop, visitor = Profile.new(adapter), Profile.new(adapter)
	local a, b, site = 8711, 8712, "Station"
	assert(shop:open(a))
	assert(visitor:open(b))
	local ownerLedger, buyerLedger = Ledger.new(adapter, Rules), Ledger.new(adapter, Rules)
	for _, account in { { shop, a }, { visitor, b } } do
		assert(account[1]:apply(account[2], nil, function(d)
			d.Balance = 10000
			return true, "Prepared"
		end))
	end
	local function reserve(
		store: any,
		ledger: any,
		id: number,
		kind: string,
		product: string,
		price: number,
		online: boolean
	)
		local s = ledger:site(site)
		assert(store:apply(id, nil, function(d)
			return Rules.reserve(
				d,
				id,
				Rules.wallet(d).Serial + 1,
				site,
				s,
				kind,
				product,
				price,
				"",
				online,
				os.time()
			)
		end))
	end
	reserve(shop, ownerLedger, a, "Buy", "Bun", 0, true)
	assert(ownerLedger:recover(shop, a))
	reserve(shop, ownerLedger, a, "List", "Bun", 31, true)
	assert(ownerLedger:recover(shop, a))
	assert(shop:close(a))
	assert(adapter:get("Player_" .. a).Lease == nil, "owner session lease released")
	reserve(visitor, buyerLedger, b, "Purchase", "Bun", 24, false)
	assert(visitor:get(b).Balance == 9976, "one buyer debit reserved")
	local original = adapter.update
	local dropped = false
	function adapter:update(k: string, change: any): any
		local result = original(self, k, change)
		if not dropped and k == "BizTill_v1_" .. a then
			dropped = true
			error("Dropped after owner till commit")
		end
		return result
	end
	assert(not pcall(buyerLedger.recover, buyerLedger, visitor, b), "seller response was dropped")
	assert(visitor:get(b).Business.Pending ~= nil, "pending purchase survives unknown response")
	assert(visitor:close(b))
	local reconnect = Profile.new(adapter)
	assert(reconnect:open(b))
	local nextServer = Ledger.new(adapter, Rules)
	assert(
		nextServer:recover(reconnect, b) and nextServer:recover(reconnect, b),
		"reconnect replays settlement"
	)
	local customer = reconnect:get(b)
	assert(
		customer.Business.Goods.Bun == 1
			and customer.Balance == 9976
			and customer.Business.Pending == nil,
		"one item survives reconnection and one buyer debit"
	)
	local till = nextServer:vault(a)
	assert(
		till.Gross == 24 and till.Tax == 3 and till.Fee == 6 and till.Available == 15,
		"offline till net and costs posted just once"
	)
	assert(shop:open(a))
	reserve(shop, ownerLedger, a, "Withdraw", "Bun", 0, true)
	assert(
		ownerLedger:recover(shop, a) and ownerLedger:recover(shop, a),
		"repeated cash-out is safe"
	)
	assert(
		shop:get(a).Balance == 3515 and nextServer:vault(a).Available == 0,
		"owner cash-out was paid exactly once"
	)
	return {
		goods = customer.Business.Goods.Bun,
		buyerBalance = customer.Balance,
		sellerBalance = shop:get(a).Balance,
		offer = 24,
		tax = till.Tax,
		clerk = till.Fee,
		received = till.Available,
		recovered = true,
	}
end
