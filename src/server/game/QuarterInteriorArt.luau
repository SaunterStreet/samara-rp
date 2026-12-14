--!strict
local Storage = game:GetService("ServerStorage")
local Art = {}

-- Clone geometry alone. Never run a script or copy a joint pointing back to the palette.
local function copyVisual(source: Model, anchor: CFrame, name: string): Model?
	local bounds = source:GetBoundingBox()
	local visual = Instance.new("Model")
	visual.Name = name
	for _, part in source:GetDescendants() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then
			continue
		end
		local copy = part:Clone()
		if not copy then
			continue
		end
		for _, child in copy:GetChildren() do
			if
				not (
					child:IsA("SurfaceAppearance")
					or child:IsA("DataModelMesh")
					or child:IsA("Decal")
				)
			then
				child:Destroy()
			end
		end
		copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch = true, false, false, false
		copy.CFrame = anchor * bounds:ToObjectSpace(part.CFrame)
		copy.Parent = visual
	end
	if not visual:FindFirstChildWhichIsA("BasePart") then
		visual:Destroy()
		return nil
	end
	return visual
end

local function furnish(room: Model, library: Instance)
	local slots = room:FindFirstChild("PaletteSlots")
	if not slots then
		return
	end
	for _, slot in slots:GetChildren() do
		if not slot:IsA("Model") or not slot.PrimaryPart or slot:FindFirstChild("Furniture") then
			continue
		end
		local source = library:FindFirstChild(slot.Name)
		if not source or not source:IsA("Model") then
			continue
		end
		local anchor = slot.PrimaryPart
		local _, measured = source:GetBoundingBox()
		if (measured - anchor.Size).Magnitude > math.max(0.45, anchor.Size.Magnitude * 0.08) then
			continue
		end
		local geometry = copyVisual(source, anchor.CFrame, "Furniture")
		if geometry then
			for _, part in slot:GetChildren() do
				if part:IsA("BasePart") and part ~= anchor then
					part.Transparency = 1
				end
			end
			geometry.Parent = slot
		end
	end
end

local function vehicles(room: Model, palette: Instance?)
	local displays = Instance.new("Folder")
	displays.Name, displays.Parent = "Displays", room
	local templates = Storage:FindFirstChild("UploadedMeshTemplates")
	local vehiclesFolder = palette and palette:FindFirstChild("Vehicles")
	local catalog = require(script.Parent.VehicleCatalog)
	for id, alternative in { volna = "Voz_2101", yantar = "Hondach_Hatch" } do
		local marker = room:FindFirstChild("Body_" .. id)
		if not marker or not marker:IsA("BasePart") then
			continue
		end
		local entry = catalog.get(id)
		local display = Instance.new("Model")
		display.Name = id
		display:SetAttribute("CatalogId", id)
		if
			templates
			and templates:FindFirstChild(entry.Asset)
			and templates:FindFirstChild("CarWheel")
		then
			local meshes = require(script.Parent.Parent.world.MeshLibrary)
			local body = meshes.place(entry.Asset, display, marker.CFrame)
			meshes.tint(body, "VehiclePaint", entry.Paint)
			for _, side in { -1, 1 } do
				for _, axle in { -1, 1 } do
					meshes.place(
						"CarWheel",
						display,
						marker.CFrame * CFrame.new(side * 3.6, -1.15, axle * 4)
					)
				end
			end
		else
			local source = vehiclesFolder and vehiclesFolder:FindFirstChild(alternative)
			if source and source:IsA("Model") then
				local _, size = source:GetBoundingBox()
				local visual =
					copyVisual(source, marker.CFrame * CFrame.new(0, size.Y / 2 - 2.53, 0), id)
				if visual then
					visual.Parent = display
				end
			end
		end
		display.Parent = displays
	end
end

function Art.bakeFurniture(room: Model, palette: Instance?)
	local interior = palette and palette:FindFirstChild("Interior")
	if interior then
		furnish(room, interior)
	end
end

function Art.apply(room: Model, palette: Instance?)
	Art.bakeFurniture(room, palette)
	if room.Name == "Dealer" and not room:FindFirstChild("Displays") then
		vehicles(room, palette)
	end
end
return Art
