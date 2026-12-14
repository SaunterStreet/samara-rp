--!strict
-- One definition of modal ownership for all world input consumers.
local State = {}
State.Attributes = {
	"CivicOverlay",
	"CommunityOverlay",
	"BusinessOverlay",
	"PhotoOverlay",
	"LifestyleOverlay",
	"HouseholdOverlay",
	"PostGiftOverlay",
	"SchoolOverlay",
	"LegacyOverlay",
	"HUDOverlay",
	"DealerOverlay",
	"CityMapOpen",
	"TimetableOpen",
	"ArrivalActive",
	"WelcomeTourActive",
	"FairBasketOpen",
	"FairGamesOpen",
}
function State.blocked(pg: PlayerGui): boolean
	for _, name in State.Attributes do
		if pg:GetAttribute(name) == true then
			return true
		end
	end
	local dev = pg:FindFirstChild("DevPanel")
	local frame = dev and dev:FindFirstChild("Frame")
	return dev ~= nil
		and (
			dev:FindFirstChild("ProfileConfirmation") ~= nil
			or (frame ~= nil and frame:IsA("GuiObject") and frame.Visible)
		)
end
-- Roblox draws its hotbar above ScreenGuis. Keep the previous inventory setting
-- until the last overlapping modal has closed.
function State.watchBackpack(pg: PlayerGui): () -> ()
	local starter = game:GetService("StarterGui")
	local previous: boolean? = nil
	local connections = {}
	local function restore()
		if previous ~= nil then
			starter:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, previous)
			previous = nil
		end
	end
	local function refresh()
		for _, attr in State.Attributes do
			if pg:GetAttribute(attr) == true then
				if previous == nil then
					previous = starter:GetCoreGuiEnabled(Enum.CoreGuiType.Backpack)
					starter:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
				end
				return
			end
		end
		restore()
	end
	for _, attr in State.Attributes do
		table.insert(connections, pg:GetAttributeChangedSignal(attr):Connect(refresh))
	end
	refresh()
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		restore()
	end
end
return State
