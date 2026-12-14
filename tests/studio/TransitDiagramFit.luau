--!strict
-- Inspect the transit line list while its diagram is open at the initial scroll position.
return function(list: ScrollingFrame)
	local diagram = list:FindFirstChildWhichIsA("Frame")
	local first: TextButton? = nil
	for _, item in list:GetChildren() do
		if
			item:IsA("TextButton")
			and item.Active
			and (not first or item.LayoutOrder < first.LayoutOrder)
		then
			first = item
		end
	end
	assert(diagram and first, "Expected the route diagram followed by a selectable line")
	assert(list.CanvasPosition.Y < 1, "Open the diagram at its initial scroll position")
	local low, high = math.huge, -math.huge
	for _, segment in diagram:GetChildren() do
		if segment:IsA("Frame") then
			low, high =
				math.min(low, segment.Position.Y.Offset), math.max(high, segment.Position.Y.Offset)
		end
	end
	local height = diagram.AbsoluteSize.Y
	assert(
		height >= 40 and high - low >= 12 and low >= 0 and high <= height,
		"Collapsed or cropped urban route drawing"
	)
	local start = first.AbsolutePosition.Y - list.AbsolutePosition.Y
	assert(
		start >= height - 1 and start + first.AbsoluteSize.Y <= list.AbsoluteSize.Y + 1,
		"First route requires scrolling"
	)
	return {
		height = height,
		rowTop = start,
		rowBottom = start + first.AbsoluteSize.Y,
		list = list.AbsoluteSize.Y,
		segments = #diagram:GetChildren(),
		firstRoute = first.Text,
	}
end
