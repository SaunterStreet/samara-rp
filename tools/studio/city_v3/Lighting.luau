--!strict
-- Reapply the city's saved afternoon light in Edit, including the built-in sky.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local CityLighting = {}

function CityLighting.install(): Sky
	assert(
		RunService:IsStudio() and not RunService:IsRunning(),
		"Install city lighting in Studio Edit"
	)

	Lighting.ClockTime = 15
	Lighting.GeographicLatitude = 53.2
	Lighting.GlobalShadows = true
	Lighting.Brightness = 2.1
	Lighting.ExposureCompensation = 0.05
	Lighting.OutdoorAmbient = Color3.fromRGB(143, 146, 153)
	Lighting.Ambient = Color3.fromRGB(88, 88, 93)

	local air = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	air.Density = 0.205
	air.Offset = 0.12
	air.Haze = 0.8
	air.Glare = 0.09
	air.Color = Color3.fromRGB(210, 225, 238)
	air.Decay = Color3.fromRGB(178, 167, 145)
	air.Parent = Lighting

	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
		or Instance.new("ColorCorrectionEffect")
	grade.Brightness = 0
	grade.Contrast = 0.035
	grade.Saturation = 0.035
	grade.TintColor = Color3.fromRGB(255, 250, 243)
	grade.Parent = Lighting

	local sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.SkyboxBk = "rbxasset://textures/sky/sky512_bk.tex"
	sky.SkyboxDn = "rbxasset://textures/sky/sky512_dn.tex"
	sky.SkyboxFt = "rbxasset://textures/sky/sky512_ft.tex"
	sky.SkyboxLf = "rbxasset://textures/sky/sky512_lf.tex"
	sky.SkyboxRt = "rbxasset://textures/sky/sky512_rt.tex"
	sky.SkyboxUp = "rbxasset://textures/sky/sky512_up.tex"
	sky.SunTextureId = "rbxasset://sky/sun.jpg"
	sky.MoonTextureId = "rbxasset://sky/moon.jpg"
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting
	return sky
end

return CityLighting
