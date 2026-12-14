--!strict
-- Edit installer. Original image maps stay on their source surfaces.
local Collection = game:GetService("CollectionService")
local Http = game:GetService("HttpService")
local LampPlacement = require(script.Parent.StreetlightPlacement)
local Patterns = require(script.Parent.FacadePatterns)
local M = {}
local concrete, plaster, stone =
	Enum.Material.Concrete, Enum.Material.Plaster, Enum.Material.Limestone
local brick, metal, wood = Enum.Material.Brick, Enum.Material.Metal, Enum.Material.WoodPlanks
local finishes: { [string]: { [number]: Enum.Material } } = {
	Center_Merchant_Brick = {
		[0] = brick,
		[1] = stone,
		[2] = concrete,
		[3] = metal,
		[4] = concrete,
	},
	Center_Merchant_Corner = {
		[0] = concrete,
		[1] = plaster,
		[2] = metal,
		[3] = stone,
		[4] = plaster,
	},
	Center_Stalinka_Avenue = {
		[0] = concrete,
		[1] = plaster,
		[2] = metal,
		[3] = stone,
		[4] = plaster,
	},
	Center_Stalinka_Corner = {
		[0] = concrete,
		[1] = plaster,
		[2] = metal,
		[3] = stone,
		[4] = plaster,
	},
	Night_school_Sand = { [0] = concrete, [1] = brick, [2] = metal, [3] = stone, [4] = plaster },
	Factory_Workshop = { [0] = brick, [4] = concrete, [5] = metal, [6] = metal },
	Night_metal_garage = {
		[0] = metal,
		[1] = metal,
		[2] = metal,
		[3] = metal,
		[4] = metal,
		[5] = wood,
	},
	Night_site_cabin = {
		[0] = metal,
		[1] = metal,
		[2] = stone,
		[5] = metal,
		[6] = wood,
		[7] = metal,
		[8] = metal,
		[17] = metal,
		[18] = metal,
	},
	Night_house_brick = { [0] = brick, [1] = metal, [2] = concrete },
	Night_house_wood_gable_Sand = { [0] = wood, [3] = metal },
	Night_house_wood_old = { [0] = metal, [2] = wood },
	Night_house_wood_ornate = { [1] = metal, [4] = metal, [7] = wood },
	Night_house_dacha_Sage = { [2] = wood, [4] = metal },
	In_Soviet_Summer_Cottage_Dacha = { [2] = wood, [4] = metal },
	Night_brick_country_house = { [0] = brick, [1] = plaster, [5] = concrete },
	In_House_Aparment_Russia = {
		[0] = concrete,
		[4] = plaster,
		[5] = plaster,
		[7] = concrete,
		[10] = concrete,
		[12] = plaster,
		[13] = metal,
		[14] = plaster,
	},
	In_Soviet_Block_Apartment = { [7] = concrete },
	Night_warehouse = { [0] = metal, [2] = concrete },
	["panel-9-box"] = { [0] = concrete, [1] = concrete, [2] = concrete, [3] = concrete },
	["panel-9-pivdennyy"] = { [0] = concrete },
	GasStation_Lakoil = { [1] = concrete },
}
finishes.Center_Cafe, finishes.Center_Market =
	finishes.Center_Merchant_Brick, finishes.Center_Merchant_Brick
finishes.Center_Police =
	{ [0] = plaster, [1] = brick, [2] = stone, [3] = concrete, [4] = metal, [5] = concrete }
finishes.Center_Mall = { [0] = stone, [1] = concrete, [2] = concrete, [3] = metal }
finishes.Center_Hospital = { [0] = stone, [1] = concrete, [2] = concrete, [3] = plaster }
local panelParts = {
	Object_9 = concrete,
	Object_10 = concrete,
	Object_11 = concrete,
	Object_2 = plaster,
	Object_5 = concrete,
	Object_12 = plaster,
	Object_13 = plaster,
	Object_7 = metal,
}
local signSlots = {
	Center_Merchant_Corner = 10,
	Center_Stalinka_Avenue = 10,
	Center_Stalinka_Corner = 9,
	Center_Merchant_Brick = 8,
	Center_Cafe = 10,
	Center_Market = 10,
	Center_Mall = 9,
	Center_Hospital = 9,
	Center_Police = 10,
	Night_school_Sand = 10,
	Factory_Workshop = 7,
}
local tones = {
	Color3.fromRGB(208, 192, 169),
	Color3.fromRGB(212, 197, 181),
	Color3.fromRGB(193, 196, 182),
	Color3.fromRGB(201, 190, 172),
	Color3.fromRGB(194, 181, 169),
	Color3.fromRGB(201, 192, 184),
}
local zinc = {
	Color3.fromRGB(134, 145, 142),
	Color3.fromRGB(150, 156, 157),
	Color3.fromRGB(136, 149, 149),
	Color3.fromRGB(155, 154, 143),
}
local function mapped(p: MeshPart): boolean
	return p.MaterialVariant ~= ""
		or p.TextureID ~= ""
		or p:FindFirstChildWhichIsA("SurfaceAppearance") ~= nil
		or p:FindFirstChildWhichIsA("Decal") ~= nil
		or p:FindFirstChildWhichIsA("SurfaceGui") ~= nil
