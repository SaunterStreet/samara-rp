--!strict
-- Station IDs are stored in work orders. Only their display labels are localized.
local names: { [string]: string } = {
	SortA = "Text.3dc9c2fe7666",
	SortB = "Text.89519d1d12de",
	Blank = "Text.36cb79d25481",
	Fold = "Text.8c39bb691b95",
	Seal = "Text.aed083277bdc",
	Dispatch = "Text.fd207fae5b49",
}
return table.freeze(names)
