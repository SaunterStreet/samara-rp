--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Public artwork metadata only; issuing a card remains a server operation.
local Designs = { Version = 2, Count = 10 }
Designs.Names = {
	L10n.text("Text.b2fac57d7ed4"),
	L10n.text("Text.0487bc62ff08"),
	L10n.text("Text.6c767fcd96fb"),
	L10n.text("Text.3526f636c7ad"),
	L10n.text("Text.ea8c7ccdb239"),
	L10n.text("Text.7fdde5650479"),
	L10n.text("Text.1c190e0122a9"),
	L10n.text("Text.f5aedeeab436"),
	L10n.text("Text.2fff7aa2952e"),
	L10n.text("Text.ed0f8ad9ea2a"),
}
Designs.Images = {
	"rbxassetid://113572366196552",
	"rbxassetid://127536480863288",
	"rbxassetid://123882255270718",
	"rbxassetid://112749824316387",
	"rbxassetid://89221439029558",
	"rbxassetid://101605404357598",
	"rbxassetid://125636232073985",
	"rbxassetid://115493151533070",
	"rbxassetid://88841788531751",
	"rbxassetid://108459728504869",
}
function Designs.displayId(id: number, version: number?): number
	if version == nil then
		return ({ 1, 4, 8 })[id] or 1
	end
	return if id >= 1 and id <= Designs.Count and id % 1 == 0 then id else 1
end
return table.freeze(Designs)
