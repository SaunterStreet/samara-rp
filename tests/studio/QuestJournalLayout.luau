--!strict
-- Exercise rotation on detached native GUI instances. No change to the player's screen.
return function(testModule: any?)
	local journal = testModule
		or require(game.StarterPlayer.StarterPlayerScripts.Client.ui.QuestJournalFrame)
	local surface = Instance.new("SurfaceGui")
	surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	surface.CanvasSize = Vector2.new(1078, 627)
	local safe = Instance.new("Frame")
	safe.Size, safe.Parent = UDim2.fromScale(1, 1), surface
	local card, chapters = journal.create(safe)
	chapters.CanvasSize = UDim2.fromOffset(0, 1500)
	local title = Instance.new("TextLabel")
	title.TextSize, title.Size, title.Parent = 16, UDim2.new(1, -10, 0, 30), chapters
	local button = Instance.new("TextButton")
	button.Size, button.Parent = UDim2.new(1, -10, 0, 48), chapters
	chapters.CanvasPosition = Vector2.new(0, 176)
	local steps = {}
	for _, size in
		{
			Vector2.new(705, 280),
			Vector2.new(360, 582),
			Vector2.new(390, 786),
			Vector2.new(1920, 1022),
			Vector2.new(705, 280),
		}
	do
		surface.CanvasSize = size
		-- A detached surface has no renderer to request a layout pass.
		assert(
			safe.AbsoluteSize == size and card.AbsoluteSize.X > 0,
			"Journal layout has not settled"
		)
		task.wait()
		task.wait()
		local top = card.AbsolutePosition - safe.AbsolutePosition
		local bottom = top + card.AbsoluteSize
		assert(
			top.X >= 11 and top.Y >= 11 and bottom.X <= size.X - 11 and bottom.Y <= size.Y - 11,
			string.format(
				"Journal outside safe area at %s: %s..%s (safe frame %s)",
				tostring(size),
				tostring(top),
				tostring(bottom),
				tostring(safe.AbsoluteSize)
			)
		)
		assert(((top + bottom) / 2 - size / 2).Magnitude < 2, "Journal lost centre")
		assert(
			card:FindFirstChild("Chapters") == chapters
				and math.abs(chapters.CanvasPosition.Y - 176) < 1,
			"Lost reading position"
		)
		assert(
			title.TextSize * title.AbsoluteSize.Y / title.Size.Y.Offset >= 14
				and button.AbsoluteSize.Y >= 47.9
				and title.AbsoluteSize.X <= card.AbsoluteSize.X,
			"Text or target shrank"
		)
		table.insert(
			steps,
			{ size.X, size.Y, card.AbsoluteSize.X, card.AbsoluteSize.Y, chapters.CanvasPosition.Y }
		)
	end
	surface:Destroy()
	return steps
end
