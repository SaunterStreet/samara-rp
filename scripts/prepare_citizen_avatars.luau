--!strict
-- Edit-only bake of free, official Roblox avatar catalog assets (ASSET_SOURCES.md).
assert(not game:GetService("RunService"):IsRunning(), "Stop Play before baking avatars")
local templates = game.ServerStorage:WaitForChild("CreatorStoreTemplates")
local old = templates:FindFirstChild("CitizenAvatars")
if old then
	old:Destroy()
end
local folder = Instance.new("Folder")
folder.Name, folder.Parent = "CitizenAvatars", templates
local outfits = {
	{ 398635081, 398633812, 9244021842 },
	{ 398633584, 382537569, 7193448258 },
	{ 144076358, 398635338, 63690008 },
	{ 398634295, 398634487, 7193442167 },
	{ 4047886060, 382538503, 2956239660 },
	{ 382538059, 144076760, 3814474927 },
	{ 3670737444, 398633812, 376526888 },
	{ 398633584, 398634487, 9243992729 },
	{ 398635081, 382537950, 9174355709 },
}
for index, row in outfits do
	local d = Instance.new("HumanoidDescription")
	local woman = index == 2 or index == 4 or index == 5 or index == 7
	if woman then
		d.Torso, d.LeftArm, d.RightArm, d.LeftLeg, d.RightLeg =
			86499666, 86499716, 86499698, 86499753, 86499793
	else
		d.Torso, d.LeftArm, d.RightArm, d.LeftLeg, d.RightLeg =
			86500008, 86500054, 86500036, 86500064, 86500078
	end
	d.Shirt, d.Pants, d.HairAccessory = row[1], row[2], tostring(row[3])
	d.HeightScale, d.WidthScale, d.DepthScale =
		0.9 + (index % 3) * 0.04, 0.8 + (index % 2) * 0.08, 0.9
	local skin = ({
		Color3.fromRGB(241, 202, 170),
		Color3.fromRGB(207, 154, 115),
		Color3.fromRGB(143, 97, 70),
	})[(index - 1) % 3 + 1]
	d.HeadColor, d.LeftArmColor, d.RightArmColor, d.TorsoColor, d.LeftLegColor, d.RightLegColor =
		skin, skin, skin, skin, skin, skin
	local model = game.Players:CreateHumanoidModelFromDescriptionAsync(d, Enum.HumanoidRigType.R15)
	model.Name, model.Parent = string.format("Citizen%02d", index), folder
	d:Destroy()
	for _, p in model:GetDescendants() do
		if
			p:IsA("LuaSourceContainer")
			or p:IsA("Tool")
			or p:IsA("PackageLink")
			or p:IsA("Animation")
			or p:IsA("HumanoidDescription")
			or p:IsA("TouchTransmitter")
			or p:IsA("BindableFunction")
			or p:IsA("Camera")
			or p.ClassName == "Status"
		then
			p:Destroy()
		end
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p:SetAttribute("NpcCanCollide", p.CanCollide)
			p.Anchored, p.Massless, p.CanCollide, p.CanTouch, p.CanQuery =
				true, true, false, false, false
		end
		for _, tag in p:GetTags() do
			p:RemoveTag(tag)
		end
	end
	model:PivotTo(CFrame.identity)
end
