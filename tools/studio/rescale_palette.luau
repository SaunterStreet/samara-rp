--!strict
-- Existing, already metre-normalized Workspace.Palette only. Relative ScaleTo.
-- This does not perform the separate universal raw-import correction 1/0.28.
local RunService = game:GetService("RunService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local factors: { [string]: number } = {
	["Administration_RP"] = 1.076923077,
	["Center_Bank"] = 1.120000000,
	["Center_Cafe"] = 1.076923077,
	["Center_Cafe_Terrace"] = 1.820000000,
	["Center_Hospital"] = 1.076923077,
	["Center_Mall"] = 1.120000000,
	["Center_Market"] = 1.076923077,
	["Center_Merchant_Brick"] = 1.033846154,
	["Center_Merchant_Corner"] = 1.000000000,
	["Center_Police"] = 1.060606061,
	["Center_Stalinka_Avenue"] = 1.000000000,
	["Center_Stalinka_Corner"] = 1.000000000,
	["Clinic_RP"] = 1.076923077,
	["Depot_Bus"] = 1.000000000,
	["Depot_Tram"] = 1.000000000,
	["Factory_Workshop"] = 1.000000000,
	["GasStation_Lakoil"] = 1.000000000,
	["GasStation_Totneft"] = 1.000000000,
	["Night_bathhouse_log"] = 1.056603774,
	["Night_brick_country_house"] = 1.000000000,
	["Night_hangar"] = 1.000000000,
	["Night_house_brick"] = 1.000000000,
	["Night_house_dacha"] = 1.000000000,
	["Night_house_dacha_Sage"] = 1.000000000,
	["Night_house_dacha_Sand"] = 1.000000000,
	["Night_house_wood_forest"] = 1.000000000,
	["Night_house_wood_gable"] = 1.000000000,
	["Night_house_wood_gable_Sage"] = 1.000000000,
	["Night_house_wood_gable_Sand"] = 1.000000000,
	["Night_house_wood_old"] = 1.000000000,
	["Night_house_wood_old_Sage"] = 1.000000000,
	["Night_house_wood_old_Sand"] = 1.000000000,
	["Night_house_wood_ornate"] = 1.000000000,
	["Night_house_wood_ornate_Sage"] = 1.000000000,
	["Night_house_wood_ornate_Sand"] = 1.000000000,
	["Night_house_wood_porch"] = 1.000000000,
	["Night_kiosk_90s"] = 1.000000000,
	["Night_metal_garage"] = 1.000000000,
	["Night_metal_garage_Sage"] = 1.000000000,
	["Night_metal_garage_Sand"] = 1.000000000,
	["Night_post_office"] = 1.000000000,
	["Night_post_office_Sage"] = 1.000000000,
	["Night_post_office_Sand"] = 1.000000000,
	["Night_school"] = 1.076923077,
	["Night_school_Sage"] = 1.076923077,
	["Night_school_Sand"] = 1.076923077,
	["Night_shed"] = 1.000000000,
	["Night_site_cabin"] = 1.200000000,
	["Night_warehouse"] = 1.000000000,
	["Police_RP"] = 1.076923077,
	["Vokzal_Samara"] = 1.000000000,
	["brick-yard-garage"] = 1.000000000,
	["car-showroom"] = 1.060606061,
	["khrushchevka-5"] = 1.000000000,
	["khrushchevka-small"] = 0.902777778,
	["panel-9-121"] = 1.000000000,
	["panel-9-box"] = 1.000000000,
	["panel-9-gostinka"] = 1.000000000,
	["panel-9-mykolaiv"] = 1.000000000,
	["panel-9-pivdennyy"] = 1.000000000,
	["stalinka"] = 1.000000000,
	["supermarket"] = 1.000000000,
	["BMV_30"] = 1.000000000,
	["BMV_36"] = 1.000000000,
	["Bulka"] = 1.000000000,
	["Hondach_Hatch"] = 1.000000000,
	["Kosulya_Next"] = 1.000000000,
	["Ladya_Niva"] = 1.053763500,
	["Lira_3205"] = 1.000000000,
	["Lira_677"] = 1.000000000,
	["Lug_4202"] = 1.096853696,
	["Taiota_Sedan"] = 0.988577351,
	["Taiota_Sport"] = 1.000000000,
	["Tatran_3"] = 1.000000000,
	["Volzhanka_21"] = 0.989605001,
	["Volzhanka_3110"] = 0.977412754,
	["Voz_2101"] = 1.000000000,
	["Voz_2106"] = 1.000000000,
	["Voz_2107"] = 1.000000000,
	["Zarya_9"] = 1.000000000,
}
local oldHeight: { [string]: number } = {
	["Administration_RP"] = 55.714000,
	["Center_Bank"] = 25.904000,
	["Center_Cafe"] = 18.903000,
	["Center_Cafe_Terrace"] = 10.893000,
	["Center_Hospital"] = 49.821000,
	["Center_Mall"] = 37.723000,
	["Center_Market"] = 19.152000,
	["Center_Merchant_Brick"] = 31.767000,
	["Center_Merchant_Corner"] = 53.571000,
	["Center_Police"] = 42.857000,
	["Center_Stalinka_Avenue"] = 55.000000,
	["Center_Stalinka_Corner"] = 61.071000,
	["Clinic_RP"] = 55.714000,
	["Depot_Bus"] = 24.393000,
	["Depot_Tram"] = 24.393000,
	["Factory_Workshop"] = 24.393000,
	["GasStation_Lakoil"] = 32.143000,
	["GasStation_Totneft"] = 32.143000,
	["Night_bathhouse_log"] = 13.336000,
	["Night_brick_country_house"] = 34.868000,
	["Night_hangar"] = 45.284000,
	["Night_house_brick"] = 20.312000,
	["Night_house_dacha"] = 16.071000,
	["Night_house_dacha_Sage"] = 16.071000,
	["Night_house_dacha_Sand"] = 16.071000,
	["Night_house_wood_forest"] = 32.856000,
	["Night_house_wood_gable"] = 21.863000,
	["Night_house_wood_gable_Sage"] = 21.863000,
	["Night_house_wood_gable_Sand"] = 21.863000,
	["Night_house_wood_old"] = 23.465000,
	["Night_house_wood_old_Sage"] = 23.465000,
	["Night_house_wood_old_Sand"] = 23.465000,
	["Night_house_wood_ornate"] = 18.038000,
	["Night_house_wood_ornate_Sage"] = 18.038000,
	["Night_house_wood_ornate_Sand"] = 18.038000,
	["Night_house_wood_porch"] = 17.857000,
	["Night_kiosk_90s"] = 13.571000,
	["Night_metal_garage"] = 13.197000,
	["Night_metal_garage_Sage"] = 13.197000,
	["Night_metal_garage_Sand"] = 13.197000,
	["Night_post_office"] = 30.472000,
	["Night_post_office_Sage"] = 30.472000,
	["Night_post_office_Sand"] = 30.472000,
	["Night_school"] = 55.714000,
	["Night_school_Sage"] = 55.714000,
	["Night_school_Sand"] = 55.714000,
	["Night_shed"] = 10.714000,
	["Night_site_cabin"] = 9.464000,
	["Night_warehouse"] = 17.943000,
	["Police_RP"] = 55.714000,
	["Vokzal_Samara"] = 360.000000,
	["brick-yard-garage"] = 11.315000,
	["car-showroom"] = 12.472000,
	["khrushchevka-5"] = 76.770000,
	["khrushchevka-small"] = 30.917000,
	["panel-9-121"] = 116.964000,
	["panel-9-box"] = 124.015000,
	["panel-9-gostinka"] = 128.179000,
	["panel-9-mykolaiv"] = 131.489000,
	["panel-9-pivdennyy"] = 130.270000,
	["stalinka"] = 59.545000,
	["supermarket"] = 23.655000,
	["BMV_30"] = 4.813000,
	["BMV_36"] = 4.647000,
	["Bulka"] = 7.561000,
	["Hondach_Hatch"] = 4.714000,
	["Kosulya_Next"] = 8.603000,
	["Ladya_Niva"] = 5.835000,
	["Lira_3205"] = 10.292000,
	["Lira_677"] = 10.766000,
	["Lug_4202"] = 10.925000,
	["Taiota_Sedan"] = 5.261000,
	["Taiota_Sport"] = 4.550000,
	["Tatran_3"] = 19.192000,
	["Volzhanka_21"] = 6.617000,
	["Volzhanka_3110"] = 5.292000,
	["Voz_2101"] = 4.905000,
	["Voz_2106"] = 5.244000,
	["Voz_2107"] = 4.934000,
	["Zarya_9"] = 12.024000,
}
local needsReimport: { [string]: boolean } = {
	["Administration_RP"] = true,
	["Center_Bank"] = true,
	["Center_Cafe_Terrace"] = true,
	["Center_Merchant_Brick"] = true,
	["Clinic_RP"] = true,
	["Factory_Workshop"] = true,
	["GasStation_Lakoil"] = true,
	["GasStation_Totneft"] = true,
	["Night_brick_country_house"] = true,
	["Night_hangar"] = true,
	["Night_house_brick"] = true,
	["Night_house_dacha"] = true,
	["Night_house_dacha_Sage"] = true,
	["Night_house_dacha_Sand"] = true,
	["Night_house_wood_forest"] = true,
	["Night_house_wood_gable"] = true,
	["Night_house_wood_gable_Sage"] = true,
	["Night_house_wood_gable_Sand"] = true,
	["Night_house_wood_old"] = true,
	["Night_house_wood_old_Sage"] = true,
	["Night_house_wood_old_Sand"] = true,
	["Night_house_wood_ornate"] = true,
	["Night_house_wood_ornate_Sage"] = true,
	["Night_house_wood_ornate_Sand"] = true,
	["Night_house_wood_porch"] = true,
	["Night_kiosk_90s"] = true,
	["Night_metal_garage"] = true,
	["Night_metal_garage_Sage"] = true,
	["Night_metal_garage_Sand"] = true,
	["Night_post_office"] = true,
	["Night_post_office_Sage"] = true,
	["Night_post_office_Sand"] = true,
	["Night_school"] = true,
	["Night_school_Sage"] = true,
	["Night_shed"] = true,
	["Night_warehouse"] = true,
	["Police_RP"] = true,
	["brick-yard-garage"] = true,
	["car-showroom"] = true,
	["khrushchevka-5"] = true,
	["khrushchevka-small"] = true,
	["panel-9-121"] = true,
	["panel-9-box"] = true,
	["panel-9-gostinka"] = true,
	["panel-9-mykolaiv"] = true,
	["panel-9-pivdennyy"] = true,
	["stalinka"] = true,
	["supermarket"] = true,
	["Ladya_Niva"] = true,
	["Taiota_Sport"] = true,
}
if RunService:IsRunning() then
	warn("rescale_palette: Edit mode only.")
	return
