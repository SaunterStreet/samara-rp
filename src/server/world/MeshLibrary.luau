--!strict
-- Uploaded meshes only in Experiences. The JSON source is assets/asset-ids.json.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local RunService = game:GetService("RunService")
local Manifest = require(script.Parent.AssetIds)
local Creator = require(script.Parent.CreatorLibrary)
local Library = {}
local nativeTemplates = game:GetService("ServerStorage"):FindFirstChild("UploadedMeshTemplates")
local MAX_REQUESTS = 18
local activeRequests = 0
local templates: { [string]: { any } } = {}
local loading: { [string]: boolean } = {}
local errors: { [string]: string } = {}
local cache = Instance.new("Folder")
cache.Name, cache.Parent = "PreparedMeshTemplates", game:GetService("ServerStorage")
cache:SetAttribute("CreateMeshPartRequests", 0)
cache:SetAttribute("TemplateClones", 0)
local preloaded: { [string]: boolean } = {}
-- The service bus uses the authored cabin built around its wheelbase and seats.
-- Parked props still resolve the Creator Store variant under their original key.
local function uploadedName(name: string): string
	return if name == "RouteBusBody" then "ParkedBusBody" else name
end

local function validId(id: any): boolean
	return type(id) == "string" and string.match(id, "^rbxassetid://[1-9]%d*$") ~= nil
end
local function localFallback(): boolean
	return RunService:IsStudio() and game.GameId == 0
end
local function complete(asset: any): boolean
	if not asset or not asset.Parts or #asset.Parts == 0 then
		return false
	end
	for _, row in asset.Parts do
		if not validId(row.MeshId) or not validId(row.TextureId) then
			return false
		end
	end
	return true
end
function Library.has(name: string): boolean
	return Creator.has(name) or complete(Manifest.Assets[uploadedName(name)])
end

function Library.prepare(name: string): { any }
	if Creator.has(name) then
		if not templates[name] then
			templates[name] = Creator.prepare(name)
		end
		return templates[name]
	end
	if templates[name] then
		return templates[name]
	end
	if loading[name] then
		while loading[name] do
			task.wait()
		end
		assert(not errors[name], errors[name])
		return templates[name]
	end
	local asset = Manifest.Assets[uploadedName(name)]
	if not complete(asset) then
		assert(
			localFallback(),
			"Uploaded mesh IDs missing: "
				.. name
				.. ". Import assets/import-package and sync assets/asset-ids.json; Editable APIs are never used in TEST/live."
		)
		local fallback = script.Parent:FindFirstChild("EditableMeshFallback")
		assert(
			fallback,
			"Editable fallback is archived outside the production build; import uploaded IDs"
		)
		templates[name] = require(fallback :: ModuleScript).prepare(uploadedName(name))
		return templates[name]
	end
	loading[name] = true
	local parts = {}
	local remaining = #asset.Parts
	local failure: string? = nil
	for index, row in asset.Parts do
		task.spawn(function()
			local part: MeshPart? = nil
			local ok, problem = pcall(function()
				local model = nativeTemplates and nativeTemplates:FindFirstChild(uploadedName(name))
				local native = model and model:FindFirstChild(row.Name)
				if native and native:IsA("MeshPart") and native.MeshId == row.MeshId then
					part = native:Clone()
					cache:SetAttribute(
						"TemplateClones",
						(cache:GetAttribute("TemplateClones") or 0) + 1
					)
				else
					while activeRequests >= MAX_REQUESTS do
						task.wait()
					end
					activeRequests += 1
					cache:SetAttribute(
						"CreateMeshPartRequests",
						(cache:GetAttribute("CreateMeshPartRequests") or 0) + 1
					)
					local loaded, value = pcall(function()
						return AssetService:CreateMeshPartAsync(Content.fromUri(row.MeshId), {
							CollisionFidelity = Enum.CollisionFidelity.Box,
							RenderFidelity = Enum.RenderFidelity.Automatic,
						})
					end)
					activeRequests -= 1
					if not loaded then
						error(value)
					end
					part = value
				end
				local prepared = part :: MeshPart
				prepared.Name, prepared.Anchored = row.Name, true
				prepared.Size = Vector3.new(unpack(row.Size))
				prepared.TextureID, prepared.Color = row.TextureId, Color3.new(1, 1, 1)
				prepared.CanCollide, prepared.CanTouch, prepared.CanQuery = false, false, false
				prepared.Material = (Enum.Material :: any)[row.Material]
				prepared.Transparency, prepared.Reflectance = row.Transparency, row.Reflectance
				prepared:SetAttribute("BlenderAsset", uploadedName(name))
				prepared:SetAttribute("TintGroup", row.TintGroup)
				prepared:SetAttribute("Triangles", row.Triangles)
				prepared:SetAttribute("UploadedMesh", true)
				prepared.Parent = cache
				local rotation = row.RotationDegrees
					or Manifest.ImportRotationDegrees
					or { 0, 0, 0 }
				parts[index] = {
					part = prepared,
					center = Vector3.new(unpack(row.Center)),
					rotation = CFrame.fromOrientation(
						math.rad(rotation[1]),
						math.rad(rotation[2]),
						math.rad(rotation[3])
					),
				}
			end)
			if not ok then
				if part then
					part:Destroy()
				end
				failure = tostring(problem)
			end
			remaining -= 1
		end)
	end
	while remaining > 0 do
		task.wait()
	end
	loading[name] = nil
	if failure then
		for _, entry in parts do
			entry.part:Destroy()
		end
		errors[name] = failure
		error(failure)
	end
	templates[name] = parts
	return parts
