--!strict
-- Edit-only. Call require(module)(CodeSync, true) with the imported package folder.
local Storage = game:GetService("ServerStorage")
local History = game:GetService("ChangeHistoryService")
local function folder(parent: Instance, name: string): Folder
	local child = parent:FindFirstChild(name)
	if child then
		assert(child:IsA("Folder"), child:GetFullName() .. " is not a Folder")
		return child
	end
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end

local function same(parent: Instance, name: string): Instance?
	local found = nil
	for _, child in parent:GetChildren() do
		if child.Name == name then
			assert(not found, "Duplicate " .. parent:GetFullName() .. "/" .. name)
			found = child
		end
	end
	return found
end

local function clone(source: Instance): Instance
	local copy = source:Clone()
	assert(
		copy and #copy:GetDescendants() == #source:GetDescendants(),
		"Incomplete backup of " .. source:GetFullName()
	)
	return copy
end

local function code(instance: Instance): boolean
	return instance:IsA("Script") or instance:IsA("ModuleScript") or instance:IsA("LocalScript")
end

local function generated(object: Instance): boolean
	return object.Name:match("^Fixture_") ~= nil
		or object.Name:match("^SignFace_") ~= nil
		or object.Name == "ImportedVisual"
		or object.Name == "Displays"
		or object.Name == "PaletteSlots"
end

