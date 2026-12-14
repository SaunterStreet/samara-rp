--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Reuse the actual station, bank and electronics storefront; no substitute buildings.
local CivicSpaces = {}
function CivicSpaces.create(part: any, label: any, prompts: any, locations: any)
	local sites = {
		{
			"Passport",
			L10n.source("Text.c86ec85de94e"),
			L10n.source("Text.5982f0e2ec42"),
			Vector3.new(-3, 1, 391),
		},
		{
			"Bank",
			L10n.source("Text.c6a66c7f5418"),
			L10n.source("Text.439e4ae1fbc9"),
			Vector3.new(-45, 1, 119),
		},
		{
			"PhoneShop",
			L10n.source("Text.ffd07258b7b7"),
			L10n.source("Text.49bd748fb0cf"),
			Vector3.new(403, 1, 99),
		},
	}
	for _, row in sites do
		locations[row[1]] = row[4]
		local terminal = part(
			row[1] .. "CivicDesk",
			Vector3.new(1.5, 2.5, 0.7),
			CFrame.new(row[4] + Vector3.new(0, 1.25, 0)),
			Color3.fromRGB(43, 74, 79)
		)
		label(
			row[1] .. "ServicePlate",
			row[2] .. "\n" .. row[3],
			CFrame.new(row[4] + Vector3.new(0, 4.2, 0)),
			6
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			row[1], row[3], L10n.source("Text.9d5a191d1dba")
		prompt.KeyboardKeyCode, prompt.RequiresLineOfSight, prompt.MaxActivationDistance =
			Enum.KeyCode.F, false, 12
		prompt.Parent = terminal
		prompts[row[1]] = prompt
	end
end
return CivicSpaces
