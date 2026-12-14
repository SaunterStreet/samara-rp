--!strict
local StreetText = {}
function StreetText.install(city: Instance, _palette: Instance)
	local site = city.Industrial.CityV3.Construction_008
	local sign = site:FindFirstChild("Указатель")
	if sign then
		local label = sign:FindFirstChildWhichIsA("TextLabel", true)
		if label then
			label.Text = "Приём на смену"
		end
	end
	for _, v in site.FacadeDetails.FunctionSign:GetDescendants() do
		if v:IsA("TextLabel") then
			v.Text = if v.Text == "Контора" or v.Text == "УЧАСТОК № 3"
				then "УЧАСТОК № 3"
				else "КОНТОРА ПРОРАБА"
		end
	end
	local report = { labels = 0, changed = 0, blank = 0, signs = {} }
	local owner = city:FindFirstChild("Center")
	local roads = city:FindFirstChild("Roads")
	local equipment = roads and roads:FindFirstChild("OrderEquipment")
	for _, label in city:GetDescendants() do
		if not label:IsA("TextLabel") then
			continue
		end
		local surface = label:FindFirstAncestorWhichIsA("SurfaceGui")
		if not surface then
			continue
		end
		if
			equipment
			and surface:IsDescendantOf(equipment)
			and label.Name == "Legend"
			and label.Text == ""
			and surface:FindFirstChildWhichIsA("Frame")
		then
			-- Existing drawn symbols keep their artwork and original Edit hierarchy.
			label.Visible = false
			continue
		end
		report.labels += 1
		if not label.Text:match("%S") then
			report.blank += 1
		end
		if owner and label:IsDescendantOf(owner) then
			continue
		end
		local changed = false
		if label.Font ~= Enum.Font.GothamBold and label.Font ~= Enum.Font.GothamMedium then
			label.Font = Enum.Font.GothamMedium
			changed = true
		end
		if label.TextTruncate ~= Enum.TextTruncate.None then
			label.TextTruncate = Enum.TextTruncate.None
			label.TextScaled = true
			changed = true
		end
		if
			surface.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud
			and surface.PixelsPerStud < 40
		then
			surface.PixelsPerStud = 48
			changed = true
		end
		if changed then
			report.changed += 1
			table.insert(report.signs, label:GetFullName())
		end
	end
	return game.HttpService:JSONEncode(report)
end
return StreetText
