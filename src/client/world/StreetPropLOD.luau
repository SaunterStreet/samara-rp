--!strict
-- Streamed street furniture keeps its source mesh nearby and its physical representation everywhere.
local Run = game:GetService("RunService")
local Collection = game:GetService("CollectionService")
local Input = game:GetService("UserInputService")
local ScenicDistance = require(script.Parent.ScenicDistance)
local SheetMetalDetail = require(script.Parent.SheetMetalDetail)
local Lod = {}

local ranges = {
	street_lamp_01 = { near = 200, far = 245 },
	shrub_02 = { near = 145, far = 180 },
	metal_tool_chest = { near = 110, far = 145 },
	Night_bench_park = { near = 170, far = 200 },
	modular_chainlink_fence = { near = 120, far = 150 },
}
local mobileRanges = {
	street_lamp_01 = { near = 125, far = 155 },
	shrub_02 = { near = 95, far = 120 },
	metal_tool_chest = { near = 90, far = 115 },
	Night_bench_park = { near = 115, far = 145 },
	modular_chainlink_fence = { near = 105, far = 135 },
}
-- These FBX anchors carry the author's local axes and scale, including when only
-- some children of the Model have streamed in.
local anchors: { [string]: string } = {
	Night_bench_park = "Prop",
	modular_chainlink_fence = "modular_chainlink_fence_double",
	metal_tool_chest = "metal_tool_chest",
}
type Record = {
	kind: string,
	model: Model,
	parts: { [MeshPart]: number },
	anchor: MeshPart?,
	far: boolean,
	proxy: Folder?,
}

-- Built-in shapes need no mesh/texture upload. Parts are visible on this client only.
local function piece(
	parent: Folder,
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material,
	wedge: boolean?
)
	local part: BasePart = if wedge then Instance.new("WedgePart") else Instance.new("Part")
	part.Name, part.Size, part.CFrame, part.Color, part.Material =
		name, size, frame, color, material
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow =
		true, false, false, false, false
	part.Parent = parent
end

local function makeFurniture(folder: Folder, kind: string, anchor: MeshPart)
	local metal = Color3.fromRGB(74, 73, 70)
	local cf, size = anchor.CFrame, anchor.Size
	if kind == "Night_bench_park" then
		local wood = Color3.fromRGB(123, 83, 62)
		local function board(name: string, dimensions: Vector3, offset: Vector3, color: Color3)
			piece(
				folder,
				name,
				dimensions * size,
				cf * CFrame.new(offset * size),
				color,
				Enum.Material.SmoothPlastic
			)
		end
		board("Seat", Vector3.new(1, 0.065, 0.72), Vector3.new(0, 0, -0.1), wood)
		board("Back", Vector3.new(1, 0.34, 0.065), Vector3.new(0, 0.30, 0.34), wood)
		for _, x in { -0.34, 0.34 } do
			board("Support", Vector3.new(0.035, 0.85, 0.08), Vector3.new(x, -0.07, 0.31), metal)
			board("Foot", Vector3.new(0.035, 0.47, 0.08), Vector3.new(x, -0.26, -0.28), metal)
		end
	elseif kind == "metal_tool_chest" then
		local red = Color3.fromRGB(145, 72, 59)
		piece(folder, "Cabinet", size, cf, red, Enum.Material.Metal)
		piece(
			folder,
			"OpenLid",
			size * Vector3.new(1, 0.77, 0.09),
			cf * CFrame.new(0, size.Y * 0.85, size.Z * 0.46),
			red,
			Enum.Material.Metal
		)
	else
		-- The source kit contains assembled mesh panels, corner posts and a gate.
		-- Preserve the gaps between them and the open silhouette of the fence.
		local unit = size.Y / 4.4014
		local origin = cf * CFrame.new(Vector3.new(1.834, -2.312, 1.859) * unit)
		local function bar(
			name: string,
			dx: number,
			dy: number,
			dz: number,
			x: number,
			y: number,
			z: number
		)
			piece(
				folder,
				name,
				Vector3.new(dx, dy, dz) * unit,
				origin * CFrame.new(Vector3.new(x, y, z) * unit),
				metal,
				Enum.Material.Metal
			)
		end
		for _, x in { -7.4, -3.68, 0, 1.83, 3.84, 5.48, 7.4 } do
			bar("Post", 0.17, 4.64, 0.17, x, 2.32, -1.85)
		end
		for _, y in { 0.3, 4.33 } do
			bar("Gate", 3.55, 0.12, 0.12, -5.54, y, -1.85)
			bar("Rail", 5.45, 0.12, 0.12, -0.91, y, -1.85)
			for _, x in { 3.84, 7.4 } do
				bar("Corner", 0.12, 0.12, 1.98, x, y, -0.91)
			end
		end
	end
