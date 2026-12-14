--!strict
local Cleanup = require(script.Parent.SignCleanup)
local Buildings = {}
local UP = Vector3.yAxis

local function cleanClone(model: Model, source: string, filters: any)
	model:SetAttribute("PaletteSource", source)
	local excluded = filters.parts[source] or {}
	for _, part in model:GetDescendants() do
		if part:IsA("BaseScript") or part:IsA("ProximityPrompt") then
			part:Destroy()
		elseif part:IsA("MeshPart") then
			part.Anchored = true
			if Cleanup.unwanted(model, part) then
				part:Destroy()
				continue
			end
			local blocked = excluded[part.Name] or filters.ids[part.TextureID:match("%d+") or ""]
			if blocked then
				part.TextureID = ""
			end
			for _, skin in part:GetChildren() do
				if skin:IsA("SurfaceAppearance") then
					if blocked or filters.ids[skin.ColorMap:match("%d+") or ""] then
						skin:Destroy()
					elseif skin.ColorMap ~= "" and part.TextureID ~= "" then
						part.TextureID = ""
					end
				elseif
					skin:IsA("Decal") and (blocked or filters.ids[skin.Texture:match("%d+") or ""])
				then
					skin:Destroy()
				end
			end
		elseif part:IsA("BasePart") then
			part.Anchored = true
		end
	end
end

local function replacement(
	palette: Instance,
	source: string,
	foot: CFrame,
	turn: number,
	scale: number,
	filters: any
): Model
	local raw = assert(
		palette:FindFirstChild(source),
		"Нет архитектурной модели " .. source
	) :: Model
	local model = raw:Clone()
	model:ScaleTo(model:GetScale() * scale)
	-- Measure before stripping signs, so donor bounds match the surveyed palette.
	local bounds, size = model:GetBoundingBox()
	local rot = CFrame.Angles(0, math.rad(turn), 0)
	local depth = math.abs(rot.ZVector.Z) * size.Z + math.abs(rot.XVector.Z) * size.X
	local target = foot * CFrame.new(0, size.Y / 2, -depth / 2) * rot
	model:PivotTo(target * bounds:ToObjectSpace(model:GetPivot()))
	cleanClone(model, source, filters)
	model:SetAttribute("AcceptanceSourceScale", scale)
	model:SetAttribute("AcceptanceSourceToWorld", model:GetPivot())
	return model
end

local plaster = {
	Color3.fromRGB(226, 212, 193),
	Color3.fromRGB(241, 229, 198),
	Color3.fromRGB(211, 219, 209),
	Color3.fromRGB(219, 201, 187),
	Color3.fromRGB(235, 229, 213),
	Color3.fromRGB(205, 213, 216),
	Color3.fromRGB(222, 202, 177),
}
-- Only the named wall materials are tinted; window glazing, weathering maps and trim remain visible.
local tint: { [string]: { string } } = {
	Center_Merchant_Brick = { "F_01_00" },
	Center_Merchant_Corner = { "F_01_00" },
	Center_Stalinka_Avenue = { "F_01_00" },
	Center_Stalinka_Corner = { "F_01_00" },
	In_Soviet_Block_Apartment = { "F_03_00" },
	In_Soviet_Panel_House_Ussr = { "F_00_00" },
	In_House_Aparment_Russia = { "F_00_00", "F_00_01" },
	In_Russian_Soviet_Panel_House_Panelka = { "Object_9", "Object_10", "Object_11" },
	["panel-9-box"] = { "F_00_00", "F_01_00", "F_02_00", "F_03_00" },
	["panel-9-pivdennyy"] = { "F_00_00" },
	["panel-9-121"] = { "QA_Main_Surfaces_01", "QA_Main_Surfaces_02" },
	In_Soviet_Flats = {
		"QA_Main_Surfaces_01",
		"QA_Main_Surfaces_02",
		"QA_Main_Surfaces_03",
		"QA_Main_Surfaces_04",
	},
	["khrushchevka-small"] = { "Polish_AO_Body" },
	stalinka = { "F_00_00" },
}
local function tone(model: Model, source: string, index: number): number
	local changed = 0
	for _, name in tint[source] or {} do
		local p = model:FindFirstChild(name, true)
		if not p or not p:IsA("MeshPart") then
			continue
		end
		local sa = p:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			sa.Color = plaster[index]
		else
			p.Color = plaster[index]
		end
		changed += 1
	end
	if changed > 0 then
		model:SetAttribute("FacadeFinish", index)
	end
	return changed
