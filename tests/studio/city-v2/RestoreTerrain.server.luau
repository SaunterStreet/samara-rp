--!strict

-- Restores baked voxels; no runtime procedural terrain generation.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then
	return
end
local started = os.clock()
local region = game:GetService("ServerStorage"):WaitForChild("CityV2TerrainRegion") :: TerrainRegion
local min = region:GetAttribute("MinCell")
assert(typeof(min) == "Vector3", "Baked terrain must declare MinCell")
workspace.Terrain:PasteRegion(region, Vector3int16.new(min.X, min.Y, min.Z), true)
workspace.Terrain.WaterColor = Color3.fromRGB(48, 116, 138)
workspace.Terrain.WaterTransparency = 0.25
workspace.Terrain.WaterWaveSize, workspace.Terrain.WaterWaveSpeed = 0.08, 5
workspace.Terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(117, 95, 62))
workspace:SetAttribute("CityV2TerrainRestoreSeconds", os.clock() - started)
workspace:SetAttribute("CityV2TerrainRevision", region:GetAttribute("Revision"))
workspace:SetAttribute("CityV2TerrainRestored", true)