end

local function makeProxy(record: Record, anchor: MeshPart, container: Folder)
	local folder = Instance.new("Folder")
	folder.Name = record.model.Name
	if anchors[record.kind] then
		makeFurniture(folder, record.kind, anchor)
		record.proxy, folder.Parent = folder, container
		return
	end
	-- Imported FBX meshes may have their local tall axis along X or Z.
	local cf, size = anchor.CFrame, anchor.Size
	local h = math.abs(cf.XVector.Y) * size.X
		+ math.abs(cf.YVector.Y) * size.Y
		+ math.abs(cf.ZVector.Y) * size.Z
	local pivot = record.model:GetPivot()
	local forward = pivot.LookVector * Vector3.new(1, 0, 1)
	local floor = cf.Position - Vector3.yAxis * h / 2
	local frame = if forward.Magnitude > 0.01
		then CFrame.lookAt(floor, floor + forward.Unit)
		else CFrame.new(floor)
	if record.kind == "street_lamp_01" then
		-- The original is a dark upright lantern with a broad cap and square glazing.
		local metal = Color3.fromRGB(65, 68, 66)
		piece(
			folder,
			"Post",
			h * Vector3.new(0.027, 0.81, 0.027),
			frame * CFrame.new(0, h * 0.405, 0),
			metal,
			Enum.Material.Metal
		)
		piece(
			folder,
			"Lantern",
			h * Vector3.new(0.082, 0.125, 0.082),
			frame * CFrame.new(0, h * 0.8725, 0),
			Color3.fromRGB(151, 148, 128),
			Enum.Material.SmoothPlastic
		)
		piece(
			folder,
			"Cap",
			h * Vector3.new(0.10, 0.038, 0.10),
			frame * CFrame.new(0, h * 0.954, 0),
			metal,
			Enum.Material.Metal
		)
	else
		-- The source is sparse sage foliage rather than an opaque clipped hedge.
		piece(
			folder,
			"Foliage",
			h * Vector3.new(0.43, 0.72, 0.55),
			frame * CFrame.new(-h * 0.09, h * 0.36, 0) * CFrame.Angles(0, 0.47, 0),
			Color3.fromRGB(113, 123, 88),
			Enum.Material.Grass,
			true
		)
		piece(
			folder,
			"Shoots",
			h * Vector3.new(0.30, 0.88, 0.36),
			frame * CFrame.new(h * 0.12, h * 0.44, 0) * CFrame.Angles(0, -1.9, 0),
			Color3.fromRGB(132, 137, 101),
			Enum.Material.Grass,
			true
		)
	end
	record.proxy, folder.Parent = folder, container
end

