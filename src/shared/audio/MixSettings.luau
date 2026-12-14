--!strict
-- Percentages are independent of the authored level of each sound.
local Mix = {}
Mix.groups = table.freeze({ "Master", "Ambient", "Vehicles", "World", "UI", "Notifications" })
local defaults = table.freeze({
	Master = 100,
	Ambient = 100,
	Vehicles = 100,
	World = 100,
	UI = 100,
	Notifications = 100,
	Muted = false,
})

function Mix.new(): any
	return table.clone(defaults)
end

function Mix.valid(value: any): boolean
	if type(value) ~= "table" or type(value.Muted) ~= "boolean" then
		return false
	end
	for _, name in Mix.groups do
		local n = value[name]
		if type(n) ~= "number" or n < 0 or n > 100 or n % 1 ~= 0 then
			return false
		end
	end
	for key in value do
		if (defaults :: any)[key] == nil then
			return false
		end
	end
	return true
end

function Mix.equal(a: any, b: any): boolean
	if not a or not b or a.Muted ~= b.Muted then
		return false
	end
	for _, name in Mix.groups do
		if a[name] ~= b[name] then
			return false
		end
	end
	return true
end

return table.freeze(Mix)
