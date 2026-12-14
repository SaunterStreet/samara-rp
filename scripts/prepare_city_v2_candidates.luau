--!strict
-- Edit-only quarantine. Never require or run donor code, even for previews.
return function(model: Model): any
	assert(game.RunService:IsStudio() and not game.RunService:IsRunning(), "Edit only")
	local audit: any = { removed = {}, sourcePatterns = {}, parts = 0 }
	local function removed(class: string)
		audit.removed[class] = (audit.removed[class] or 0) + 1
	end
	for index, item in model:GetDescendants() do
		if item:IsA("LuaSourceContainer") then
			local source = item.Source
			for _, pattern in { "require%s*%(%s*%d+", "loadstring", "getfenv", "setfenv" } do
				if source:find(pattern) then
					audit.sourcePatterns[pattern] = (audit.sourcePatterns[pattern] or 0) + 1
				end
			end
			removed(item.ClassName)
			item:Destroy()
		elseif
			item:IsA("Tool")
			or item:IsA("PackageLink")
			or item:IsA("RemoteEvent")
			or item:IsA("RemoteFunction")
			or item:IsA("BindableEvent")
			or item:IsA("BindableFunction")
			or item:IsA("Sound")
			or item:IsA("Light")
			or item:IsA("LayerCollector")
			or item:IsA("Decal")
			or item:IsA("Texture")
			or item:IsA("ClickDetector")
			or item:IsA("ProximityPrompt")
			or item:IsA("Camera")
			or item:IsA("SpawnLocation")
			or item:IsA("JointInstance")
			or item:IsA("Constraint")
			or item:IsA("BodyMover")
			or item:IsA("Humanoid")
		then
			removed(item.ClassName)
			item:Destroy()
		elseif item:IsA("BasePart") then
			audit.parts += 1
			item.Anchored, item.Massless = true, true
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
			if item:IsA("MeshPart") then
				item.RenderFidelity, item.CollisionFidelity =
					Enum.RenderFidelity.Automatic, Enum.CollisionFidelity.Box
			end
		end
		if index % 500 == 0 then
			task.wait()
		end
	end
	for _, item in model:GetDescendants() do
		assert(not item:IsA("LuaSourceContainer") and not item:IsA("Tool"), "Unsafe quarantine")
	end
	local _, size = model:GetBoundingBox()
	audit.size = { size.X, size.Y, size.Z }
	model:SetAttribute("QuarantineClean", true)
	return audit
end
