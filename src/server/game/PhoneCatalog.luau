--!strict
-- Prices are server-owned. Clients receive a display snapshot, never choose the debit.
local styles = require(game.ReplicatedStorage.Shared.civic.PhoneCatalog)
local prices = require(script.Parent.EconomyConfig).Phones
local catalog = {}
for _, style in styles do
	local item = table.clone(style)
	item.Price = prices[item.Id]
	table.insert(catalog, table.freeze(item))
end
return table.freeze(catalog)