end

function Buildings.finish(city: Instance, schedule: any): any
	assert(
		not game:GetService("RunService"):IsRunning() and city == workspace.City,
		"Требуется Workspace.City в Edit"
	)
	local report = { houses = 0, materials = 0, colors = {} }
	for _, r in schedule do
		if
			not r.streetName
			or r.zone == "Center"
			or r.protectedSource
			or r.name == "stalinka_083"
		then
			continue
		end
		local model = city[r.zone].CityV3:FindFirstChild(r.name)
		if not model or not model:IsA("Model") then
			continue
		end
		local count = tone(model, model:GetAttribute("PaletteSource"), r.tone)
		if count > 0 then
			report.houses += 1
			report.materials += count
			report.colors[tostring(r.tone)] = (report.colors[tostring(r.tone)] or 0) + 1
		end
	end
	return report
end

function Buildings.apply(city: Instance, palette: Instance, schedule: any, filters: any): any
	assert(
		not game:GetService("RunService"):IsRunning() and city == workspace.City,
		"Требуется Workspace.City в Edit"
	)
	local archive = Cleanup.archive()
	local stats = { converted = 0, changed = 0, houses = 0, service = 0, skipped = {} }
	for _, r in schedule do
		local zone = city:FindFirstChild(r.zone)
		local layer = zone and zone:FindFirstChild("CityV3")
		local old = layer and layer:FindFirstChild(r.name)
		if not old or not old:IsA("Model") or not old:GetAttribute("CityBuilding") then
			table.insert(stats.skipped, r.zone .. "/" .. r.name)
			continue
		end
		if
			r.zone == "Center"
			or old:GetAttribute("AcceptanceShell") == 1
				and (not r.new or old:GetAttribute("PaletteSource") == r.new)
		then
			continue
		end
		local model = old
		if r.new then
			assert(
				old:GetAttribute("PaletteSource") == r.source,
				"Участок изменён владельцем: " .. r.name
			)
			local out = Vector3.new(r.out[1], 0, r.out[2]).Unit
			local floor = 0.035
			local approach = old:FindFirstChild("Подход")
			if
				old:GetAttribute("AcceptanceShell") == 1
				and approach
				and approach:IsA("BasePart")
			then
				floor = approach.Position.Y + approach.Size.Y / 2
			end
			local edge = Vector3.new(r.door[1], floor, r.door[2]) - out * 1.75
			local foot = CFrame.fromMatrix(edge, Vector3.new(out.Z, 0, -out.X), UP, out)
			model = replacement(palette.Buildings, r.new, foot, r.turn, r.scale, filters)
			model.Name = old.Name
			for k, v in old:GetAttributes() do
				if model:GetAttribute(k) == nil then
					model:SetAttribute(k, v)
				end
			end
			for _, p in old:GetChildren() do
				if p.Name == "Подход" or p.Name == "Площадь управы" then
					p:Clone().Parent = model
				end
			end
			if r.portal == "Trolley" then
				-- Separate repair bays at the back of the large trolleybus works.
				local wing = replacement(
					palette.Buildings,
					"brick-yard-garage",
					foot * CFrame.new(-56, 0, -64),
					90,
					0.90,
					filters
				)
				wing.Name = "Ремонтные боксы"
				wing:SetAttribute("FacadeDetail", true)
				wing.Parent = model
			elseif r.portal == "Tram" then
				local wing = replacement(
					palette.Buildings,
					"In_Soviet_Electrical_Substation_Old",
					foot * CFrame.new(23, 0, -55),
					0,
					0.78,
					filters
				)
				wing.Name = "Тяговая подстанция"
				wing:SetAttribute("FacadeDetail", true)
				wing.Parent = model
			end
			Cleanup.put(old, archive)
			model.Parent = layer
			stats.converted += 1
			if r.title then
				stats.service += 1
			else
				stats.houses += 1
			end
		end
		if r.streetName and r.name ~= "stalinka_083" and not r.protectedSource then
			tone(model, model:GetAttribute("PaletteSource"), r.tone)
		end
		model:SetAttribute("StreetFront", r.road)
		model:SetAttribute("StreetSide", r.side)
		model:SetAttribute("StreetChainage", r.chain)
		model:SetAttribute("AcceptanceShell", 1)
		stats.changed += 1
	end
	return stats
end
return Buildings
