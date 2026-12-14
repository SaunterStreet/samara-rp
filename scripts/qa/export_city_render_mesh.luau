--!strict
-- Read-only mesh snapshot for city_facade_islands.py. Returns an in-memory
-- binary buffer with a vertex and triangle count, normalised points and indices.
-- RequestStreamAroundAsync and publication are unnecessary in Studio Edit.
return function(part: MeshPart): buffer
	local editable =
		assert(game:GetService("AssetService"):CreateEditableMeshAsync(part.MeshContent))
	local points, faces = editable:GetVertices(), editable:GetFaces()
	local center, size = editable:GetCenter(), editable:GetSize()
	local data = buffer.create(8 + 12 * (#points + #faces))
	buffer.writeu32(data, 0, #points)
	buffer.writeu32(data, 4, #faces)
	local cursor = 8
	local indices = {}
	for i, vertex in points do
		indices[vertex] = i - 1
		local pos = editable:GetPosition(vertex) - center
		buffer.writef32(data, cursor, pos.X / math.max(size.X, 1e-6))
		buffer.writef32(data, cursor + 4, pos.Y / math.max(size.Y, 1e-6))
		buffer.writef32(data, cursor + 8, pos.Z / math.max(size.Z, 1e-6))
		cursor += 12
	end
	for _, face in faces do
		for _, vertex in editable:GetFaceVertices(face) do
			buffer.writeu32(data, cursor, indices[vertex])
			cursor += 4
		end
	end
	editable:Destroy()
	return data
end
