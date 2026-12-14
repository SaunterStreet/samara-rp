--!strict
-- Edit Command Bar, after importing the GLBs under a single selected folder/model.
-- Read-only: prints a JSON patch; no uploads, deletion or place publication.
local selection = game:GetService("Selection"):Get()
assert(#selection == 1, "Select the imported package root")
local result: any = { Parts = {}, PaintTextures = {} }
for _, part in selection[1]:GetDescendants() do
	if not part:IsA("MeshPart") then continue end
	local name = part.Name:gsub("_Node$", ""):gsub("_Geometry$", "")
	local appearance = part:FindFirstChildOfClass("SurfaceAppearance")
	local texture = if appearance and appearance.ColorMap ~= "" then appearance.ColorMap else part.TextureID
	assert(part.MeshId:match("^rbxassetid://[1-9]%d*$"), "Mesh not uploaded: " .. name)
	assert(texture:match("^rbxassetid://[1-9]%d*$"), "Texture not uploaded: " .. name)
	local color = name:match("^Paint_(%d+_%d+_%d+)$")
	if color then
		result.PaintTextures[color:gsub("_", ":")] = texture
	else
		assert(not result.Parts[name], "Duplicate imported name: " .. name)
		result.Parts[name] = { MeshId = part.MeshId, TextureId = texture }
	end
end
return game:GetService("HttpService"):JSONEncode(result)
