--!strict
-- Edit-only import setup for the original Vokzal_Samara FBX.
-- Select its single top Model, named Vokzal_Samara. This script never moves it.
local RunService = game:GetService("RunService")
local Selection = game:GetService("Selection")
local ChangeHistoryService = game:GetService("ChangeHistoryService")

local visualNames = {
	"Forecourt",
	"Lower_Frames",
	"West_Wing",
	"Tower_Ribs",
	"Tower_Lower",
	"East_Wing",
	"Tower_Crown",
	"Upper_Frames",
	"Dome_Spire",
	"Signage",
	"Tower_Details",
	"Hall",
	"Rear_Concourse",
	"Platform",
	"Platform_Canopy",
}
local colliderNames = {
	"COL_Floor",
	"COL_Hall_Floor",
	"COL_Platform_Floor",
	"COL_Hall_Left",
	"COL_Hall_Right",
	"COL_Front_Left",
	"COL_Front_Right",
	"COL_Front_Header",
	"COL_Exit_Left",
	"COL_Exit_Right",
	"COL_Exit_Header",
	"COL_Concourse_Left",
	"COL_Concourse_Right",
	"COL_Concourse_Header",
	"COL_Tower",
	"COL_Tower_Upper",
	"COL_West",
	"COL_East",
	"COL_Ramp",
}

if RunService:IsRunning() then
	warn("configure_vokzal: run only in Studio Edit mode.")
	return
end
local selected = Selection:Get()
if #selected ~= 1 or not selected[1]:IsA("Model") or selected[1].Name ~= "Vokzal_Samara" then
	warn("configure_vokzal: select one Model named Vokzal_Samara.")
	return
end
local model = selected[1] :: Model
local expected: { [string]: boolean } = {}
for _, name in visualNames do
	expected[name] = false
end
for _, name in colliderNames do
	expected[name] = true
end
local parts: { [string]: MeshPart } = {}
for _, child in model:GetDescendants() do
	if child:IsA("BasePart") then
		if not child:IsA("MeshPart") or expected[child.Name] == nil or parts[child.Name] then
			warn(`configure_vokzal: unexpected or duplicate part {child.Name}; no changes applied.`)
			return
		end
		parts[child.Name] = child
	end
end
for name, collider in expected do
	local part = parts[name]
	if part == nil then
		warn(`configure_vokzal: missing {name}; import without Merge Meshes.`)
		return
	end
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if collider and (part.TextureID ~= "" or surface) then
		warn(`configure_vokzal: {name} unexpectedly has a texture; no changes applied.`)
		return
	end
	if not collider and part.TextureID == "" and (not surface or surface.ColorMap == "") then
		warn(`configure_vokzal: {name} has no baseColor texture; reimport with textures/.`)
		return
	end
end
local recording = ChangeHistoryService:TryBeginRecording(
	"ConfigureOriginalVokzal",
	"Configure Vokzal materials and collision"
)
if not recording then
	warn("configure_vokzal: could not begin Undo recording.")
	return
end
for name, collider in expected do
	local part = parts[name]
	part.Anchored = true
	part.CanTouch = false
	part.CanCollide = collider
	part.CanQuery = collider
	part.CastShadow = not collider
	part.Material = if not collider
			and (name == "Tower_Ribs" or name == "Upper_Frames" or name == "Lower_Frames")
		then Enum.Material.Metal
		else Enum.Material.SmoothPlastic
	part.Color = if collider then Color3.fromRGB(128, 128, 128) else Color3.new(1, 1, 1)
	part.Transparency = if collider then 1 else 0
	if collider then
		part.CollisionFidelity = if name == "COL_Ramp" or name == "COL_Tower_Upper"
			then Enum.CollisionFidelity.Hull
			else Enum.CollisionFidelity.Box
	end
end
ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
print(
	"Vokzal_Samara v2 configured: 15 visual meshes, 19 collision proxies. Native import and R15 passage still need testing."
)
