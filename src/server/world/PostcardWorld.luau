--!strict
local Collection = game:GetService("CollectionService")
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local World = {}
function World.location(root: Instance, site: any): (Vector3?, string?)
	local anchor: Instance? = root
	for _, name in string.split(site.Anchor, "/") do
		anchor = anchor and anchor:FindFirstChild(name)
	end
	if not anchor then
		return nil, "landmark missing"
	end
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	local box = OverlapParams.new()
	box.RespectCanCollide = true
	local y = site.Y or 0
	for _, radius in { 0, 4, 8, 14, 22 } do
		for index = 1, if radius == 0 then 1 else 12 do
			local angle = math.pi * index / 6
			local at = Vector3.new(
				site.X + math.cos(angle) * radius,
				y + 6,
				site.Z + math.sin(angle) * radius
			)
			local hit = workspace:Raycast(at, Vector3.new(0, -17, 0), ray)
			if
				not hit
				or hit.Normal.Y < 0.85
				or hit.Material == Enum.Material.Water
				or math.abs(hit.Position.Y - y) > 4
			then
				continue
			end
			local spot = hit.Position + Vector3.yAxis * 3.1
			if
				#workspace:GetPartBoundsInBox(CFrame.new(spot), Vector3.new(3.1, 5.2, 3.1), box)
				== 0
			then
				return hit.Position, hit.Instance:GetFullName()
			end
		end
	end
	return nil, "no clear ground"
end
function World.create(root: Instance): { [ProximityPrompt]: BasePart }
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "PostcardSpots", root
	local spots = {}
	for id, site in require(script.Parent.PostcardSites) do
		local pos, why = World.location(root, site)
		if not pos then
			warn("[Postcards]", id, why)
			continue
		end
		local anchor = Instance.new("Part")
		anchor.Name, anchor.Size, anchor.Position =
			id, Vector3.one * 0.35, pos + Vector3.yAxis * 2.8
		anchor.Transparency, anchor.Anchored, anchor.CanCollide, anchor.CanQuery, anchor.CanTouch =
			1, true, false, false, false
		anchor:SetAttribute("PostcardId", id)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.MaxActivationDistance, prompt.RequiresLineOfSight =
			"CollectPostcard", 9, false
		prompt.ActionText, prompt.ObjectText =
			Text.source("Postcard.Action"), Text.source("Postcard." .. id)
		prompt.Parent = anchor
		anchor.Parent = folder
		Collection:AddTag(anchor, "SamaraPostcardSpot")
		spots[prompt] = anchor
	end
	return spots
end
return World
