--!strict
-- Source for the temporary local Edit multiplayer runner. Only six obsolete
-- containers and the private authoring library are omitted from the Play copy.
-- The host supplies operation, token and expected (the original flag values).
type Flag = { name: string, present: boolean, flag: boolean? }
return function(operation: string, token: string, expected: { Flag })
	local storage = game:GetService("ServerStorage")
	local http = game:GetService("HttpService")
	assert(
		game:GetService("RunService"):IsStudio()
			and not game:GetService("RunService"):IsRunning()
			and game.GameId == 0
	)
	local names = {
		"_archive",
		"CityAuthoringLibrary",
		"_OldPalette",
		"_OldCity",
		"_Replaced",
		"_OldCode",
		"_RoadPieces",
	}
	local active = "RoadPairPrivateArchiveGuard"
	local function current()
		local result = {}
		for _, name in names do
			local object = storage:FindFirstChild(name)
			table.insert(
				result,
				if object
					then { name = name, present = true, flag = object.Archivable }
					else { name = name, present = false }
			)
		end
		return result
	end
	local function check(rows)
		local seen = current()
		assert(#rows == #names)
		for index, row in rows do
			local actual = seen[index]
			assert(
				actual.name == row.name
					and actual.present == row.present
					and actual.flag == row.flag,
				"ServerStorage changed at " .. actual.name
			)
		end
	end
	local function restore()
		local own = game:GetAttribute(active)
		if own == token then
			for _, row in expected do
				if row.present then
					local original = assert(storage:FindFirstChild(row.name))
					original.Archivable = row.flag
				end
			end
			check(expected)
			game:SetAttribute(active, nil)
		elseif own == nil then
			check(expected)
		else
			error("Another temporary archiving operation is active")
		end
		return current()
	end
	if operation == "read" then
		return http:JSONEncode(current())
	elseif operation == "restore" then
		return http:JSONEncode(restore())
	end
	assert(operation == "exclude" and game:GetAttribute(active) == nil)
	check(expected)
	game:SetAttribute(active, token)
	local ok, err = pcall(function()
		for _, row in expected do
			if row.present then
				assert(storage:FindFirstChild(row.name)).Archivable = false
			end
		end
	end)
	if not ok then
		restore()
		error(err)
	end
	task.delay(35, function()
		if game:GetAttribute(active) == token then
			restore()
		end
	end)
	return http:JSONEncode(current())
end
