--!strict
local WorkChoice = require("../../src/shared/civic/WorkChoice")
local choices = { "first", "second" }
assert(WorkChoice.intent("task", 4, "Load", 2) == "task|4|#Load:2")
assert(WorkChoice.resolve("#Load:2", "Load", choices) == "second")
assert(WorkChoice.resolve("#Load:2", "Unload", choices) == nil)
assert(WorkChoice.resolve("second", "Load", choices) == "second")
assert(WorkChoice.resolve("#Hold:1", "Choose", choices) == nil)
for _, token in
	{ "", "#Load:0", "#Load:3", "#Load:1.5", "#Load:-1", "#Load:0001", "translated label" }
do
	assert(WorkChoice.resolve(token, "Load", choices) == nil)
end
print("PASS language-independent work choices, stale phases, and older clients")