return function(bundle: Instance, enableEntrypoints: boolean?): Folder
	assert(
		game:GetService("RunService"):IsStudio() and not game:GetService("RunService"):IsRunning(),
		"Open in Studio Edit first"
	)
	assert(
		bundle and bundle:IsA("Folder") and bundle.Name == "CodeSync",
		"Select the CodeSync folder"
	)
	local targets = {
		Shared = game:GetService("ReplicatedStorage"),
		Server = game:GetService("ServerScriptService"),
		Client = game:GetService("StarterPlayer").StarterPlayerScripts,
		Interiors = Storage,
		UploadedMeshTemplates = Storage,
		CreatorStoreTemplates = Storage,
		CivicPhoneModels = Storage,
		MarkerTools = Storage,
	}
	for _, name in { "Shared", "Server", "Client", "Interiors" } do
		assert(same(bundle, name), "Incomplete CodeSync: " .. name)
	end
	local rooms = bundle:FindFirstChild("Interiors") :: Folder
	for _, room in rooms:GetChildren() do
		assert(
			room:IsA("Model")
				and room.PrimaryPart
				and room.PrimaryPart.Name == "Origin"
				and room:FindFirstChild("SpawnIn")
				and (
					if room.Name == "Detention"
						then room:FindFirstChild("Bounds") and room:FindFirstChild("YardWork")
						else room:FindFirstChild("Exit")
				),
			"Invalid room " .. room.Name
		)
	end
	local archive = folder(Storage, "_archive")
	local history = Instance.new("Folder")
	history.Name = "CodeSync_"
		.. os.date("!%Y%m%dT%H%M%SZ")
		.. "_"
		.. game:GetService("HttpService"):GenerateGUID(false):sub(1, 8)
	history.Parent = archive
	local before = folder(history, "Before")
	local retired = folder(history, "Replaced")
	for name, destination in targets do
		local incoming = same(bundle, name)
		local active = same(destination, name)
		if incoming and active then
			assert(
				active.ClassName == incoming.ClassName,
				"Class mismatch " .. active:GetFullName()
			)
			local backup = clone(active)
			-- Archived copies retain the exact original source, properties and local references.
			backup.Parent = before
		end
	end
	local undo: { () -> () } = {}
	local updates, created, roomCount = 0, 0, 0
	local function insert(source: Instance, parent: Instance): Instance
		local object = clone(source)
		table.insert(undo, function()
			object.Parent = retired
		end)
		object.Parent = parent
		created += 1
		return object
	end
	local function merge(source: Instance, dest: Instance, scripts: boolean)
		assert(source.ClassName == dest.ClassName, "Class mismatch " .. dest:GetFullName())
		if scripts and code(dest) then
			local target: any = dest
			local old: string = target.Source
			if old ~= (source :: any).Source then
				table.insert(undo, function()
					target.Source = old
				end)
				target.Source = (source :: any).Source
				updates += 1
			end
		end
		for _, child in source:GetChildren() do
			if not scripts and dest:IsA("BasePart") then
				continue
			end
			local existing = same(dest, child.Name)
			if
				existing
				and dest.Name == "MarkerTools"
				and child.Name == "validate_city"
				and child:IsA("ModuleScript")
				and existing:IsA("ModuleScript")
				and child.Source ~= existing.Source
			then
				-- An owner may already have required the old command in Edit. New identity
				-- invalidates that cached entry point; the full tool backup stays in Before.
				existing.Parent = retired
				table.insert(undo, function()
					existing.Parent = dest
				end)
				insert(child, dest)
				updates += 1
			elseif existing then
				merge(child, existing, scripts)
			else
				insert(child, dest)
			end
		end
	end
	local function swapRoom(incoming: Model, active: Model)
		local kept = folder(retired, active.Name)
		local previous = active.PrimaryPart
		table.insert(undo, function()
			active.PrimaryPart = previous
		end)
		for _, object in active:GetChildren() do
			if generated(object) or incoming:FindFirstChild(object.Name) then
				table.insert(undo, function()
					object.Parent = active
				end)
				object.Parent = kept
			end
		end
		-- Clone the model in one operation so PrimaryPart and nested references stay bound.
		local staged = clone(incoming) :: Model
		local primary = staged.PrimaryPart
		for _, object in staged:GetChildren() do
			table.insert(undo, function()
				object.Parent = staged
			end)
			object.Parent = active
		end
		active.PrimaryPart = primary
		staged.Parent = kept
	end
	History:SetWaypoint("Before CodeSync")
	local ok, problem = pcall(function()
		for _, name in
			{
				"Shared",
				"Server",
				"Client",
				"CivicPhoneModels",
				"CreatorStoreTemplates",
				"UploadedMeshTemplates",
				"MarkerTools",
				"Interiors",
			}
		do
			local destination = (targets :: any)[name]
			local source = bundle:FindFirstChild(name)
			if not source then
				continue
			end
			local active = same(destination, name)
			if not active then
				active = insert(source, destination)
			elseif name == "Interiors" then
				for _, room in source:GetChildren() do
					local installed = same(active, room.Name)
					if installed then
						assert(installed:IsA("Model") and room:IsA("Model"), room.Name)
						swapRoom(room, installed)
					else
						insert(room, active)
					end
				end
			elseif
				name == "Server"
				or name == "Client"
				or name == "Shared"
				or name == "MarkerTools"
			then
				merge(source, active, true)
			else
				-- Owner libraries may contain edited materials and duplicated mesh names.
				-- Existing asset groups stay intact; only missing named groups are imported.
				for _, child in source:GetChildren() do
					if not same(active, child.Name) then
						insert(child, active)
					end
				end
			end
			if
				enableEntrypoints
				and (name == "Server" or name == "Client")
				and active:IsA("BaseScript")
			then
				local previous = active.Enabled
				table.insert(undo, function()
					active.Enabled = previous
				end)
				active.Enabled = true
			end
		end
		local art = require((bundle :: any).Server.game.QuarterInteriorArt)
		local palette = workspace:FindFirstChild("Palette")
		for _, sourceRoom in rooms:GetChildren() do
			local room = Storage.Interiors:FindFirstChild(sourceRoom.Name)
			if room and room:IsA("Model") then
				art.bakeFurniture(room, palette)
				roomCount += 1
			end
		end
	end)
	if not ok then
		for i = #undo, 1, -1 do
			local restored, issue = pcall(undo[i])
			if not restored then
				warn("CodeSync rollback", issue)
			end
		end
		history:SetAttribute("Failed", true)
		error(tostring(problem) .. " / " .. history:GetFullName())
	end
	History:SetWaypoint("Installed CodeSync")
	print(
		"CodeSync installed",
		updates,
		"sources;",
		created,
		"new trees;",
		roomCount,
		"interiors. Backup:",
		history:GetFullName()
	)
	return history
end
