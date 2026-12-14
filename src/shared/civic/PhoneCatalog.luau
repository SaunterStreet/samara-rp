--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Public product descriptions. All purchases are still validated by the server.
return table.freeze({
	{
		Id = "Onsong",
		Name = "Onsong",
		Color = "718FE3",
		Skin = "River",
		Feature = L10n.text("Text.da7e0f387bd4"),
		Width = 1.35,
		Height = 2.55,
		Cameras = 2,
	},
	{
		Id = "YouPhone",
		Name = "YouPhone",
		Color = "C896DF",
		Skin = "Cosmos",
		Feature = L10n.text("Text.3ce0af1f9367"),
		Width = 1.32,
		Height = 2.65,
		Cameras = 3,
	},
	{
		Id = "GukolPixi",
		Name = "Gukol Pixi",
		Color = "E7B358",
		Skin = "Sun",
		Feature = L10n.text("Text.9476fee6d4c0"),
		Width = 1.5,
		Height = 2.4,
		Cameras = 1,
	},
})
