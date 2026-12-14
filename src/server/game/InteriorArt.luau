--!strict
-- Imported FBXs can be installed by the owner without overwriting Rojo templates.
local Art = {}
function Art.apply(room: Model, library: Instance?)
	local source = library and library:FindFirstChild(room.Name)
	if
		not source
		or not source:IsA("Model")
		or not source:FindFirstChildWhichIsA("MeshPart", true)
	then
		return
	end
	local templateBox, templateSize = room:GetBoundingBox()
	local meshBox, meshSize = source:GetBoundingBox()
	if (templateSize - meshSize).Magnitude > math.max(0.45, templateSize.Magnitude * 0.025) then
		warn("Interior FBX scale differs from template", room.Name, templateSize, meshSize)
		return
	end
	local copy = source:Clone()
	-- Retain native collisions, anchors, queue display and lights.
	for _, fixture in room:GetChildren() do
		if
			fixture:IsA("BasePart")
			and (fixture.Name:match("^Fixture_") or fixture.Name:match("^SignFace_"))
		then
			fixture.Transparency = 1
			for _, child in fixture:GetChildren() do
				if child:IsA("SurfaceGui") then
					child.Enabled = child:FindFirstChild("QueueBoard") ~= nil
					if child.Enabled then
						fixture.CFrame += fixture.CFrame.ZVector * 0.035
					end
				end
			end
		end
	end
	for _, part in copy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
		end
	end
	copy.Name = "ImportedVisual"
	copy:PivotTo(templateBox * meshBox:ToObjectSpace(source:GetPivot()))
	copy.Parent = room
end
return Art
