--!strict
-- Expose the structural bays in the unfinished wing. Keep the surveyed palette
-- foundation and the north wall panels; retain the completed façade in storage.
local Frame = {}
function Frame.install(city: Instance, _palette: Instance)
	local yard = city.Industrial.CityV3.Construction_008.RoadOrderYard
	if yard:FindFirstChild("ExposedStructure") then
		return
	end
	local kit = yard.In_Panel_Construction_Kit
	local archive = game.ServerStorage:FindFirstChild("_archive")
		or Instance.new("Folder", game.ServerStorage)
	archive.Name = "_archive"
	local staged = Instance.new("Folder")
	staged.Name = "ConstructionPanelFinish_" .. os.time()
	staged.Parent = archive
	for _, p in kit:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "F_08_00" and p.Name ~= "F_04_00" then
			p.Parent = staged
		end
	end
	local m = Instance.new("Model")
	m.Name = "ExposedStructure"
	local concrete = Color3.fromRGB(168, 164, 152)
	local function part(
		name: string,
		size: Vector3,
		at: Vector3,
		material: Enum.Material,
		color: Color3
	)
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position = name, size, at
		p.Material, p.Color, p.Anchored, p.CanTouch = material, color, true, false
		p.Parent = m
		return p
	end
	for col = 0, 3 do
		for bay = 0, 2 do
			local x, z = 1606 + col * 11.8, -378 + bay * 10
			local h = if col < 2 then 20.4 else 14.3
			part(
				"CastColumn",
				Vector3.new(1.15, h, 1.15),
				Vector3.new(x, 3.8 + h / 2, z),
				Enum.Material.Concrete,
				concrete
			)
			for _, dx in { -0.32, 0.32 } do
				for _, dz in { -0.32, 0.32 } do
					local pin = part(
						"StarterBar",
						Vector3.new(0.085, 2.1, 0.085),
						Vector3.new(x + dx, 4.85 + h, z + dz),
						Enum.Material.Metal,
						Color3.fromRGB(104, 76, 58)
					)
					pin.CanCollide = false
				end
			end
		end
	end
	for level = 1, 2 do
		local y = 3.8 + level * 7
		for bay = 0, 1 do
			for col = 0, 2 do
				if level == 2 and col == 2 and bay == 1 then
					continue
				end
				part(
					"FloorPanel",
					Vector3.new(11.75, 0.6, 9.94),
					Vector3.new(1611.9 + col * 11.8, y, -373 + bay * 10),
					Enum.Material.Concrete,
					concrete
				)
			end
		end
		for col = 0, 3 do
			part(
				"FloorGirder",
				Vector3.new(0.94, 0.93, 20.8),
				Vector3.new(1606 + col * 11.8, y - 0.58, -368),
				Enum.Material.Concrete,
				concrete
			)
		end
	end
	for i = 0, 4 do
		part(
			"EdgeProp",
			Vector3.new(0.16, 6.3, 0.16),
			Vector3.new(1630 + i * 2.2, 7, -358),
			Enum.Material.Metal,
			Color3.fromRGB(130, 77, 46)
		)
	end
	m.Parent = yard
	return #m:GetChildren()
end
return Frame