end
local palette = workspace:FindFirstChild("Palette")
if not palette or not (palette:IsA("Folder") or palette:IsA("Model")) then
	warn("rescale_palette: Workspace.Palette is missing.")
	return
end
local models: { Model } = {}
for _, child in palette:GetDescendants() do
	if child:IsA("Model") and factors[child.Name] then
		local outer = child.Parent
		local nested = false
		while outer and outer ~= palette do
			if outer:IsA("Model") and factors[outer.Name] then
				nested = true
			end
			outer = outer.Parent
		end
		if not nested then
			table.insert(models, child)
		end
	end
end
local changes: { { model: Model, factor: number } } = {}
for _, model in models do
	local factor = factors[model.Name]
	if needsReimport[model.Name] then
		warn(
			`{model.Name}: doorway/mesh/signage changed; ScaleTo alone cannot reproduce it. Reimport this asset from 10_rescaled.`
		)
	end
	if
		model:GetAttribute("ScaleAuditRevision") == "2026-11-11"
		or math.abs(factor - 1) < 0.000001
	then
		continue
	end
	if not model:FindFirstChildWhichIsA("BasePart", true) then
		warn(`{model.Name}: empty model; skipped.`)
		continue
	end
	local height = model:GetExtentsSize().Y
	local expected = oldHeight[model.Name]
	if math.abs(height / expected - 1) > 0.16 then
		warn(
			`{model.Name}: height {height} differs from old metre-normalized {expected}; skipped. Check the common 1/0.28 import correction.`
		)
		continue
	end
	table.insert(changes, { model = model, factor = factor })
end
if #changes == 0 then
	print("rescale_palette: no relative scale changes.")
	return
end
local recording =
	ChangeHistoryService:TryBeginRecording("ScaleAudit20261111", "Rescale old Palette models")
if not recording then
	warn("rescale_palette: could not start Undo recording.")
	return
end
for _, change in changes do
	local model = change.model
	model:ScaleTo(model:GetScale() * change.factor)
	model:SetAttribute("ScaleAuditRevision", "2026-11-11")
end
ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
print(
	`rescale_palette: scaled {#changes} model(s). Geometry repairs still require selective reimport.`
)
