--!strict
local Sites = require(script.Parent.PostcardSites)
local PostcardWorld = require(script.Parent.PostcardWorld)
local Text = require(game:GetService("ReplicatedStorage").Shared.localization.Text)
local Board = {}
function Board.install(city: Instance): BasePart?
	local existing = city:FindFirstChild("PhotoOfDayBoard")
	if existing then
		return existing:FindFirstChild("Display") :: BasePart?
	end
	local site = Sites.Fountain
	local origin: Vector3? = nil
	for _, offset in { { 13, 5 }, { -13, 5 }, { 7, 14 }, { -8, -14 } } do
		origin = PostcardWorld.location(
			city,
			{ Anchor = site.Anchor, X = site.X + offset[1], Z = site.Z + offset[2] }
		)
		if origin then
			break
		end
	end
	if not origin then
		local spawn = city:FindFirstChildWhichIsA("SpawnLocation", true)
		if not spawn then
			return nil
		end
		origin = spawn.Position + Vector3.new(12, 0, 4)
	end
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = "PhotoOfDayBoard", Enum.ModelStreamingMode.Atomic
	local cf = CFrame.lookAt(origin :: Vector3, Vector3.new(site.X, (origin :: Vector3).Y, site.Z))
	local function part(
		name: string,
		size: Vector3,
		shift: Vector3,
		color: string,
		mat: Enum.Material
	): Part
		local item = Instance.new("Part")
		item.Name, item.Size, item.CFrame = name, size, cf * CFrame.new(shift)
		item.Anchored, item.CanTouch, item.Color, item.Material =
			true, false, Color3.fromHex(color), mat
		item.Parent = model
		return item
	end
	for _, x in { -3.6, 3.6 } do
		part(
			"Post",
			Vector3.new(0.22, 6, 0.22),
			Vector3.new(x, 3, 0),
			"435450",
			Enum.Material.Metal
		)
	end
	part(
		"EnamelFrame",
		Vector3.new(8.3, 4.85, 0.35),
		Vector3.new(0, 4.2, 0),
		"294944",
		Enum.Material.Metal
	)
	local display = part(
		"Display",
		Vector3.new(7.92, 4.46, 0.04),
		Vector3.new(0, 4.2, -0.20),
		"F1E5CD",
		Enum.Material.SmoothPlastic
	)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ObjectText, prompt.ActionText =
		"BrowsePhotos", Text.source("Photo.Board"), Text.source("Photo.Browse")
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 11, false
	prompt.Parent = display
	game:GetService("CollectionService"):AddTag(display, "SamaraPhotoBoard")
	model.PrimaryPart, model.Parent = display, city
	return display
end
return Board
