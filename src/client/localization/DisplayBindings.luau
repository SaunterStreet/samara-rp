--!strict
local Text = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local Bindings = {}
function Bindings.start(player: Player): () -> ()
	local bindings: { [Instance]: any } = {}
	local connections: { RBXScriptConnection } = {}
	local alive = true
	local function verbatim(object: Instance): boolean
		local ancestor: Instance? = object
		while ancestor and ancestor ~= workspace and ancestor ~= player do
			if
				ancestor:GetAttribute("LocalizationVerbatim") == true
				or ancestor.Name == "Chat"
				or ancestor.Name == "ExperienceChat"
			then
				return true
			end
			ancestor = ancestor.Parent
		end

		return false
	end
	local function track(obj: Instance)
		if not alive or bindings[obj] then
			return
		end
		local props
		if obj:IsA("ProximityPrompt") then
			props = { "ActionText", "ObjectText" }
			obj.AutoLocalize = false
		elseif obj:IsA("TextButton") or obj:IsA("TextLabel") then
			props = { "Text" }
			obj.AutoLocalize = false
		elseif obj:IsA("TextBox") then
			props = { "PlaceholderText" }
			obj.AutoLocalize = false
		else
			return
		end
		local own: any = { connections = {}, rows = {} }
		bindings[obj] = own
		for _, property in props do
			local o: any = obj
			local original = o[property]
			local last: string? = nil
			local function draw()
				local actual = o[property]
				if actual ~= last then
					original = actual
				end
				local desired = if original == "" or verbatim(obj)
					then original
					else Text.display(original)
				last = desired
				if desired ~= actual then
					o[property] = desired
				end
			end
			table.insert(own.rows, draw)
			table.insert(own.connections, obj:GetPropertyChangedSignal(property):Connect(draw))
			draw()
		end
		table.insert(
			own.connections,
			obj:GetAttributeChangedSignal("LocalizationVerbatim"):Connect(function()
				for _, draw in own.rows do
					draw()
				end
			end)
		)
	end
	local function clear(obj: Instance)
		local own = bindings[obj]
		if own then
			bindings[obj] = nil
			for _, c in own.connections do
				c:Disconnect()
			end
		end
	end
	local roots: { Instance } = { player:WaitForChild("PlayerGui"), workspace }
	for _, root in roots do
		table.insert(connections, root.DescendantAdded:Connect(track))
		table.insert(connections, root.DescendantRemoving:Connect(clear))
		local initial = root:GetDescendants()
		task.defer(function()
			for i, obj in initial do
				if not alive then
					return
				end
				-- A detached streamed subtree can still parent its own labels.
				if obj:IsDescendantOf(root) then
					track(obj)
				end
				if i % 1800 == 0 then
					task.wait()
				end
			end
		end)
	end
	local disconnect = Text.changed(function()
		for _, own in bindings do
			for _, draw in own.rows do
				draw()
			end
		end
	end)
	return function()
		alive = false
		disconnect()
		for _, c in connections do
			c:Disconnect()
		end
		for obj in bindings do
			clear(obj)
		end
	end
end
return Bindings