end
function Library.prepareAll(names: { string })
	-- Preflight the whole request before issuing any asset downloads.
	for _, name in names do
		assert(
			localFallback() or Library.has(name),
			"Missing uploaded IDs: " .. name .. "; see assets/import-package/README.md"
		)
	end
	local preload: { any } = Creator.preload(names)
	for _, name in names do
		local asset = if Creator.has(name) then nil else Manifest.Assets[uploadedName(name)]
		if asset then
			for _, row in asset.Parts do
				for _, id in { row.MeshId, row.TextureId } do
					if validId(id) and not preloaded[id] then
						preloaded[id] = true
						table.insert(preload, id)
					end
				end
			end
		end
	end
	if #preload > 0 then
		task.spawn(function()
			local ok, reason = pcall(function()
				ContentProvider:PreloadAsync(preload)
			end)
			if not ok then
				cache:SetAttribute("PreloadError", tostring(reason))
			end
		end)
	end
	local index, remaining = 0, math.min(MAX_REQUESTS, #names)
	local failure: string? = nil
	for _ = 1, remaining do
		task.spawn(function()
			local ok, err = pcall(function()
				while true do
					index += 1
					local name = names[index]
					if not name then
						break
					end
					Library.prepare(name)
				end
			end)
			if not ok then
				failure = tostring(err)
			end
			remaining -= 1
		end)
	end
	while remaining > 0 do
		task.wait()
	end
	assert(not failure, failure)
end
function Library.place(
	name: string,
	parent: Instance,
	frame: CFrame,
	scale: (number | Vector3)?
): Model
	if name == "CarWheel" then
		return require(script.Parent.WheelArt).create(parent, frame)
	end
	local parts = Library.prepare(name)
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = uploadedName(name), Enum.ModelStreamingMode.Atomic
	model:SetAttribute("CreatorStoreArt", Creator.has(name))
	local factor = if typeof(scale) == "Vector3" then scale else Vector3.one * (scale or 1)
	for _, entry in parts do
		local part = entry.part:Clone()
		if Creator.has(name) and typeof(scale) == "Vector3" then
			local rotation = entry.rotation or CFrame.identity
			local function axisScale(axis: Vector3): number
				return Vector3.new(math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)):Dot(factor)
			end
			part.Size *= Vector3.new(
				axisScale(rotation.XVector),
				axisScale(rotation.YVector),
				axisScale(rotation.ZVector)
			)
		else
			part.Size *= factor
		end
		part.CFrame = frame
			* CFrame.new(entry.center * factor)
			* (entry.rotation or CFrame.identity)
		part.Parent = model
	end
	require(script.Parent.CarBodyArt).decorate(uploadedName(name), model, parent, frame, factor)
	model.WorldPivot, model.Parent = frame, parent
	return model
end
function Library.attach(name: string, parent: Model, root: BasePart): Model
	local model = Library.place(name, parent, root.CFrame)
	for _, object in model:GetDescendants() do
		if object:IsA("BasePart") then
			object.Massless, object.Anchored = true, false
			object.CanCollide, object.CanTouch, object.CanQuery = false, false, false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = root, object, object
		end
	end
	return model
end
function Library.tint(model: Model, group: string, color: Color3)
	local key = string.format(
		"%d:%d:%d",
		math.round(color.R * 255),
		math.round(color.G * 255),
		math.round(color.B * 255)
	)
	for _, object in model:GetDescendants() do
		if
			object:IsA("BasePart")
			and object:GetAttribute("CreatorPaint")
			and group == "VehiclePaint"
		then
			object.Color = color
			object:SetAttribute("AppliedTint", color)
		elseif object:IsA("MeshPart") and object:GetAttribute("TintGroup") == group then
			if not object:GetAttribute("UploadedMesh") and localFallback() then
				require(script.Parent.EditableMeshFallback).tint(model, group, color)
				return
			end
			local id = Manifest.PaintTextures[key]
			assert(validId(id), "Missing uploaded paint texture: " .. key)
			object.TextureID, object.Color = id, Color3.new(1, 1, 1)
			object:SetAttribute("AppliedTint", color)
		end
	end
end
return Library
