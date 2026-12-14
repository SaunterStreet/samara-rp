--!strict
local Replicated = game:GetService("ReplicatedStorage")
local Storage = game:GetService("ServerStorage")
local Text = require(Replicated.Shared.localization.Text)
local Rules = require(script.Parent.HouseholdRules)
local Registry = require(script.Parent.HousePlotRegistry)
local Bay = require(script.Parent.HomeGarageBay)
local Rural = require(script.Parent.RuralHouseStreet)
local F, V = CFrame.new, Vector3.new
local M = Enum.Material
local World = {}
local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
local function part(
	p: Instance,
	n: string,
	cf: CFrame,
	s: Vector3,
	c: Color3,
	m: Enum.Material
): Part
	local b = Instance.new("Part")
	b.Name, b.Anchored, b.Size, b.CFrame, b.Color, b.Material, b.CanTouch, b.CanCollide, b.Parent =
		n, true, s, cf, c, m, false, false, p
	return b
end
local function pin(p: Instance, n: string, cf: CFrame): Part
	local b = part(p, n, cf, V(0.3, 0.3, 0.3), Color3.new(1, 1, 1), M.SmoothPlastic)
	b.CanQuery, b.CastShadow, b.Transparency = false, false, 1
	return b
end
local function near(p: Player, center: Vector3, range: number): boolean
	local char = p.Character
	local r = char and char:FindFirstChild("HumanoidRootPart")
	local h = char and char:FindFirstChildOfClass("Humanoid")
	return r ~= nil
		and r:IsA("BasePart")
		and h ~= nil
		and h.Health > 0
		and h.SeatPart == nil
		and p:GetAttribute("InteriorId") == nil
		and (r.Position - center).Magnitude <= range
end
local function prompt(p: BasePart, name: string, text: string, run: (Player) -> (), owner: number?)
	local q = Instance.new("ProximityPrompt")
	if owner then
		q:SetAttribute("PromptOwnerId", owner)
	end
	q.Name, q.ActionText, q.RequiresLineOfSight, q.MaxActivationDistance, q.Parent =
		name, Text.source(text), false, 8, p
	q.Triggered:Connect(function(pl)
		if near(pl, p.Position, 10) then
			run(pl)
		end
	end)
end
local function location(marker: BasePart, name: string): CFrame
	local ref = marker:FindFirstChild(name)
	assert(ref and ref:IsA("Attachment"), "Estate attachment missing: " .. name)
	return ref.WorldCFrame
end
local function gardenItem(root: Instance, kind: string, cf: CFrame)
	local wood = Color3.fromRGB(153, 109, 71)
	local green = Color3.fromRGB(82, 124, 82)
	local function box(n, x, y, z, w, h, d, col, mat)
		return part(root, n, cf * F(x, y, z), V(w, h, d), col, mat)
	end
	if kind == "Flowers" or kind == "VegetableBed" then
		box("Bed", 0, 0.16, 0, 3.3, 0.34, 2.9, Color3.fromRGB(103, 73, 50), M.Ground)
		for _, x in { -1.66, 1.66 } do
			box("Edging", x, 0.3, 0, 0.16, 0.57, 3.1, wood, M.Wood)
		end
		for i = 1, 6 do
			local x = (i % 3 - 1) * 0.87
			local z = if i > 3 then 0.69 else -0.65
			local leaf = box("Leaf", x, 0.54, z, 0.69, 0.75, 0.75, green, M.Grass)
			leaf.Shape = Enum.PartType.Ball
			if kind == "Flowers" then
				local bloom = box(
					"Flower",
					x,
					0.89,
					z,
					0.51,
					0.32,
					0.56,
					if i % 2 == 0
						then Color3.fromRGB(216, 150, 80)
						else Color3.fromRGB(196, 104, 111),
					M.SmoothPlastic
				)
				bloom.Shape = Enum.PartType.Ball
			end
		end
	elseif kind == "OrchardTree" then
		box("Stem", 0, 2.15, 0, 0.4, 4.3, 0.39, wood, M.Wood)
		for i = 1, 4 do
			local a = i * 1.63
			local leaf = box(
				"Crown",
				math.cos(a) * 0.65,
				4 + i % 2 * 0.8,
				math.sin(a) * 0.69,
				2.7,
				2.6,
				2.5,
				green,
				M.Grass
			)
			leaf.Shape = Enum.PartType.Ball
		end
		for _, x in { -1, 1 } do
			local fruit = box(
				"Apple",
				x,
				3.94,
				-0.9,
				0.34,
				0.38,
				0.34,
				Color3.fromRGB(177, 80, 59),
				M.SmoothPlastic
			)
			fruit.Shape = Enum.PartType.Ball
		end
	else
		local tableKind = kind == "PicnicTable"
		box(
			"Top",
			0,
			if tableKind then 2.45 else 1.35,
			0,
			3.6,
			0.23,
			if tableKind then 2.2 else 1.29,
			wood,
			M.WoodPlanks
		)
		for _, x in { -1.3, 1.3 } do
			box(
				"Trestle",
				x,
				if tableKind then 1.21 else 0.67,
				0,
				0.28,
				if tableKind then 2.42 else 1.34,
				1.23,
				green,
				M.Metal
			)
		end
		if not tableKind then
			box("Back", 0, 2.10, 0.57, 3.6, 1.13, 0.17, wood, M.WoodPlanks)
		end
	end
