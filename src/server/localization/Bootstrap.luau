--!strict
-- In-process native table for tools and third-party consumers. Client UI uses its explicit preference.
local LocalizationService = game:GetService("LocalizationService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Sources: { [string]: string } = require(Shared.localization.Sources)
local English = require(Shared.localization.English)
local Bootstrap = {}

function Bootstrap.start()
	require(Shared.localization.Text).prepare()
	local native = LocalizationService:FindFirstChild("GameText") :: LocalizationTable?
	if not native then
		native = Instance.new("LocalizationTable")
		native.Name, native.Parent = "GameText", LocalizationService
	end
	local entries = {}
	local keys = {}
	for key in Sources do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		table.insert(entries, {
			Key = key,
			Source = Sources[key],
			Context = if string.sub(key, 1, 4) == "Hud." then "HUD" else "",
			Example = "",
			Values = { ["en-us"] = English[key], ["en"] = English[key] },
		})
	end
	native.SourceLocaleId = "ru-ru"
	native:SetEntries(entries)
	native:SetAttribute("CatalogReady", true)
end

return table.freeze(Bootstrap)
