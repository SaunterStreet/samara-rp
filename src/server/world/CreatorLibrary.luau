--!strict
-- Audited, source-controlled visuals only. Never load Creator Store code at runtime.
local storage = game:GetService("ServerStorage")
local Library = {}
local aliases: { [string]: string } = {
	VolnaBody = "VolnaClassicBody",
	ParkedHatchBody = "YantarHatchBody",
	ParkedVanBody = "KurganVanBody",
}
local function template(name: string): Model?
	local root = storage:FindFirstChild("CreatorStoreTemplates")
	local found = root and root:FindFirstChild(aliases[name] or name)
	return if found and found:IsA("Model") then found else nil
end
function Library.has(name: string): boolean
	return template(name) ~= nil
end
function Library.prepare(name: string): { any }
	local model = template(name)
	assert(model, "Missing audited Creator Store template: " .. name)
	local entries = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(
				entries,
				{ part = part, center = part.Position, rotation = part.CFrame.Rotation }
			)
		end
	end
	assert(#entries > 0, "Empty Creator Store template: " .. name)
	return entries
end
function Library.preload(names: { string }): { Instance }
	local models: { Instance } = {}
	local seen: { [Instance]: boolean } = {}
	for _, name in names do
		local model = template(name)
		if model and not seen[model] then
			seen[model] = true
			table.insert(models, model)
		end
	end
	return models
end
return Library
