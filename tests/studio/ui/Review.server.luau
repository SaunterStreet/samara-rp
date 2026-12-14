--!strict
-- Only used by ui-preview.project.json, never by the game project.
if not game:GetService("RunService"):IsStudio() then
	return
end
local AssetService = game:GetService("AssetService")
local ids = require(script.AssetIds)
local assets = Instance.new("Folder")
assets.Name = "UIReviewArtAssets"
for i, key in { "43:105:113", "183:178:163", "142:83:71", "55:65:78" } do
	assets:SetAttribute("Paint" .. i, ids.PaintTextures[key])
end
local m = Instance.new("Model")
m.Name, m.WorldPivot = "Volna", CFrame.identity
local remaining = #ids.Assets.VolnaBody.Parts
local failure: string? = nil
for _, row in ids.Assets.VolnaBody.Parts do
	task.spawn(function()
		local ok, reason = pcall(function()
			local p = AssetService:CreateMeshPartAsync(Content.fromUri(row.MeshId), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
			p.Name, p.Size = row.Name, Vector3.new(unpack(row.Size))
			p.CFrame = CFrame.new(Vector3.new(unpack(row.Center))) * CFrame.Angles(0, math.pi, 0)
			p.TextureID, p.Material = row.TextureId, (Enum.Material :: any)[row.Material]
			p.Transparency, p.Reflectance = row.Transparency, row.Reflectance
			p.Anchored, p.CanCollide = true, false
			if row.TintGroup then
				p:SetAttribute("TintGroup", row.TintGroup)
			end
			if row.TintGroup == "VehiclePaint" then
				p.TextureID = ids.PaintTextures["43:105:113"]
			end
			p.Parent = m
		end)
		if not ok then
			failure = tostring(reason)
		end
		remaining -= 1
	end)
end
while remaining > 0 do
	task.wait()
end
assert(not failure, failure)
for _, x in { -4.1, 4.1 } do
	for _, z in { -4.55, 4.55 } do
		local tire = Instance.new("Part")
		tire.Name, tire.Shape = "ReviewTire", Enum.PartType.Cylinder
		tire.Size, tire.CFrame = Vector3.new(0.9, 2.65, 2.65), CFrame.new(x, 0.65, z)
		tire.Anchored, tire.CanCollide, tire.Color = true, false, Color3.fromRGB(33, 43, 48)
		tire.Parent = m
		local rim = tire:Clone()
		rim.Name, rim.Size, rim.Color =
			"ReviewRim", Vector3.new(0.94, 1.7, 1.7), Color3.fromRGB(188, 202, 205)
		rim.Parent = m
		local hub = rim:Clone()
		hub.Name, hub.Size, hub.Color =
			"ReviewHub", Vector3.new(0.98, 0.6, 0.6), Color3.fromRGB(67, 83, 88)
		hub.Parent = m
	end
end
m.Parent = assets
assets.Parent = game:GetService("ReplicatedStorage")
