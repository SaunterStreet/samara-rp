--!strict
local publicLines = require("../../src/shared/world/TransitLineRegistry")
local function title(number: string, from: string, to: string): string
	local line = table.freeze({ Number = number, From = from, To = to })
	return publicLines.title(line)
end
assert(
	title("42", "Литейная", "Складской проезд")
		== "№42 · Литейная — Складской проезд"
)
assert(
	title("53", "Улица Мастерских", "Литейная слобода")
		== "№53 · Улица Мастерских — Литейная слобода"
)
assert(
	title("22", "Литейная", "Складской проезд")
		== "№22 · Литейная — Складской проезд"
)
assert(
	title("8", "Биржевой проспект", "Деловой квартал")
		== "№8 · Биржевой проспект — Деловой квартал"
)
assert(
	title("2", "Трамвайное депо", "Деловая")
		== "№2 · Трамвайное депо — Деловая"
)
