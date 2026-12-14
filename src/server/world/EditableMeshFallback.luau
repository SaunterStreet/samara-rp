--!strict
assert(
	game:GetService("RunService"):IsStudio() and game.GameId == 0,
	"Editable fallback is limited to unpublished Studio"
)

-- Offline Blender export -> real MeshParts. No uploads, external IDs or third-party meshes.
-- Each editable object is baked to DataModel-scoped static content, then released.
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local Library = {}
local templates: { [string]: { any } } = {}
local textures: { [string]: Content } = {}
local textureLoading: { [string]: boolean } = {}
local textureErrors: { [string]: string } = {}
local cache = Instance.new("Folder")
cache.Name = "VisualMeshTemplates"
cache.Parent = game:GetService("ServerStorage")
local function decode(value: string): buffer
	return EncodingService:Base64Decode(buffer.fromstring(value))
end

local function vector(data: buffer, offset: number, scale: number): Vector3
	return Vector3.new(
		buffer.readi16(data, offset),
		buffer.readi16(data, offset + 2),
		buffer.readi16(data, offset + 4)
	) / scale
end

local function texture(name: string): Content
	if textures[name] then
		return textures[name]
	end
	if textureLoading[name] then
		local deadline = os.clock() + 60
		while textureLoading[name] and os.clock() < deadline do
			task.wait()
		end
		assert(not textureLoading[name], "Atlas bake timeout: " .. name)
		assert(not textureErrors[name], textureErrors[name])
		return textures[name]
	end
	textureLoading[name] = true
	local ok, result = pcall(function(): Content
		local source = script.Parent.textures:FindFirstChild(name)
		assert(source and source:IsA("ModuleScript"), "Missing original texture: " .. name)
		local data = require(source)
		assert(data.Encoding == "ZstdRGBA8", "Unknown atlas encoding")
		local pixels =
			EncodingService:DecompressBuffer(decode(data.Pixels), Enum.CompressionAlgorithm.Zstd)
		assert(buffer.len(pixels) == data.Width * data.Height * 4, "Invalid atlas length")
		local image =
			AssetService:CreateEditableImage({ Size = Vector2.new(data.Width, data.Height) })
		assert(image, "Editable image creation budget exhausted")
		image:WritePixelsBuffer(Vector2.zero, Vector2.new(data.Width, data.Height), pixels)
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(image))
		image:Destroy()
		assert(
			status == Enum.CreateContentResult.Success,
			"Static atlas bake failed: " .. tostring(status)
		)
		cache:SetAttribute("AtlasBakeCount", (cache:GetAttribute("AtlasBakeCount") or 0) + 1)
		return content
	end)
	textureLoading[name] = nil
	if not ok then
		textureErrors[name] = tostring(result)
		error(result)
	end
	textures[name] = result
	return result
end

