--!strict
-- LightingStyle replaces the deprecated, non-scriptable Technology property.
-- Set that property in the place, never from a LocalScript.
-- Low settings avoid sun shadow updates; the engine scales the remaining light.
local Lighting = game:GetService("Lighting")
local Input = game:GetService("UserInputService")
local Quality = {}

function Quality.start(): () -> ()
	local settings = UserSettings():GetService("UserGameSettings")
	local function update()
		local level = settings.SavedQualityLevel.Value
		local shadows = if level == 0 then not Input.TouchEnabled else level >= 4
		Lighting.GlobalShadows = shadows
	end
	update()
	local changed = settings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(update)
	local touchChanged = Input:GetPropertyChangedSignal("TouchEnabled"):Connect(update)
	return function()
		changed:Disconnect()
		touchChanged:Disconnect()
	end
end

return Quality
