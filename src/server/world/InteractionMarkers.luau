--!strict
-- Presentation only: retain authoritative prompt positions/actions, remove box pickups.
local Info = require(game:GetService("ReplicatedStorage").Shared.world.MarkerInfo)
local Markers = {}
function Markers.prepare(city: any)
	local active = {}
	for _, p in city.prompts do
		active[p] = true
	end
	local function hide(part: BasePart)
		part.Transparency, part.CanCollide, part.CanTouch, part.CanQuery = 1, false, false, false
		for _, v in part:GetDescendants() do
			if v:IsA("SurfaceGui") or v:IsA("BillboardGui") then
				v.Enabled = false
			end
		end
	end
	for i, v in city.model:GetDescendants() do
		if v:IsA("ProximityPrompt") then
			local parent = v.Parent
			local orphan = (v.Name == "Passport" or v.Name == "Bank" or v.Name == "PhoneShop")
				and not active[v]
			if orphan then
				v.Enabled = false
			end
			if
				parent
				and parent:IsA("BasePart")
				and parent.Name ~= "QueueTerminal"
				and (
					parent.Name:match("Terminal$")
					or parent.Name:match("CivicDesk$")
					or parent.Name:match("^Delivery_")
				)
			then
				hide(parent)
			end
			if not orphan then
				local icon, title = Info.describe(v)
				v:SetAttribute("MarkerIcon", icon)
				v:SetAttribute("MarkerTitle", title)
			end
		end
		if
			v:IsA("BasePart")
			and (
				v.Name:match("ServicePlate$")
				or v.Name == "SortALabel"
				or v.Name == "SortBLabel"
				or v.Name == "BlankLabel"
				or v.Name == "FoldLabel"
				or v.Name == "SealLabel"
				or v.Name == "DispatchLabel"
				or v.Name == "PackALabel"
				or v.Name == "PackBLabel"
			)
		then
			hide(v)
		end
		if i % 1000 == 0 then
			task.wait()
		end
	end
end
return Markers