function Library.prepare(name: string): { any }
	if templates[name] then
		return templates[name]
	end
	local source = script.Parent.meshes:FindFirstChild(name)
	assert(source and source:IsA("ModuleScript"), "Missing original Blender export: " .. name)
	local parts = {}
	for _, data in require(source) do
		local mesh = AssetService:CreateEditableMesh()
		assert(mesh, "Editable mesh creation budget exhausted: " .. name)
		local vertexBuffer, normalBuffer, faceBuffer =
			decode(data.Vertices), decode(data.Normals), decode(data.Faces)
		local center = Vector3.new(data.Center[1], data.Center[2], data.Center[3])
		local vertices, normals, colors, uvs = {}, {}, {}, {}
		local uvBuffer = if data.Texture then decode(data.UVs) else nil
		local faceUVBuffer = if data.Texture then decode(data.FaceUVs) else nil
		if uvBuffer then
			for i = 0, data.UVCount - 1 do
				local value = if data.UVEncoding == "Float32"
					then Vector2.new(
						buffer.readf32(uvBuffer, i * 8),
						buffer.readf32(uvBuffer, i * 8 + 4)
					)
					else Vector2.new(
						buffer.readu16(uvBuffer, i * 4) / 65535,
						buffer.readu16(uvBuffer, i * 4 + 2) / 65535
					)
				uvs[i + 1] = mesh:AddUV(value)
			end
		end
		for i = 0, data.VertexCount - 1 do
			vertices[i + 1] = mesh:AddVertex(vector(vertexBuffer, i * 6, 100) - center)
		end
		for i = 0, data.NormalCount - 1 do
			normals[i + 1] = mesh:AddNormal(vector(normalBuffer, i * 6, 32767).Unit)
		end
		for i, color in data.Palette do
			colors[i] = mesh:AddColor(Color3.new(color[1], color[2], color[3]), 1)
		end
		for i = 0, data.FaceCount - 1 do
			local offset = i * 13
			local face = mesh:AddTriangle(
				vertices[buffer.readu16(faceBuffer, offset) + 1],
				vertices[buffer.readu16(faceBuffer, offset + 2) + 1],
				vertices[buffer.readu16(faceBuffer, offset + 4) + 1]
			)
			mesh:SetFaceNormals(face, {
				normals[buffer.readu16(faceBuffer, offset + 6) + 1],
				normals[buffer.readu16(faceBuffer, offset + 8) + 1],
				normals[buffer.readu16(faceBuffer, offset + 10) + 1],
			})
			local color = colors[buffer.readu8(faceBuffer, offset + 12) + 1]
			mesh:SetFaceColors(face, { color, color, color })
			if faceUVBuffer then
				mesh:SetFaceUVs(face, {
					uvs[buffer.readu16(faceUVBuffer, i * 6) + 1],
					uvs[buffer.readu16(faceUVBuffer, i * 6 + 2) + 1],
					uvs[buffer.readu16(faceUVBuffer, i * 6 + 4) + 1],
				})
			end
			if i % 1500 == 1499 then
				task.wait()
			end
		end
		local status, content = AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(
			status == Enum.CreateContentResult.Success,
			"Static mesh bake failed: " .. tostring(status)
		)
		local part = AssetService:CreateMeshPartAsync(content, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
		mesh:Destroy()
		part.Name, part.Anchored, part.Color = data.Name, true, Color3.new(1, 1, 1)
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.Material = (Enum.Material :: any)[data.Material]
		part.Transparency = data.Transparency
			or if data.Material == "Glass" then (if data.Texture then 0.38 else 0.18) else 0
		part.Reflectance = data.Reflectance or if data.Material == "Glass" then 0.08 else 0
		if data.Texture then
			part.TextureContent = texture(data.Texture)
			part:SetAttribute("OriginalTexture", data.Texture)
		end
		part:SetAttribute("BlenderAsset", name)
		part:SetAttribute("TintGroup", data.TintGroup)
		part:SetAttribute("Triangles", data.FaceCount)
		part.Parent = cache
		table.insert(parts, { part = part, center = center })
	end
	templates[name] = parts
	return parts
end

-- A bounded worker pool overlaps native bake requests; each editable mesh is released.
function Library.prepareAll(names: { string })
	local index, remaining = 0, math.min(3, #names)
	local failure: string? = nil
	for _ = 1, remaining do
		task.spawn(function()
			local ok, err = pcall(function()
				while true do
					index += 1
					local name = names[index]
					if not name then
						break
					end
					Library.prepare(name)
				end
			end)
			if not ok then
				failure = tostring(err)
			end
			remaining -= 1
		end)
	end
	while remaining > 0 do
		task.wait()
	end
	assert(not failure, failure)
end

function Library.place(
	name: string,
	parent: Instance,
	frame: CFrame,
	scale: (number | Vector3)?
): Model
	local model = Instance.new("Model")
	model.Name, model.ModelStreamingMode = name, Enum.ModelStreamingMode.Atomic
	local factor = if typeof(scale) == "Vector3" then scale else Vector3.one * (scale or 1)
	for _, entry in Library.prepare(name) do
		local part = entry.part:Clone()
		part.Size *= factor
		part.CFrame = frame * CFrame.new(entry.center * factor)
		part.Parent = model
	end
	model.WorldPivot = frame
	model.Parent = parent
	return model
end

function Library.attach(name: string, parent: Model, root: BasePart): Model
	local model = Library.place(name, parent, root.CFrame)
	for _, object in model:GetChildren() do
		if object:IsA("BasePart") then
			object.Massless, object.Anchored = true, false
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = root, object, object
		end
	end
	return model
end

local paintBase: buffer? = nil
local paintTextures: { [string]: Content } = {}
local paintLoading: { [string]: boolean } = {}
local paintErrors: { [string]: string } = {}
local function paintTexture(color: Color3): Content
	local key = string.format(
		"%d:%d:%d",
		math.round(color.R * 255),
		math.round(color.G * 255),
		math.round(color.B * 255)
	)
	if paintTextures[key] then
		return paintTextures[key]
	end
	if paintLoading[key] then
		local deadline = os.clock() + 60
		while paintLoading[key] and os.clock() < deadline do
			task.wait()
		end
		assert(not paintLoading[key], "Paint bake timeout")
		assert(not paintErrors[key], paintErrors[key])
		return paintTextures[key]
	end
	paintLoading[key] = true
	local ok, result = pcall(function(): Content
		if not paintBase then
			local data = require(script.Parent.textures.SamaraSurfaceAtlas)
			local original = EncodingService:DecompressBuffer(
				decode(data.Pixels),
				Enum.CompressionAlgorithm.Zstd
			)
			local base = buffer.create(256 * 256 * 4)
			-- Original white paint slot: x=768..1023, engine y=0..255.
			for y = 0, 255 do
				buffer.copy(base, y * 1024, original, (y * 1024 + 768) * 4, 1024)
			end
			paintBase = base
		end
		local base = paintBase :: buffer
		local pixels = buffer.create(buffer.len(base))
		for y = 0, 255 do
			for x = 0, 255 do
				local offset = (y * 256 + x) * 4
				buffer.writeu8(pixels, offset, math.round(buffer.readu8(base, offset) * color.R))
				buffer.writeu8(
					pixels,
					offset + 1,
					math.round(buffer.readu8(base, offset + 1) * color.G)
				)
				buffer.writeu8(
					pixels,
					offset + 2,
					math.round(buffer.readu8(base, offset + 2) * color.B)
				)
				buffer.writeu8(pixels, offset + 3, 255)
			end
			if y % 32 == 31 then
				task.wait()
			end
		end
		local editable = AssetService:CreateEditableImage({ Size = Vector2.new(256, 256) })
		assert(editable, "Paint image budget exhausted")
		editable:WritePixelsBuffer(Vector2.zero, Vector2.new(256, 256), pixels)
		local status, content =
			AssetService:CreateDataModelContentAsync(Content.fromObject(editable))
		editable:Destroy()
		assert(
			status == Enum.CreateContentResult.Success,
			"Paint bake failed: " .. tostring(status)
		)
		cache:SetAttribute("PaintBakeCount", (cache:GetAttribute("PaintBakeCount") or 0) + 1)
		return content
	end)
	paintLoading[key] = nil
	if not ok then
		paintErrors[key] = tostring(result)
		error(result)
	end
	paintTextures[key] = result
	return result
end

function Library.tint(model: Model, group: string, color: Color3)
	local painted: Content? = nil
	for _, object in model:GetDescendants() do
		if object:IsA("MeshPart") and object:GetAttribute("TintGroup") == group then
			-- TextureContent overrides BasePart.Color in this engine. Retain the
			-- original paint grain in a small shared baked texture for each color.
			painted = painted or paintTexture(color)
			object.TextureContent, object.Color = painted, Color3.new(1, 1, 1)
			object:SetAttribute("AppliedTint", color)
		end
	end
end

return Library
