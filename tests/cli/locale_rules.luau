--!strict
local Rules = require("../../src/shared/localization/LocaleRules")
for _, id in { "ru-RU", "UK-UA", "be_BY", "kk", "kk-KZ" } do
	assert(Rules.select("auto", id) == "ru")
end
for _, id in { "en-US", "fr", "ukrainian", "", "es-MX" } do
	assert(Rules.select(nil, id) == "en")
end
assert(Rules.select("en", "ru-RU") == "en" and Rules.select("ru", "de-DE") == "ru")
for _, bad in { true, 12, {}, "fr", "EN", "ru-RU", string.rep("en", 80) } do
	assert(not Rules.valid(bad))
end
for form, numbers in
	{
		One = { 1, 21, 101, -21 },
		Few = { 2, 4, 22, 104, 1.5 },
		Many = { 0, 5, 11, 12, 14, 111, 112, 115 },
	}
do
	for _, n in numbers do
		assert(Rules.form("ru", n) == form)
	end
end
assert(
	Rules.form("en", 1) == "One"
		and Rules.form("en", -1) == "One"
		and Rules.form("en", 21) == "Many"
)
assert(Rules.number("ru", 1000) == "1 000" and Rules.number("en", 1000) == "1,000")
assert(
	Rules.number("en", -1234567.5, 2) == "-1,234,567.50"
		and Rules.number("ru", -1234567.5, 2) == "-1 234 567,50"
)
assert(Rules.number("ru", 9.99, 1) == "10,0" and Rules.number("en", -0.003, 2) == "0.00")
assert(Rules.clock(61) == "1:01" and Rules.clock(3665) == "1:01:05")
print("PASS account language, explicit preference, plural forms, localized numbers and duration")
