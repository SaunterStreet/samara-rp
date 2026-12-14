--!strict
-- Canonical, repeatable extraction from already sanitized Creator Store candidates.
-- No donor code is required. Outputs only static visual templates.
local Prep = {}
function Prep.build(): Folder
	assert(game.RunService:IsStudio() and not game.RunService:IsRunning(), "Edit only")
	local candidates = game.ServerStorage.ClusterCandidates
	local result = game.ServerStorage:FindFirstChild("ClusterArtTemplates") :: Folder?
	if not result then
		result = Instance.new("Folder")
		result.Name, result.Parent = "ClusterArtTemplates", game.ServerStorage
	end
	local function extract(source: Instance, name: string, asset: string, yaw: number?): Model
		local previous = result:FindFirstChild(name)
		if previous then
			previous:Destroy()
		end
		local sourceBB, sourceSize = (source :: Model):GetBoundingBox()
		local origin = sourceBB * CFrame.new(0, -sourceSize.Y / 2, 0)
		local entryX: number? = nil
		for _, child in source:GetDescendants() do
			if child:IsA("Model") and child.Name == "Bldg_Door_A" then
				local relative = origin:ToObjectSpace(child:GetPivot())
				if relative.LookVector.Z < -0.9 then
					entryX = relative.X
					break
				end
			end
		end
		local parts: { BasePart } = {}
		local holder = Instance.new("Model")
		holder.Name = name
		for _, p in source:GetDescendants() do
			if not p:IsA("BasePart") or p.Transparency >= 0.98 then
				continue
			end
			local path = p:GetFullName():lower()
			if
				path:find("fireescape")
				or path:find("fire_escape")
				or path:find("stair")
				or path:find("billboard")
			then
				continue
			end
			-- Source station's four file meshes spell a donor name. Remove them,
			-- preserving only its architectural columns, hall and cornices.
			local special = p:FindFirstChildOfClass("SpecialMesh")
			if name == "StationHall" and special and special.MeshId ~= "" then
				continue
			end
			local clone = p:Clone()
			for _, child in clone:GetDescendants() do
				if not child:IsA("SurfaceAppearance") and not child:IsA("DataModelMesh") then
					child:Destroy()
				end
			end
			clone.Anchored, clone.Massless = true, true
			clone.CanCollide, clone.CanQuery, clone.CanTouch = false, false, false
			clone:SetAttribute("SourcePath", p:GetFullName())
			clone.Parent = holder
			table.insert(parts, clone)
		end
		assert(#parts > 0, name)
		-- Axis-aligned art pivot at ground; no nonuniform scaling of meshes.
		local rotation = CFrame.Angles(0, math.rad(yaw or 0), 0)
		local signatures: { [string]: boolean } = {}
		for _, p in parts do
			p.CFrame = rotation * origin:ToObjectSpace(p.CFrame)
			local components = { p.CFrame:GetComponents() }
			local values: { string } = { p.ClassName, tostring(p.Size), tostring(p.Color) }
			for _, value in components do
				table.insert(values, string.format("%.4f", value))
			end
			local mesh = p:FindFirstChildOfClass("SpecialMesh")
			table.insert(values, if mesh then mesh.MeshId else "")
			table.insert(values, if p:IsA("MeshPart") then p.MeshId else "")
			local signature = table.concat(values, ":")
			if signatures[signature] then
				p:Destroy()
			else
				signatures[signature] = true
			end
		end
		holder.WorldPivot = CFrame.identity
		holder:SetAttribute("SourceAssetId", asset)
		holder:SetAttribute("DoorX", entryX or 0)
		holder.Parent = result
		return holder
	end
	local kit = candidates:FindFirstChild("C_13168370735")
	if kit then
		local prefabs = kit.Contents.PrefabBuildings
		for _, id in { "A", "B", "C", "E", "F", "G" } do
			extract(prefabs[id], "Block" .. id, "13168370735")
		end
	end
	for id, name in
		{
			["12172647912"] = "StationHall",
			["655656631"] = "ClockTower",
			["15472204631"] = "RoadLamp",
			["12408068940"] = "BusShelter",
		}
	do
		local source = candidates:FindFirstChild("C_" .. id)
		if source then
			extract(source, name, id, if name == "StationHall" then 180 else 0)
		end
	end
	local europe = candidates:FindFirstChild("C_11729858187")
	if europe then
		extract(europe.Model:GetChildren()[30], "PanelHouse", "11729858187")
	end
	local homePack = candidates:FindFirstChild("C_10847897579")
	if homePack then
		local home = homePack.Contents
		extract(home.Furniture.Chairs.Bench, "WaitingBench", "10847897579")
		extract(home.Furniture.Chairs.Study_OfficeChair, "PaddedChair", "10847897579")
		local rug = home.Rugs:FindFirstChild("SmallDoorRug") :: BasePart
		local wrapped = Instance.new("Model")
		rug:Clone().Parent = wrapped
		extract(wrapped, "DoorMat", "10847897579")
		wrapped:Destroy()
	end
	return result
end
return Prep
