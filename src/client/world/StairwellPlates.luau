--!strict
-- The stairwell is one shared nine-storey room. On this client it becomes the house
-- the local player walked into: the building's own number of floors (upper storeys are
-- hidden and closed off locally), its paint, tiles and doors, its flat numbers and the
-- entrance plaque. The courier's target door is outlined.
local Players = game:GetService("Players")
local Replicated = game:GetService("ReplicatedStorage")
local Stairwell = require(Replicated.Shared.world.Stairwell)
local L10n = require(Replicated.Shared.localization.Text)
local Plates = {}

local H = Stairwell.LevelHeight
local KEEP = { Wall = true, Ceiling = true }
local LAMP = { LampShade = true, LampCord = true }
local FLOORS = { Landing = true, MidLanding = true, GroundFloor = true }

type Saved = {
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	transparency: number,
	collide: boolean,
	query: boolean,
}

function Plates.start(): () -> ()
	local player = Players.LocalPlayer
	local glow = Instance.new("Highlight")
	glow.Name = "DeliveryDoor"
	glow.FillColor, glow.FillTransparency = Color3.fromRGB(74, 222, 156), 0.75
	glow.OutlineColor, glow.OutlineTransparency = Color3.fromRGB(74, 222, 156), 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	local saved: { [BasePart]: Saved } = {}
	local prompts: { [ProximityPrompt]: boolean } = {}
	local lights: { [Light]: boolean } = {}
	local localParts: { Instance } = {}
	-- The stairwell is narrow: keep the camera between its walls while inside.
	local zoom: number? = nil
	local function closeCamera(inside: boolean)
		if inside and not zoom then
			zoom = player.CameraMaxZoomDistance
			player.CameraMaxZoomDistance = math.min(zoom, 7)
		elseif not inside and zoom then
			player.CameraMaxZoomDistance = zoom
			zoom = nil
		end
	end

	local function save(part: BasePart)
		if not saved[part] then
			saved[part] = {
				cframe = part.CFrame,
				size = part.Size,
				color = part.Color,
				transparency = part.Transparency,
				collide = part.CanCollide,
				query = part.CanQuery,
			}
		end
	end
	local function restore()
		for part, s in saved do
			if part.Parent then
				part.CFrame, part.Size, part.Color = s.cframe, s.size, s.color
				part.Transparency, part.CanCollide, part.CanQuery =
					s.transparency, s.collide, s.query
			end
		end
		table.clear(saved)
		for prompt, enabled in prompts do
			prompt.Enabled = enabled
		end
		table.clear(prompts)
		for light, enabled in lights do
			light.Enabled = enabled
		end
		table.clear(lights)
		for _, p in localParts do
			p:Destroy()
		end
		table.clear(localParts)
	end
	local function hide(part: BasePart)
		save(part)
		part.Transparency, part.CanCollide, part.CanQuery = 1, false, false
		for _, d in part:GetChildren() do
			if d:IsA("ProximityPrompt") then
				if prompts[d] == nil then
					prompts[d] = d.Enabled
				end
				d.Enabled = false
			elseif d:IsA("Light") then
				if lights[d] == nil then
					lights[d] = d.Enabled
				end
				d.Enabled = false
			end
		end
	end
	-- Closes the stairs above a building's top floor; only this client collides with it.
	local function topGuard(room: Model, cut: number)
		local origin = room:GetPivot()
		local function add(size: Vector3, offset: CFrame, transparency: number, color: Color3)
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanTouch = "LocalTopGuard", true, false
			p.Size, p.CFrame, p.Transparency, p.Color = size, origin * offset, transparency, color
			p.Material = Enum.Material.Metal
			p.CanCollide, p.CanQuery = transparency >= 1, false
			p.Parent = room
			table.insert(localParts, p)
		end
		add(Vector3.new(7.4, 4, 0.3), CFrame.new(4, cut + 2, 0.2), 1, Color3.new())
		add(
			Vector3.new(7.2, 0.18, 0.2),
			CFrame.new(4, cut + 3.2, 0.2),
			0,
			Color3.fromRGB(112, 70, 44)
		)
		for j = 0, 6 do
			add(
				Vector3.new(0.1, 3.1, 0.1),
				CFrame.new(0.8 + j, cut + 1.55, 0.2),
				0,
				Color3.fromRGB(58, 62, 64)
			)
		end
	end

	local refresh: () -> ()
	function refresh()
		restore()
		local interiors = workspace:FindFirstChild("Interiors")
		local room = interiors and interiors:FindFirstChild(Stairwell.RoomId)
		local porch = player:GetAttribute("StairwellPorch")
		local floorsValue = player:GetAttribute("StairwellFloors")
		closeCamera(type(porch) == "string")
		local floors = if type(floorsValue) == "number"
			then math.clamp(floorsValue, 1, Stairwell.Levels)
			else Stairwell.Levels
		if not room or not room:IsA("Model") or type(porch) ~= "string" then
			glow.Parent = nil
			if type(porch) == "string" then
				task.delay(1, refresh) -- the room is still streaming in
			end
			return
		end
		local origin = room:GetPivot()
		local palette = Stairwell.palette(porch)
		local cut = (floors - 1) * H
		local top = floors * H
		for _, part in room:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local rel = origin:PointToObjectSpace(part.Position)
			if floors < Stairwell.Levels and not KEEP[part.Name] then
				local above = if LAMP[part.Name]
					then rel.Y > top
					else (rel.Y > cut + 0.3 and rel.Z > -0.2) or rel.Y > top - 0.9
				if above then
					hide(part)
					continue
				end
			end
			if part.Name == "Wall" then
				-- Walls stop at the building's own roof.
				save(part)
				local bottom = rel.Y - part.Size.Y / 2
				local height = math.max(1, top + 1 - bottom)
				local axis = origin:VectorToObjectSpace(part.CFrame.UpVector)
				if math.abs(axis.Y) > 0.9 then
					part.Size = Vector3.new(part.Size.X, height, part.Size.Z)
					part.CFrame = origin
						* CFrame.new(rel.X, bottom + height / 2, rel.Z)
						* origin:ToObjectSpace(part.CFrame).Rotation
				end
			elseif part.Name == "Ceiling" then
				save(part)
				part.CFrame = origin * CFrame.new(rel.X, top + part.Size.Y / 2, rel.Z)
			elseif part.Name == "Dado" then
				save(part)
				part.Color = palette.paint
			elseif part.Name == "DadoEdge" then
				save(part)
				part.Color = palette.edge
			elseif FLOORS[part.Name] then
				save(part)
				part.Color = palette.tile
			end
		end
		if floors < Stairwell.Levels then
			topGuard(room, cut)
		end
		local target = player:GetAttribute("DeliveryApartment")
		local wanted = if type(target) == "string" then string.split(target, ":") else {}
		local glowAt: Instance? = nil
		for _, leaf in room:GetDescendants() do
			local level, slot = leaf:GetAttribute("Level"), leaf:GetAttribute("Slot")
			if leaf:IsA("BasePart") and type(level) == "number" and type(slot) == "number" then
				local number = Stairwell.number(porch, floors, level, slot)
				save(leaf)
				leaf.Color = palette.door(level, slot)
				local plate = leaf.Parent and leaf.Parent:FindFirstChild("NumberPlate")
				local label = plate and plate:FindFirstChild("Number", true)
				if label and label:IsA("TextLabel") then
					label.Text = if number then tostring(number) else ""
				end
				if
					wanted[1] == porch
					and tonumber(wanted[2]) == level
					and tonumber(wanted[3]) == slot
				then
					glowAt = leaf.Parent
				end
			end
		end
		local plaque = room:FindFirstChild("EntrancePlate", true)
		local text = plaque and plaque:FindFirstChild("Text", true)
		if text and text:IsA("TextLabel") then
			local first, last = Stairwell.range(porch, floors)
			text.Text = L10n.format(
				"PX.Entrance",
				{ entrance = Stairwell.entrance(porch), first = first, last = last }
			)
		end
		glow.Adornee = glowAt
		glow.Parent = if glowAt then glowAt else nil
	end
	local connections = {
		player:GetAttributeChangedSignal("StairwellPorch"):Connect(refresh),
		player:GetAttributeChangedSignal("StairwellFloors"):Connect(refresh),
		player:GetAttributeChangedSignal("DeliveryApartment"):Connect(refresh),
	}
	task.defer(refresh)
	return function()
		for _, c in connections do
			c:Disconnect()
		end
		restore()
		closeCamera(false)
		glow:Destroy()
	end
end

return table.freeze(Plates)