end
function World.new(_city: any, ownerDirectory: (Player) -> (), ownerGarden: (Player) -> ()): any
	local cityRoot = workspace:FindFirstChild("City")
	local markers = cityRoot and cityRoot:FindFirstChild("Markers")
	local plots = markers and markers:FindFirstChild("HomePlots")
	local garages = if markers
		then markers:FindFirstChild("HomeGarage") or folder(markers, "HomeGarage")
		else nil
	local empty = if cityRoot then folder(cityRoot, "OccupiedHomePlots") else nil
	local memory = folder(Storage, "OccupiedGardenDetails")
	local sites, byId, occupied = {}, {}, {}
	if plots then
		for _, p in plots:GetChildren() do
			if p:IsA("BasePart") and Registry.availableAddress(p.Name) then
				table.insert(sites, p.Name)
				byId[p.Name] = p
			end
		end
	end
	table.sort(sites)
	local api = { sites = sites }
	local leases = Registry.assignments(sites)
	local street = Rural.new(cityRoot, plots)
	function api.address(building: string): Vector3?
		local site = byId[building:match("^Plot:(.+)$") or ""]
		if site then
			return site.Position
		end
		local x, z = building:match("^[^:]+:(%-?%d+):(%-?%d+)$")
		return if x and z then V(tonumber(x) or 0, 0, tonumber(z) or 0) else nil
	end
	function api.nearDoor(pl: Player): string?
		for _, r in occupied do
			if near(pl, r.site.Position, 11) then
				return "Plot:" .. r.preferred
			end
		end
		return nil
	end
	function api.atDoor(pl: Player, uid: number): boolean
		local r = occupied[uid]
		return r ~= nil and near(pl, r.site.Position, 11)
	end
	function api.currentAddress(uid: number, home: any): Vector3?
		local r = occupied[uid]
		return if r and home.Tier == "House" then r.site.Position else api.address(home.Building)
	end
	function api.streetNumber(uid: number): string?
		local r = occupied[uid]
		return if r then r.site.Name else nil
	end
	function api.nearGarden(pl: Player): boolean
		local r = occupied[pl.UserId]
		return r ~= nil and near(pl, r.garden.Position, 13)
	end
	function api.release(uid: number)
		local r = occupied[uid]
		if not r then
			return
		end
		occupied[uid] = nil
		leases.release(uid)
		for instance, parent in r.original do
			if parent.Parent then
				instance.Parent = parent
			end
		end
		r.marker:Destroy()
		r.model:Destroy()
		r.storage:Destroy()
		if r.extension then
			r.extension:Destroy()
			street.release(r.site.Name)
		end
	end
	local function trim(r: any)
		local built = cityRoot and cityRoot:FindFirstChild("WaterfrontVillage")
		local main = nil
		if built then
			for _, district in built:GetChildren() do
				local match = district:FindFirstChild(r.site:GetAttribute("LotModel"))
				if match and match:GetAttribute("FencePanels") then
					main = match
					break
				end
			end
		end
		if not main then
			return
		end
		local areas = {
			{ location(r.site, "Garage"), 13.9, 22.4 },
			{ location(r.site, "Garden"), 9.5, 13.5 },
			{ location(r.site, "Drive"), 10.3, r.site:GetAttribute("LaneDepth") },
		}
		for _, obj in main:GetChildren() do
			local box, size
			if obj:IsA("Model") then
				box, size = obj:GetBoundingBox()
			elseif obj:IsA("BasePart") then
				box, size = obj.CFrame, obj.Size
			else
				continue
			end
			for _, area in areas do
				local f = area[1]
				local pos = f:PointToObjectSpace(box.Position)
				local w = math.abs(f.RightVector:Dot(box.RightVector)) * size.X
					+ math.abs(f.RightVector:Dot(box.ZVector)) * size.Z
				local d = math.abs(f.ZVector:Dot(box.RightVector)) * size.X
					+ math.abs(f.ZVector:Dot(box.ZVector)) * size.Z
				if math.abs(pos.X) < (area[2] + w) / 2 and math.abs(pos.Z) < (area[3] + d) / 2 then
					r.original[obj] = main
					obj.Parent = r.storage
					break
				end
			end
		end
	end
	local function create(pl: Player, site: BasePart, preferred: string, extension: Model?): any
		if not empty or not garages then
			return nil
		end
		local uid = pl.UserId
		local model = Instance.new("Model")
		model.Name = site.Name
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local base = location(site, "Garage")
		local garden = location(site, "Garden")
		local garageSource = Storage:FindFirstChild("EstateGarageSource")
		if not garageSource or not garageSource:IsA("Model") then
			return nil
		end
		local garage = garageSource:Clone()
		garage.Name = "Garage"
		local b, s = garage:GetBoundingBox()
		garage:PivotTo(base * F(0, s.Y / 2, 0) * b:ToObjectSpace(garage:GetPivot()))
		garage.Parent = model
		local gp = pin(model, "GardenDesk", garden * F(0, 1.9, -6))
		prompt(gp, "ArrangeGarden", "Estate.Garden", function(visitor)
			if visitor == pl then
				ownerGarden(pl)
			end
		end, uid)
		local door = pin(model, "HouseDoor", site.CFrame * F(0, 2.3, 0))
		prompt(door, "HomeDirectory", "PX.Home.Directory", ownerDirectory)
		local gm = pin(model, site.Name, base * F(5, 2.3, 12.3))
		gm:SetAttribute("HomeId", preferred)
		gm:SetAttribute("OwnerUserId", uid)
		local r = {
			site = site,
			preferred = preferred,
			extension = extension,
			model = model,
			marker = gm,
			garden = garden,
			original = {},
			storage = folder(memory, site.Name),
			revision = -1,
		}
		if not extension then
			trim(r)
		end
		model.Parent = empty
		local destination =
			Bay.choose(location(site, "VehicleBay"), site:GetAttribute("LaneDepth"), base)
		if destination then
			local bay = Instance.new("Attachment")
			bay.Name, bay.CFrame, bay.Parent =
				"VehicleBay", gm.CFrame:ToObjectSpace(destination), gm
			gm.Parent = garages
		end
		occupied[uid] = r
		return r
	end
	function api.sync(pl: Player, home: any)
		local uid = pl.UserId
		if not home.PlotId or home.Tier ~= "House" or not Rules.active(home, os.time()) then
			api.release(uid)
			return
		end
		local r = occupied[uid]
		if r and r.preferred ~= home.PlotId then
			api.release(uid)
			r = nil
		end
		if not r then
			local actual = leases.claim(uid, home.PlotId)
			local site, extension = byId[actual], nil
			if not site then
				site, extension = street.create(actual)
			end
			if site then
				r = create(pl, site, home.PlotId, extension)
			end
			if not r then
				leases.release(uid)
				if extension then
					extension:Destroy()
					street.release(actual)
				end
			end
		end
		if not r or r.revision == home.Revision then
			return
		end
		r.revision = home.Revision
		for slot = 1, Rules.GardenSlots do
			local item = home.Garden and home.Garden[tostring(slot)]
			local n = "GardenItem" .. slot
			local old = r.model:FindFirstChild(n)
			if
				old
				and (
					not item
					or old:GetAttribute("Kind") ~= item.Kind
					or old:GetAttribute("Turn") ~= item.R
				)
			then
				old:Destroy()
				old = nil
			end
			if item and not old then
				local group = Instance.new("Model")
				group.Name = n
				group:SetAttribute("Kind", item.Kind)
				group:SetAttribute("Turn", item.R)
				local x = if slot % 2 == 1 then -2.16 else 2.16
				local z = (math.ceil(slot / 2) - 2) * 4.05
				gardenItem(
					group,
					item.Kind,
					r.garden * F(x, 0, z) * CFrame.Angles(0, item.R * math.pi / 2, 0)
				)
				group.Parent = r.model
			end
		end
	end
	return api
end
return World
