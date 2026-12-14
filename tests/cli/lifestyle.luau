local rule = require("../../src/server/game/LifestyleRules")
local catalog = require("../../src/shared/civic/LifestyleCatalog")
local d = { Balance = 100, Immersion = {} }
assert(rule.valid(catalog, nil))
assert(not rule.buy(d, catalog, "Pizzeria", "Umbrella"))
assert(rule.buy(d, catalog, "Pizzeria", "Pizza") and d.Balance == 35)
assert(not rule.buy(d, catalog, "Pizzeria", "Pizza") and d.Balance == 35)
assert(rule.consume(d, catalog, "Pizza") and d.Immersion.Lifestyle.Stock.Pizza == nil)
assert(not rule.consume(d, catalog, "Pizza"))
local s = rule.migrate(d.Immersion)
d.Balance = 10000
for _ = 1, 12 do
	assert(rule.buy(d, catalog, "Kiosk", "Coffee"))
end
assert(not rule.buy(d, catalog, "Kiosk", "Coffee") and s.Stock.Coffee == 12)
local look =
	{ Top = "Denim", Bottom = "Jeans", Shoes = "Boots", Head = "Beret", Accessory = "Scarf" }
for slot = 1, 3 do
	assert(rule.save(d, catalog, slot, look))
end
assert(not rule.save(d, catalog, 4, look) and s.Active == 3)
assert(not rule.save(d, catalog, 2.5, look))
look.Head = "Forged"
assert(not rule.save(d, catalog, 1, look))
assert(s.Looks["1"].Head == "Beret" and rule.valid(catalog, s))
local before = d.Balance
look.Head = "Beret"
look.TopTint = "Teal"
assert(rule.save(d, catalog, 1, look) and d.Balance == before and s.Looks["1"].TopTint == "Teal")
look.TopTint = "Forged"
assert(not rule.save(d, catalog, 2, look) and d.Balance == before)
assert(
	not rule.outfit(
		catalog,
		{ Top = "Original", TopTint = "Teal", Bottom = "Jeans", Shoes = "Boots", Head = "Cap" }
	)
)
look.TopTint = nil
s.Wardrobe = nil -- Existing v1 slots were free and remain owned after upgrading.
assert(rule.save(d, catalog, 2, look) and d.Balance == before)
d.Balance = 0
look.Top = "Varsity"
assert(
	not rule.save(d, catalog, 2, look) and not s.Wardrobe.Varsity and s.Looks["2"].Top == "Denim"
)
for _, category in catalog.Categories do
	assert(#catalog.Styles[category] == 8)
	for _, style in catalog.Styles[category] do
		assert(style == "Original" or rule.garmentPrices[style] > 0)
	end
end
s.Active = 4
assert(not rule.valid(catalog, s))
print("PASS food, funds, item limits, consumption and independent persistent outfit slots")
