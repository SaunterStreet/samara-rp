--!strict
-- Offline Edit-only palette of already audited/uploaded cluster templates.
local Baker = {}
function Baker.build(): any
	assert(
		game:GetService("RunService"):IsStudio()
			and not game:GetService("RunService"):IsRunning()
			and game.GameId == 0,
		"Unpublished Edit build only"
	)
	local storage = game:GetService("ServerStorage")
	local old = storage:FindFirstChild("Palette")
	if old then
		old:Destroy()
	end
	local palette = Instance.new("Folder")
	palette.Name = "Palette"
	local counts = {}
	local function category(name: string, selections: any)
		local folder = Instance.new("Folder")
		folder.Name, folder.Parent = name, palette
		local count = 0
		for sourceName, names in selections do
			local source = storage:FindFirstChild(sourceName)
			assert(source, sourceName)
			for _, key in names do
				local template = source:FindFirstChild(key)
				assert(template, sourceName .. "/" .. key)
				local copy: Instance = template:Clone()
				if copy:IsA("Folder") then
					local model = Instance.new("Model")
					model.Name = copy.Name
					for attribute, value in copy:GetAttributes() do
						model:SetAttribute(attribute, value)
					end
					for _, child in copy:GetChildren() do
						child.Parent = model
					end
					copy:Destroy()
					copy = model
				end
				assert(
					copy:IsA("Model") or copy:IsA("BasePart"),
					"Palette item needs a pivot: " .. key
				)
				for _, object in copy:GetDescendants() do
					assert(
						not object:IsA("LuaSourceContainer")
							and not object:IsA("Tool")
							and not object:IsA("RemoteEvent")
							and not object:IsA("RemoteFunction")
							and not object:IsA("PackageLink"),
						"Executable donor content: " .. key
					)
					if object:IsA("BasePart") then
						object.Anchored, object.CanTouch = true, false
					end
				end
				copy:SetAttribute("PaletteSource", sourceName .. "/" .. key)
				copy:SetAttribute("PaletteCategory", name)
				copy:SetAttribute("VisualTemplate", true)
				if copy:IsA("Model") then
					local frame, size = copy:GetBoundingBox()
					copy:PivotTo(
						copy:GetPivot()
							+ Vector3.new(
								-frame.Position.X,
								-frame.Position.Y + size.Y / 2,
								-frame.Position.Z
							)
					)
					copy.PrimaryPart = nil
					copy.WorldPivot = CFrame.new()
				elseif copy:IsA("BasePart") then
					copy.Anchored = true
					copy.CFrame = CFrame.new(0, copy.Size.Y / 2, 0)
					copy.PivotOffset = CFrame.new(0, -copy.Size.Y / 2, 0)
				end
				copy.Parent = folder
				count += 1
			end
		end
		counts[name] = count
	end
	category("Buildings", {
		ClusterArtTemplates = {
			"BlockA",
			"BlockB",
			"BlockC",
			"BlockE",
			"BlockF",
			"BlockG",
			"StationHall",
			"ClockTower",
			"PanelHouse",
		},
	})
	category("Street", {
		ClusterArtTemplates = { "RoadLamp", "BusShelter" },
		CreatorStoreTemplates = {
			"GarbageBin",
			"SquarePlanter",
			"FireHydrant",
			"ParkBench",
			"StreetPlanter",
		},
	})
	category("Nature", {
		CreatorStoreTemplates = {
			"StreetTree14",
			"StreetTree16",
			"PottedPlant_A",
			"PottedPlant_B",
			"HangingMarigolds",
		},
		UploadedMeshTemplates = { "BushCluster" },
	})
	category("Interior", {
		ClusterArtTemplates = { "WaitingBench", "PaddedChair", "DoorMat" },
		CreatorStoreTemplates = { "BankReception", "CivicTerminal" },
	})
	category("Vehicles", {
		CreatorStoreTemplates = {
			"VolnaClassicBody",
			"VolnaSedanBody",
			"YantarHatchBody",
			"TaigaSUVBody",
			"KurganVanBody",
			"TerekCrossoverBody",
			"DeliveryMopedBody",
			"ParkedBusBody",
		},
		UploadedMeshTemplates = { "ServiceTramBody", "ServiceTrolleyBody", "ServiceRefuseBody" },
	})
	palette:SetAttribute("SourcePolicy", "Existing audited templates only; docs/ASSET_SOURCES.md")
	palette:SetAttribute("Guide", "docs/BUILD_GUIDE.md")
	palette.Parent = storage
	return { palette = palette, counts = counts }
end
return Baker
