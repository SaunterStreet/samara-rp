--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Original visual identities; no affiliation with real chains or financial services.
return table.freeze({
	Courier = {
		Name = L10n.text("Text.310dae238e1f"),
		Tagline = L10n.text("Text.9a5216801948"),
		Color = Color3.fromRGB(190, 101, 68),
		Mark = "Parcel",
	},
	Auto = {
		Name = L10n.text("Text.4660f5e0d290"),
		Tagline = L10n.text("Text.1d047373dded"),
		Color = Color3.fromRGB(45, 76, 100),
		Mark = "Wave",
	},
	Market = {
		Name = L10n.text("Text.f5545ffa907e"),
		Tagline = L10n.text("Text.b95ac60cb07c"),
		Color = Color3.fromRGB(146, 56, 69),
		Mark = "Leaf",
	},
	Pizza = {
		Name = L10n.text("Text.fb4521139b91"),
		Tagline = L10n.text("Text.97f062e338d6"),
		Color = Color3.fromRGB(188, 93, 63),
		Mark = "Circle",
	},
	Bank = {
		Name = L10n.text("Text.c6a66c7f5418"),
		Tagline = L10n.text("Text.8fea32af0fc0"),
		Color = Color3.fromRGB(77, 87, 126),
		Mark = "Bridge",
	},
	Mall = {
		Name = L10n.text("Text.102340997e2f"),
		Tagline = L10n.text("Text.abf23297ade1"),
		Color = Color3.fromRGB(43, 105, 113),
		Mark = "Pier",
	},
	LocalMall = {
		Name = L10n.text("Text.6ce9b7f86808"),
		Tagline = L10n.text("Text.43664f4aa3b4"),
		Color = Color3.fromRGB(48, 118, 119),
		Mark = "Bridge",
	},
	Magnolia = {
		Name = L10n.text("Text.8267bf3ab00e"),
		Tagline = L10n.text("Text.0c9a9c1b3e45"),
		Color = Color3.fromRGB(95, 64, 99),
		Mark = "Flower",
	},
	Electronics = {
		Name = L10n.text("Text.ffd07258b7b7"),
		Tagline = L10n.text("Text.c18928825960"),
		Color = Color3.fromRGB(43, 135, 151),
		Mark = "Monitor",
	},
	Burger = {
		Name = L10n.text("Text.910bc72c52f7"),
		Tagline = L10n.text("Text.6e0a3416913b"),
		Color = Color3.fromRGB(151, 71, 58),
		Mark = "Burger",
	},
	School = {
		Name = L10n.text("Text.f4d009d68154"),
		Tagline = L10n.text("Text.8e52808721a9"),
		Color = Color3.fromRGB(68, 115, 119),
		Mark = "Road",
	},
	Factory = {
		Name = L10n.text("Text.090f60d13ca8"),
		Tagline = L10n.text("Text.3acc7834570e"),
		Color = Color3.fromRGB(95, 112, 116),
		Mark = "Works",
	},
	Pharmacy = {
		Name = L10n.text("Text.34cde9c10c29"),
		Tagline = L10n.text("Text.51d60800cd0f"),
		Color = Color3.fromRGB(55, 122, 109),
		Mark = "Sprout",
	},
	Bakery = {
		Name = L10n.text("Text.669d5ac5c7e6"),
		Tagline = L10n.text("Text.06c50849fa6d"),
		Color = Color3.fromRGB(159, 112, 55),
		Mark = "Wheat",
	},
})