end
local function resolve(src: string, p: MeshPart, slot: number?): Enum.Material?
	local n = p.Name
	if src == "In_Russian_Soviet_Panel_House_Panelka" then
		return panelParts[n]
	end
	if src == "In_Nine_Story_Building_Of_The_Post_Soviet" then
		if n:match("^Photo_Facade_") or n:find("concrate", 1, true) then
			return concrete
		end
		if n:find("green_metal", 1, true) then
			return metal
		end
		if n:find("wood", 1, true) then
			return wood
		end
	end
	if n == "Substation_Shell" then
		return brick
	end
	if n == "Stoop" then
		return concrete
	end
	local slots = finishes[src]
	return if slots and slot then slots[slot] else nil
end
local function shade(
	src: string,
	p: MeshPart,
	slot: number?,
	mat: Enum.Material,
	original: Color3,
	tone: Color3,
	i: number
): Color3
	if src == "In_Russian_Soviet_Panel_House_Panelka" then
		-- The 0.17-stud front raycast isolates Object_9 as the continuous joint grid.
		-- Its original bright edges read as gaps; retain the mesh and recess its tone.
		if p.Name == "Object_9" then
			return tone:Lerp(Color3.fromRGB(153, 145, 135), 0.24)
		end
		if p.Name == "Object_10" or p.Name == "Object_11" then
			return tone:Lerp(original, 0.23)
		end
	end
	if src == "Night_metal_garage" and (slot == 1 or slot == 2 or slot == 3 or slot == 4) then
		return if slot == 3
			then zinc[i % #zinc + 1]:Lerp(Color3.fromRGB(82, 91, 94), 0.33)
			else zinc[i % #zinc + 1]:Lerp(original, 0.2)
	end
	if src == "Night_site_cabin" and mat == metal then
		return zinc[i % #zinc + 1]:Lerp(original, 0.32)
	end
	if mat == metal or mat == wood then
		return original
	end
	local _, s, v = original:ToHSV()
	if v < 0.26 or s > 0.55 then
		return original
	end
	if mat == brick and s < 0.14 then
		return Color3.fromRGB(176, 141, 115):Lerp(tone, 0.34)
	end
	return original:Lerp(tone, if s < 0.08 and v > 0.9 then 0.53 else 0.28)
end
local function seed(model: Model): number
	local pos = model:GetPivot().Position
	local name = model.Name
	local h = math.abs(math.round(pos.X) * 17 + math.round(pos.Z) * 31)
	for i = 1, #name do
		h = (h * 37 + string.byte(name, i)) % 2147483647
	end
	return h
end
local function windows(part: MeshPart, rng: Random): number
	local cells = Patterns[part.MeshId]
	if not cells or #cells == 0 then
		return 0
	end
	local pool = table.clone(cells)
	for i = #pool, 2, -1 do
		local j = rng:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local selected = {}
	for i = 1, math.min(8, math.max(1, math.round(#pool * 0.29))) do
		local cell = table.clone(pool[i])
		cell[10] = rng:NextInteger(1, 4)
		table.insert(selected, cell)
	end
	part:SetAttribute("EveningPanes", Http:JSONEncode(selected))
	Collection:AddTag(part, "SamaraHomeGlazing")
	return #selected
end
local function inset(model: Model, index: number, loc: Vector3, size: Vector3, color: Color3)
	local name = "PanelJointBacking_" .. tostring(index)
	local prev = model:FindFirstChild(name)
	local p: Part
	if prev then
		assert(
			prev:IsA("Part") and prev:GetAttribute("FacadeJointBacking") == true,
			"Reserved backing name " .. prev:GetFullName()
		)
		p = prev
	else
		p = Instance.new("Part")
	end
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
		name, true, false, false, false, false
	p:SetAttribute("FacadeJointBacking", true)
	p.Size, p.CFrame, p.Material, p.Color =
		size, model:GetPivot() * CFrame.new(loc), concrete, color
	p.Parent = model
end
local function backed(model: Model, src: string, col: Color3): number
	-- Confirmed horizontal interior slit on the nine-storey house and four
	-- narrow gaps behind the apartment facades. Backing sits inside the shell.
	local pts
	local scale
	if src == "In_Nine_Story_Building_Of_The_Post_Soviet" then
		scale = model:GetScale() / 3.39535713
		pts = { { 13.394, 7.138, 0, 10.983, 0.38, 0.14 } }
	elseif src == "In_House_Aparment_Russia" then
		scale = model:GetScale() / 3.57142854
		pts = {
			{ -49.507, 51.662, 0, 0.38, 6.802, 0.14 },
			{ 0, 40.911, 24.892, 0.14, 5.406, 0.38 },
			{ 0, 51.104, 24.892, 0.14, 5.685, 0.38 },
			{ 0, 72.327, -27.409, 0.14, 6.802, 0.38 },
		}
	else
		return 0
	end
	for i, r in pts do
		inset(
			model,
			i,
			Vector3.new(r[1], r[2], r[3]) * scale,
			Vector3.new(r[4], r[5], r[6]) * scale,
			col
		)
	end
	return #pts
end
local function apply(city: Instance, dry: boolean)
	local counts = {
		buildings = 0,
		meshes = 0,
		protectedMaps = 0,
		finished = 0,
		panes = 0,
		glazing = 0,
		signs = 0,
		profiled = 0,
		backings = 0,
	}
	for _, district in city:GetChildren() do
		if district.Name == "Center" or district.Name == "ClaudeFix" then
			continue
		end
		local folder = district:FindFirstChild("CityV3")
		if folder then
			for _, model in folder:GetChildren() do
				if not model:IsA("Model") or model:GetAttribute("CityBuilding") ~= true then
					continue
				end
				local src = model:GetAttribute("PaletteSource")
				if typeof(src) ~= "string" then
					continue
				end
				counts.buildings += 1
				local ix = seed(model)
				local tone = tones[ix % #tones + 1]
				for _, p in model:GetChildren() do
					if not p:IsA("MeshPart") then
						continue
					end
					counts.meshes += 1
					local slot = tonumber(string.match(p.Name, "^F_(%d+)_"))
					local mat = resolve(src, p, slot)
					if mapped(p) then
						counts.protectedMaps += 1
					elseif mat and p.Transparency == 0 then
						counts.finished += 1
						if not dry then
							local base = p:GetAttribute("FacadeBaseColor")
							if typeof(base) ~= "Color3" then
								base = p.Color
								p:SetAttribute("FacadeBaseColor", base)
							end
							p.Material, p.Color = mat, shade(src, p, slot, mat, base, tone, ix)
						end
					end
					if Patterns[p.MeshId] then
						counts.glazing += 1
						local size =
							math.min(8, math.max(1, math.round(#Patterns[p.MeshId] * 0.29)))
						counts.panes += if dry
							then size
							else windows(p, Random.new(ix + (slot or 0)))
					end
					if slot and signSlots[src] and slot >= signSlots[src] then
						counts.signs += 1
						if not dry then
							Collection:AddTag(p, "SamaraEveningSign")
						end
					end
					if
						p.MeshId == "rbxassetid://80609548720446"
						and src == "Night_metal_garage"
					then
						counts.profiled += 1
						if not dry then
							p:SetAttribute("SheetRoot", p.CFrame:ToObjectSpace(model:GetPivot()))
							p:SetAttribute("SheetScale", model:GetScale() / 3.57142854)
							Collection:AddTag(p, "SamaraSheetMetal")
						end
					end
				end
				if not dry then
					counts.backings += backed(model, src, tone)
				else
					counts.backings += if src == "In_House_Aparment_Russia"
						then 4
						elseif src == "In_Nine_Story_Building_Of_The_Post_Soviet" then 1
						else 0
				end
			end
		end
		for _, g in district:GetDescendants() do
			if
				g:IsA("SurfaceGui")
				and g.Parent
				and (
					g.Name == "ShopLettering"
					or g.Name == "CivicFascia"
					or g.Parent.Name == "FunctionSign"
					or g.Name == "Реклама"
				)
			then
				counts.signs += 1
				if not dry then
					Collection:AddTag(g, "SamaraEveningSign")
				end
			end
		end
	end
	counts.lamps = LampPlacement.apply(city, dry)
	return counts
end
function M.inspect(city: Instance)
	return apply(city, true)
end
function M.install(city: Instance, _palette: Instance?)
	assert(
		game:GetService("RunService"):IsStudio() and not game:GetService("RunService"):IsRunning(),
		"Run facade installation in Edit"
	)
	return apply(city, false)
end
return M
