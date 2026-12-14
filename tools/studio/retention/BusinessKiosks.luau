--!strict
-- Public counters share four authored retail buildings. Only two new palette
-- shells are placed, on surveyed open ground beside the station and school.
local M = {}
local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = name, true, false, false, false
	p.Material, p.Size, p.CFrame, p.Color = Enum.Material.Metal, size, cf, color
	p.Parent = parent
	return p
end
local function floorAt(x: number, z: number): Vector3
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = workspace:Raycast(Vector3.new(x, 15, z), -Vector3.yAxis * 50, params)
	assert(hit and hit.Normal.Y > 0.8, "Kiosk requires a clear level site")
	return (hit :: RaycastResult).Position
end
function M.install(city: Instance, palette: Instance): any
	local group = city:FindFirstChild("BusinessKiosks") or Instance.new("Folder")
	group.Name, group.Parent = "BusinessKiosks", city
	local retail = city:FindFirstChild("StreetRetail")
	local water = city:FindFirstChild("WaterfrontVillage")
	assert(retail and water, "Street retail and waterfront must be installed")
	local beach = water:FindFirstChild("Набережная")
	local ice = beach and beach:FindFirstChild("Мороженое")
	local plans = {
		{
			id = "Station",
			template = "In_Old_Soviet_Railway_Station_Kiosk",
			at = Vector2.new(-801, -113),
			front = Vector3.new(0.89, 0, 0.45),
			height = 10.8,
		},
		{ id = "Market", model = retail:FindFirstChild("MarketAwnings") },
		{ id = "Quay", model = retail:FindFirstChild("QuayKiosk") },
		{
			id = "School",
			template = "In_Post_Soviet_Kiosk_Psx_Style",
			at = Vector2.new(-469, 928),
			front = Vector3.new(-0.99, 0, 0.12),
			height = 10.1,
		},
		{ id = "Beach", model = ice and ice:FindFirstChild("Киоск") },
		{ id = "Estate", model = retail:FindFirstChild("EstateNewsstand") },
	}
	local result = {}
	for _, plan in plans do
		if group:FindFirstChild(plan.id) then
			table.insert(result, plan.id)
			continue
		end
		local record = Instance.new("Model")
		record.Name, record.ModelStreamingMode = plan.id, Enum.ModelStreamingMode.Atomic
		local shell = plan.model
		if plan.template then
			local sample = palette:FindFirstChild(plan.template, true)
			assert(
				sample
					and sample:IsA("Model")
					and not sample:FindFirstChildWhichIsA("LuaSourceContainer", true),
				"Missing safe kiosk palette source " .. plan.template
			)
			shell = sample:Clone()
			shell.Name = "Kiosk"
			local _, size = shell:GetBoundingBox()
			shell:ScaleTo(shell:GetScale() * plan.height / size.Y)
			local cf, final = shell:GetBoundingBox()
			local ground = floorAt(plan.at.X, plan.at.Y)
			local center = ground + Vector3.yAxis * (final.Y * 0.5)
			shell:PivotTo(
				CFrame.lookAt(center, center - plan.front) * cf:ToObjectSpace(shell:GetPivot())
			)
			shell:SetAttribute("PaletteSource", plan.template)
			shell.Parent = record
		end
		assert(shell and shell:IsA("Model"), "Authored kiosk missing: " .. plan.id)
		local cf, size = shell:GetBoundingBox()
		local old = shell:FindFirstChild("RetailCounter", true)
		local out = plan.front or -cf.LookVector
		if old and old:IsA("BasePart") then
			out = (old.Position - cf.Position) * Vector3.new(1, 0, 1)
		end
		out = out.Unit
		local side = -out:Cross(Vector3.yAxis)
		local near = if old and old:IsA("BasePart")
			then old.Position + side * 5 + out * 1.8
			else cf.Position + out * (size.Z * 0.5 + 0.8) + side * math.min(2.5, size.X * 0.21)
		local base = Vector3.new(near.X, cf.Position.Y - size.Y * 0.5, near.Z)
		local face = CFrame.lookAt(base, base + out)
		local ink = Color3.fromRGB(28, 60, 59)
		local board =
			part(record, "Placard", Vector3.new(5.4, 2.15, 0.19), face * CFrame.new(0, 3.8, 0), ink)
		for _, x in { -2.15, 2.15 } do
			part(
				record,
				"Bracket",
				Vector3.new(0.13, 2.92, 0.14),
				face * CFrame.new(x, 1.48, 0),
				Color3.fromRGB(77, 81, 71)
			)
		end
		part(
			record,
			"Trim",
			Vector3.new(5.4, 0.11, 0.21),
			face * CFrame.new(0, 4.83, 0),
			Color3.fromRGB(212, 163, 94)
		)
		local anchor =
			part(record, "Counter", Vector3.one * 0.35, face * CFrame.new(0, 2.8, -1.35), ink)
		anchor.Transparency = 1
		anchor:SetAttribute("BusinessSite", plan.id)
		local gui = Instance.new("SurfaceGui")
		gui.Name = "BusinessSign"
		gui.Face = Enum.NormalId.Front
		gui.SizingMode, gui.PixelsPerStud, gui.LightInfluence =
			Enum.SurfaceGuiSizingMode.PixelsPerStud, 44, 0.25
		gui.Parent = board
		local label = Instance.new("TextLabel")
		label.Name = "Title"
		label.Size = UDim2.fromScale(0.95, 0.9)
		label.Position = UDim2.fromScale(0.025, 0.05)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(255, 243, 220)
		label.TextScaled = true
		label.TextWrapped = true
		label.Font = Enum.Font.GothamMedium
		label.Text = "Лавка"
		label.Parent = gui
		record.PrimaryPart = anchor
		record.Parent = group
		table.insert(result, { id = plan.id, position = tostring(anchor.Position) })
	end
	return result
end
return table.freeze(M)
