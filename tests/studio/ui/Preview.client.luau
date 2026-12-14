--!strict
-- Manual Studio review only. This file is outside the production Rojo tree.
-- Install tests/studio/ui as a temporary StarterPlayerScripts/SamaraUIReview folder,
-- with UI copied from src/client/ui and optional ArtAssets/Volna from uploaded meshes.
-- Disable game bootstraps during the isolated review; restore them after Stop.
if not game:GetService("RunService"):IsStudio() then
	return
end
local player = game:GetService("Players").LocalPlayer
if not script.Parent:FindFirstChild("ArtAssets") then
	local source = game:GetService("ReplicatedStorage"):WaitForChild("UIReviewArtAssets", 30)
	assert(source, "UI review car failed to load; check the isolated review server Output")
	local assets = source:Clone()
	assets.Name, assets.Parent = "ArtAssets", script.Parent
end
local cleanup = require(script.Parent.Gallery).start(player, script.Parent)
script.Destroying:Connect(cleanup)
