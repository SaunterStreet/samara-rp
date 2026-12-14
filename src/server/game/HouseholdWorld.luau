--!strict
local Players = game:GetService("Players")
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Rules = require(script.Parent.HouseholdRules)
local Art = require(game.ReplicatedStorage.Shared.civic.FurnitureArt)
local HomeScenery = require(script.Parent.HomeScenery)
local World = {}
local skins = {
	Dorm = { Color3.fromRGB(226, 211, 186), Color3.fromRGB(148, 108, 79) },
	Panel = { Color3.fromRGB(216, 224, 214), Color3.fromRGB(151, 113, 81) },
	Modern = { Color3.fromRGB(232, 231, 224), Color3.fromRGB(178, 144, 113) },
	House = { Color3.fromRGB(226, 209, 183), Color3.fromRGB(135, 95, 61) },
}
local function part(
	model: Instance,
	name: string,
	frame: CFrame,
	size: Vector3,
	colour: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = frame
	p.Color = colour
	p.Material = material
	p.Parent = model
	return p
end
local function prompt(parent: BasePart, key: string, handle: (Player) -> ())
	local p = Instance.new("ProximityPrompt")
	p.Name = key
	p.ActionText = Text.source("PX.Home." .. key)
	p.ObjectText = Text.source("PX.Home.Title")
	p.HoldDuration = 0
	p.MaxActivationDistance = 8
	p.RequiresLineOfSight = false
	p.Parent = parent
	p.Triggered:Connect(function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - parent.Position).Magnitude <= 10 then
			handle(player)
		end
	end)
end
function World.drawItem(room: any, item: any, lit: boolean)
	local def = Rules.Contents[item.Kind]
	local w, d = def.W, def.D
	if item.R % 2 == 1 then
		w, d = d, w
	end
	local x, z = (item.X + w / 2) * 2, (item.Z + d / 2) * 2
	local anchor = Instance.new("Model")
	anchor.Name = "Item_" .. item.Id
	anchor:PivotTo(room.base * CFrame.new(x, 0, z))
	anchor.Parent = room.model
	Art.draw(anchor, item.Kind, item.R, lit)
	-- The source sofa has projecting arms and the bed has a wider headboard.
	-- Fit the visible model inside the same cells reserved by the server.
	local bounds, size = anchor:GetBoundingBox()
	local offset = anchor:GetPivot():PointToObjectSpace(bounds.Position)
	local scale = math.min(
		1,
		(w - 0.02) / (size.X / 2 + math.abs(offset.X)),
		(d - 0.02) / (size.Z / 2 + math.abs(offset.Z))
	)
	if scale < 1 then
		anchor:ScaleTo(scale)
	end
	room.items[item.Id] =
		{ model = anchor, kind = item.Kind, x = item.X, z = item.Z, r = item.R, lit = lit }
