--!strict
-- Edit installer for the public garage. Home garage markers are authored with the individual plots.
local Cooperative = {}
local function folder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing then
		assert(existing:IsA("Folder"))
		return existing
	end
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end
function Cooperative.install(city: Instance, palette: Instance): any
	assert(not game:GetService("RunService"):IsRunning(), "Place the cooperative in Edit")
	local markers = assert(city:FindFirstChild("Markers"))
	local group = folder(markers, "GarageWorkshop")
	local old = group:FindFirstChild("NorthernCoop")
	if old then
		assert(
			old:IsA("BasePart")
				and old:GetAttribute("Id") == "NorthernCoop"
				and old:FindFirstChild("VehicleBay2"),
			"Incomplete existing cooperative"
		)
		return { desk = { old.Position.X, old.Position.Y, old.Position.Z }, bays = 2 }
	end
	local details = assert(city:FindFirstChild("NeighborhoodDetails"))
	local lot = assert(details.Lots:FindFirstChild("Garages"))
	local ground = lot:GetAttribute("Ground")
	assert(typeof(ground) == "CFrame", "Garage lot has no surveyed ground frame")
	local ignore = RaycastParams.new()
	ignore.FilterDescendantsInstances = { palette }
	ignore.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterDescendantsInstances = { palette }
	overlap.RespectCanCollide = true
	local function placeAt(x: number, z: number, space: Vector3): CFrame?
		local target = ground:PointToWorldSpace(Vector3.new(x, 0, z))
		local hit = workspace:Raycast(target + Vector3.yAxis * 5, Vector3.yAxis * -10, ignore)
		if
			not hit
			or hit.Normal.Y < 0.94
			or hit.Material == Enum.Material.Water
			or math.abs(hit.Position.Y - ground.Y) > 1.2
		then
			return nil
		end
		local pose = CFrame.new(hit.Position) * ground.Rotation
		if
			#workspace:GetPartBoundsInBox(
				pose * CFrame.new(0, space.Y * 0.5 + 0.25, 0),
				space,
				overlap
			) > 0
		then
			return nil
		end
		return pose
	end
	local desk = nil
	for _, off in { { 31, 15 }, { 33, 8 }, { 26, 24 }, { 27, 27 }, { 0, 25 }, { -28, 24 } } do
		desk = placeAt(off[1], off[2], Vector3.new(4, 4, 3))
		if desk then
			break
		end
	end
	assert(desk, "No clear approach to the garage tool counter")
	local bays = {}
	for _, z in { 35, 44, -35, -44 } do
		for _, x in { 14, -15, 30, -30 } do
			local slot = placeAt(x, z, Vector3.new(12, 6, 23))
			if
				slot
				and (slot.Position - desk.Position).Magnitude > 16
				and (not bays[1] or (slot.Position - bays[1].Position).Magnitude > 17)
			then
				table.insert(bays, slot)
				if #bays == 2 then
					break
				end
			end
		end
		if #bays == 2 then
			break
		end
	end
	assert(#bays == 2, "Two free garage bays are required")
	local source = assert(palette:FindFirstChild("metal_tool_chest", true))
	assert(source:IsA("Model"))
	local station = Instance.new("Part")
	station.Name, station.Size, station.CFrame =
		"NorthernCoop", Vector3.new(1, 1, 1), desk * CFrame.new(0, 2.3, 1)
	station.Anchored, station.Transparency, station.CanCollide, station.CanTouch, station.CanQuery =
		true, 1, false, false, false
	station:SetAttribute("Id", "NorthernCoop")
	for i, cf in bays do
		local a = Instance.new("Attachment")
		a.Name = "VehicleBay" .. i
		a.CFrame = station.CFrame:ToObjectSpace(cf)
		a.Parent = station
	end
	local work = source:Clone()
	work.Name = "CoopToolCounter"
	local box, size = work:GetBoundingBox()
	work:PivotTo(desk * CFrame.new(0, size.Y * 0.5, 0) * box:ToObjectSpace(work:GetPivot()))
	for _, v in work:GetDescendants() do
		if v:IsA("BasePart") then
			v.Anchored = true
		end
	end
	local plate = Instance.new("Part")
	plate.Name, plate.Size, plate.CFrame =
		"GarageSign",
		Vector3.new(3.7, 0.85, 0.11),
		desk * CFrame.new(0, size.Y + 0.44, 0) * CFrame.Angles(0, math.pi, 0)
	plate.Material, plate.Color = Enum.Material.Metal, Color3.fromRGB(52, 84, 85)
	plate.Anchored, plate.CanCollide, plate.CanTouch, plate.CanQuery = true, false, false, false
	local sign = Instance.new("SurfaceGui")
	sign.Face, sign.PixelsPerStud, sign.SizingMode =
		Enum.NormalId.Front, 78, Enum.SurfaceGuiSizingMode.PixelsPerStud
	sign.Parent = plate
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency, text.TextColor3 =
		UDim2.fromScale(1, 1), 1, Color3.fromRGB(246, 231, 196)
	text.TextScaled, text.Font, text.Text = true, Enum.Font.GothamBold, "ГАРАЖ  /  GARAGE"
	text.Parent = sign
	plate.Parent = work
	work.Parent = lot
	station.Parent = group
	return { desk = { station.Position.X, station.Position.Y, station.Position.Z }, bays = #bays }
end
return table.freeze(Cooperative)