local function setFar(record: Record, far: boolean, container: Folder)
	if far == record.far then
		return
	end
	if far then
		if not record.anchor then
			return
		end
		makeProxy(record, record.anchor, container)
		for part in record.parts do
			record.parts[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	else
		for part, previous in record.parts do
			part.LocalTransparencyModifier = previous
		end
		if record.proxy then
			record.proxy:Destroy()
			record.proxy = nil
		end
	end
	record.far = far
end

function Lod.start(): () -> ()
	local sheet = SheetMetalDetail.new()
	local fine: { [MeshPart]: { hidden: boolean, previous: number } } = {}
	local records: { [Model]: Record } = {}
	local owners: { [MeshPart]: Record } = {}
	local container = Instance.new("Folder")
	container.Name, container.Parent = "StreetDetailLocal", workspace
	local connections: { RBXScriptConnection } = {}
	local dirty = true
	local scenic = ScenicDistance.new(container, function()
		dirty = true
	end)
	local settings = UserSettings():GetService("UserGameSettings")
	local function lowDetail(): boolean
		local level = settings.SavedQualityLevel.Value
		return if level == 0 then Input.TouchEnabled else level <= 3
	end
	local mobile = lowDetail()
	local function updateQuality()
		mobile, dirty = lowDetail(), true
	end
	table.insert(
		connections,
		settings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(updateQuality)
	)
	table.insert(connections, Input:GetPropertyChangedSignal("TouchEnabled"):Connect(updateQuality))

	local function register(part: Instance)
		local current = workspace:FindFirstChild("City")
		if
			not part:IsA("MeshPart")
			or owners[part] ~= nil
			or part.Transparency >= 1
			or not current
			or not part:IsDescendantOf(current)
		then
			return
		end
		local m = part.Parent
		while m and m ~= current do
			local key = if m:IsA("Model") then m:GetAttribute("PaletteSource") else nil
			if typeof(key) == "string" and (mobileRanges :: any)[key] then
				if
					(key == "Night_bench_park" and part.Name ~= "Prop" and part.Name ~= "Details")
					or (key == "modular_chainlink_fence" and not part.Name:match(
						"^modular_chainlink_"
					))
					or (key == "metal_tool_chest" and not part.Name:match("^metal_tool_chest"))
				then
					return -- Keep separately authored signs or props on this piece of furniture.
				end
				local model = m :: Model
				local record = records[model]
				if not record then
					record = {
						kind = key,
						model = model,
						parts = {},
						anchor = nil,
						far = false,
						proxy = nil,
					}
					records[model] = record
				end
				if not record.anchor and (not anchors[key] or part.Name == anchors[key]) then
					record.anchor = part
				end
				record.parts[part] = part.LocalTransparencyModifier
				owners[part] = record
				if record.far then
					part.LocalTransparencyModifier = 1
				end
				dirty = true
				break
			end
			m = m.Parent
		end
	end
	local function remove(part: Instance)
		if not part:IsA("MeshPart") then
			return
		end
		local record = owners[part]
		if not record then
			return
		end
		if record.far then
			part.LocalTransparencyModifier = record.parts[part]
		end
		owners[part], record.parts[part] = nil, nil
		if record.anchor == part then
			setFar(record, false, container)
			record.anchor = if anchors[record.kind] then nil else next(record.parts)
		end
		if next(record.parts) == nil then
			records[record.model] = nil
		end
		dirty = true
	end
	table.insert(
		connections,
		Collection:GetInstanceAddedSignal("SamaraStreetDetail"):Connect(register)
	)
	table.insert(
		connections,
		Collection:GetInstanceRemovedSignal("SamaraStreetDetail"):Connect(remove)
	)
	for _, part in Collection:GetTagged("SamaraStreetDetail") do
		register(part)
	end

	local fineTag = "SamaraSmallStreetProp"
	local function addFine(item: Instance)
		if item:IsA("MeshPart") and item:IsDescendantOf(workspace) and not fine[item] then
			fine[item] = { hidden = false, previous = item.LocalTransparencyModifier }
			dirty = true
		end
	end
	local function removeFine(item: Instance)
		if not item:IsA("MeshPart") then
			return
		end
		local record = fine[item]
		if record and record.hidden then
			item.LocalTransparencyModifier = record.previous
		end
		fine[item] = nil
	end
	table.insert(connections, Collection:GetInstanceAddedSignal(fineTag):Connect(addFine))
	table.insert(connections, Collection:GetInstanceRemovedSignal(fineTag):Connect(removeFine))
	for _, item in Collection:GetTagged(fineTag) do
		addFine(item)
	end
	table.insert(
		connections,
		Collection:GetInstanceAddedSignal("SamaraSheetMetal"):Connect(function()
			dirty = true
		end)
	)
	table.insert(
		connections,
		Collection:GetInstanceRemovedSignal("SamaraSheetMetal"):Connect(function()
			dirty = true
		end)
	)
	local lastZoom = 0
	local last: Vector3? = nil
	local elapsed = 0
	table.insert(
		connections,
		Run.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed < 0.35 then
				return
			end
			elapsed = 0
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local at = camera.CFrame.Position
			local focalLength = camera.ViewportSize.Y
				/ (2 * math.tan(math.rad(camera.FieldOfView * 0.5)))
			if
				not dirty
				and last
				and (at - last).Magnitude < 3
				and math.abs(lastZoom - focalLength) < 1
			then
				return
			end
			dirty, last, lastZoom = false, at, focalLength
			sheet.update(at)
			scenic.update(at, focalLength, Input.TouchEnabled)
			for part, record in fine do
				local threshold = math.max(
					175,
					part.Size.Magnitude * focalLength / (if record.hidden then 5.5 else 4.5)
				)
				local hide = (part.Position - at).Magnitude > threshold
				if hide ~= record.hidden then
					if hide then
						record.previous = part.LocalTransparencyModifier
					end
					part.LocalTransparencyModifier = if hide then 1 else record.previous
					record.hidden = hide
				end
			end
			for _, record in records do
				local anchor = record.anchor
				if anchor then
					local range = if mobile
						then (mobileRanges :: any)[record.kind]
						else (ranges :: any)[record.kind]
					local threshold = if not range
						then math.huge
						elseif record.far then range.near
						else range.far
					setFar(record, (at - anchor.Position).Magnitude > threshold, container)
				end
			end
		end)
	)
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		for part in owners do
			remove(part)
		end
		for part in fine do
			removeFine(part)
		end
		sheet.clear()
		scenic.destroy()
		container:Destroy()
	end
end
return table.freeze(Lod)