end
function World.new(
	city: any,
	onDirectory: (Player) -> (),
	onBuild: (Player) -> (),
	canTravel: (Player) -> boolean
): any
	local folder = Instance.new("Folder")
	folder.Name = "PrivateHomes"
	folder.Parent = workspace
	local rooms, visits, slots, busy = {}, {}, {}, {}
	local api = {}
	function api.building(player: Player): string?
		local outsidePlot = api.estates and api.estates.nearDoor(player)
		if outsidePlot then
			return outsidePlot
		end
		local addr = player:GetAttribute("InteriorEntrancePosition")
		local id = player:GetAttribute("InteriorId")
		if id == "Stairwell" then
			-- The shared stairwell stands in for the porch's own apartment house.
			id = player:GetAttribute("StairwellHouse")
		end
		if visits[player] then
			return visits[player].building
		end
		if
			typeof(addr) ~= "Vector3"
			or type(id) ~= "string"
			or not (id == "Dormitory" or id:match("^Apartment") or id == "PrivateHouse")
		then
			return nil
		end
		return string.format("%s:%d:%d", id, math.round(addr.X), math.round(addr.Z))
	end
	function api.apartment(tier: string, origin: string): string?
		local target = (
			{ Dorm = "Dormitory", Panel = "ApartmentPanel", Modern = "ApartmentModern" }
		)[tier]
		if not target then
			return nil
		end
		local current = origin:match("^([^:]+)")
		if current == target or (tier == "Panel" and current == "ApartmentKhrushchev") then
			return origin
		end
		local doors = workspace:FindFirstChild("City") and workspace.City:FindFirstChild("Doors")
		if not doors then
			return origin
		end
		local at = api.estates.address(origin) or Vector3.zero
		local best, answer = math.huge, nil
		for _, d in doors:GetDescendants() do
			if d:IsA("BasePart") then
				local id = d:GetAttribute("InteriorId")
				if id == target or (tier == "Panel" and id == "ApartmentKhrushchev") then
					local dist = (d.Position - at).Magnitude
					if dist < best then
						answer = string.format(
							"%s:%d:%d",
							id,
							math.round(d.Position.X),
							math.round(d.Position.Z)
						)
						best = dist
					end
				end
			end
		end
		return answer
	end
	function api.owner(player: Player): number?
		return visits[player] and visits[player].uid
	end
	function api.inUse(uid: number): boolean
		return rooms[uid] ~= nil
	end
	function api.sync(uid: number, home: any)
		local room = rooms[uid]
		if not room then
			return
		end
		HomeScenery.apply(room, home)
		local present = {}
		local lamps = 0
		for _, item in home.Items do
			if item.Kind == "Lamp" then
				lamps += 1
			end
			local lit = item.Kind == "Lamp" and lamps <= 3
			present[item.Id] = true
			local last = room.items[item.Id]
			if
				not last
				or last.x ~= item.X
				or last.z ~= item.Z
				or last.r ~= item.R
				or last.kind ~= item.Kind
				or last.lit ~= lit
			then
				if last then
					last.model:Destroy()
				end
				World.drawItem(room, item, lit)
			end
		end
		for id, last in room.items do
			if not present[id] then
				last.model:Destroy()
				room.items[id] = nil
			end
		end
	end
	local function release(player: Player)
		local v = visits[player]
		if not v then
			return
		end
		visits[player] = nil
		player:SetAttribute("HomeOwnerId", nil)
		local room = rooms[v.uid]
		room.count -= 1
		if room.count == 0 then
			rooms[v.uid] = nil
			slots[room.slot] = nil
			room.model:Destroy()
		end
	end
	function api.exit(player: Player): boolean
		local v = visits[player]
		local char = player.Character
		if not v or busy[player] or not char or not canTravel(player) then
			return false
		end
		busy[player] = true
		pcall(player.RequestStreamAroundAsync, player, v.back.Position, 3)
		if visits[player] == v and player.Character == char and canTravel(player) then
			char:PivotTo(v.back)
			player:SetAttribute("InteriorId", v.old)
			player:SetAttribute("InteriorEntrancePosition", v.outside)
			release(player)
		end
		busy[player] = nil
		return visits[player] == nil
	end
	city.exitPrivateHome = api.exit
	local function create(uid: number, home: any): any
		local slot = 1
		while slots[slot] do
			slot += 1
		end
		slots[slot] = true
		-- Isolate occupied rooms across several configured streaming diameters.
		local spacing = 4096
		local base = CFrame.new(
			13000 + slot % 16 * spacing,
			-250 - math.floor(slot / 256) * spacing,
			12000 + math.floor(slot / 16) % 16 * spacing
		)
		local m = Instance.new("Model")
		m.Name = "Home_" .. uid
		m:SetAttribute("HomeTier", home.Tier)
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		local r = Rules.Radius[home.Tier] * 2
		local skin = skins[home.Tier]
		local h = 13
		local function box(n, x, y, z, w, t, d, color, mat)
			return part(m, n, base * CFrame.new(x, y, z), Vector3.new(w, t, d), color, mat)
		end
		local depth = 11
		box(
			"Floor",
			0,
			-0.35,
			-depth / 2,
			r * 2,
			0.7,
			r * 2 + depth,
			skin[2],
			Enum.Material.WoodPlanks
		)
		box(
			"Ceiling",
			0,
			h,
			-depth / 2,
			r * 2,
			0.4,
			r * 2 + depth,
			Color3.fromRGB(218, 212, 199),
			Enum.Material.Plaster
		)
		local fixture = box(
			"CeilingShade",
			0,
			h - 0.32,
			-2,
			2.6,
			0.36,
			2.6,
			Color3.fromRGB(252, 233, 200),
			Enum.Material.Neon
		)
		fixture.CanCollide = false
		local light = Instance.new("PointLight")
		light.Range = math.min(36, r * 1.8)
		light.Color, light.Brightness, light.Shadows = Color3.fromRGB(255, 242, 225), 0.58, false
		light.Parent = fixture
		for _, side in { -1, 1 } do
			box(
				"SideWall",
				side * r,
				h / 2,
				-depth / 2,
				0.5,
				h,
				r * 2 + depth,
				skin[1],
				Enum.Material.Plaster
			)
			box(
				"Skirting",
				side * (r - 0.30),
				0.25,
				-depth / 2,
				0.14,
				0.5,
				r * 2 + depth,
				skin[2],
				Enum.Material.Wood
			)
		end
		HomeScenery.build(m, base, r, h, depth, skin[1], box)
		box("EntranceWall", 0, h / 2, r, r * 2, h, 0.5, skin[1], Enum.Material.Plaster)
		local door = box(
			"FrontDoor",
			0,
			4.1,
			r - 0.37,
			4.2,
			8.2,
			0.35,
			Color3.fromRGB(130, 90, 67),
			Enum.Material.Wood
		)
		box(
			"Handle",
			1.45,
			3.7,
			r - 0.7,
			0.35,
			0.65,
			0.35,
			Color3.fromRGB(185, 172, 146),
			Enum.Material.Metal
		)
		local control = box(
			"Doorphone",
			-5.5,
			4.2,
			r - 0.45,
			1.3,
			2,
			0.4,
			Color3.fromRGB(69, 100, 97),
			Enum.Material.Metal
		)
		prompt(door, "Exit", function(p)
			if api.owner(p) == uid then
				api.exit(p)
			end
		end)
		prompt(control, "Decorate", function(p)
			if api.owner(p) == uid and p.UserId == uid then
				onBuild(p)
			end
		end)
		m.Parent = folder
		-- Occupied furniture cells end at -r. The clear apron in the new alcove is never sold.
		local spawn = base:PointToWorldSpace(Vector3.new(-4.2, 3, -r - 1.40))
		local focus = base:PointToWorldSpace(Vector3.new(0, 4.5, -r - depth + 1))
		local room = {
			model = m,
			base = base,
			arrival = CFrame.lookAt(spawn, Vector3.new(focus.X, spawn.Y, focus.Z)),
			focus = focus,
			slot = slot,
			items = {},
			count = 0,
		}
		rooms[uid] = room
		api.sync(uid, home)
		return room
	end
	function api.enter(
		p: Player,
		uid: number,
		home: any,
		recheck: () -> boolean
	): (boolean, string, any?)
		if busy[p] or visits[p] or not canTravel(p) or not p.Character then
			return false, "Unavailable", nil
		end
		local char = p.Character
		local root = char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return false, "Unavailable", nil
		end
		local room = rooms[uid] or create(uid, home)
		room.count += 1
		busy[p] = true
		local old = p:GetAttribute("InteriorId")
		local outside = p:GetAttribute("InteriorEntrancePosition")
		local back = char:GetPivot()
		pcall(p.RequestStreamAroundAsync, p, room.arrival.Position, 4)
		if
			p.Parent ~= Players
			or p.Character ~= char
			or (root.Position - back.Position).Magnitude > 12
			or p:GetAttribute("InteriorId") ~= old
			or not canTravel(p)
			or not recheck()
		then
			busy[p] = nil
			room.count -= 1
			if room.count == 0 then
				rooms[uid] = nil
				slots[room.slot] = nil
				room.model:Destroy()
			end
			return false, "Unavailable", nil
		end
		visits[p] =
			{ uid = uid, back = back, old = old, outside = outside, building = home.Building }
		p:SetAttribute("HomeOwnerId", uid)
		p:SetAttribute("InteriorId", "PlayerHome")
		p:SetAttribute("InteriorEntrancePosition", outside or back.Position)
		char:PivotTo(room.arrival)
		busy[p] = nil
		return true, "Entered", { arrival = room.arrival, focus = room.focus }
	end
	local function watch(p: Player)
		p.CharacterRemoving:Connect(function()
			release(p)
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(release)
	local interiors = workspace:FindFirstChild("Interiors")
	if interiors then
		for _, room in interiors:GetChildren() do
			if
				room:IsA("Model")
				and (
					room.Name == "Dormitory"
					or room.Name:match("^Apartment")
					or room.Name == "PrivateHouse"
					or room.Name == "Stairwell"
				)
			then
				local spawn = room:FindFirstChild("SpawnIn", true)
				local anchor = room:FindFirstChild("DirectoryAnchor", true)
				if spawn and spawn:IsA("BasePart") then
					local board = part(
						room,
						"HouseDirectory",
						if anchor and anchor:IsA("BasePart")
							then anchor.CFrame
							else spawn.CFrame * CFrame.new(4, 1.5, 0),
						Vector3.new(0.45, 2.4, 1.6),
						Color3.fromRGB(88, 116, 104),
						Enum.Material.Wood
					)
					board.CanCollide = false
					prompt(board, "Directory", function(p)
						if api.building(p) then
							onDirectory(p)
						end
					end)
				end
			end
		end
	end
	return api
end
return World
