--!strict
-- Execute on a local client with the complete deduplicated server prompt list.
-- The offscreen frame and cloned translator leave the player, viewport and language alone.
return function(prompts: { any }, width: number, height: number, lang: string, touch: boolean): any
	local pg = game.Players.LocalPlayer.PlayerGui
	local screen = Instance.new("ScreenGui")
	screen.Name, screen.ResetOnSpawn, screen.DisplayOrder = "MeasureMessageText", false, -100
	screen.ScreenInsets, screen.Parent = Enum.ScreenInsets.None, pg
	local panel = Instance.new("Frame")
	panel.Position, panel.Size, panel.BackgroundTransparency =
		UDim2.fromOffset(-width * 2, 0), UDim2.fromOffset(width, height), 1
	panel.Parent = screen
	local notice = assert(pg:FindFirstChild("Notice", true), "Notice screen must be running")
	local promptGui =
		assert(pg:FindFirstChild("InteractionPrompt"), "Interaction screen must be running")
	local sourceButton = promptGui:FindFirstChild("Interact") :: TextButton
	assert(sourceButton, "Interaction button missing")
	local copy = game.ReplicatedStorage.Shared.localization:Clone()
	copy.Parent = screen
	local Text = require(copy.Text)
	Text.setLocale(lang)
	local sources = require(copy.Sources)
	local playerUI = game.Players.LocalPlayer.PlayerScripts.Client.ui
	local layoutModule = playerUI:FindFirstChild("PromptLayout")
	local layout = if layoutModule then require(layoutModule) else nil
	local result = {
		toastCount = 0,
		promptCount = 0,
		failures = {},
		maxToastHeight = 0,
		maxPromptHeight = 0,
		width = width,
		height = height,
		lang = lang,
		touch = touch,
		auto = layout ~= nil,
	}
	local cases = {}
	for key in sources do
		-- Long labels and complete addresses, sums and names are allowed in receipts.
		local text = Text.text(key):gsub("{([%w_]+)}", function(k)
			if
				k == "stop"
				or k == "destination"
				or k == "place"
				or k == "address"
				or k == "street"
			then
				return if lang == "ru"
					then "Новопривокзальная улица, дом 117"
					else "117 Novoprivokzalnaya Street"
			elseif k == "player" or k == "name" then
				return "AlexandraSamarskaya"
			else
				return "123 456"
			end
		end)
		table.insert(cases, { toast = true, id = key, text = text })
	end
	for _, row in prompts do
		local text = (
			if touch
				then (if row.hold then Text.text("Text.3a314abafce7") else "")
				else row.key .. " · "
		) .. Text.display(row.action)
		if row.detail and row.object ~= "" then
			text ..= "\n" .. Text.display(row.object)
		end
		table.insert(cases, { toast = false, id = row.id, text = text, detail = row.detail })
	end
	local function measure()
		for first = 1, #cases, 48 do
			local entries = {}
			for i = first, math.min(#cases, first + 47) do
				local c = cases[i]
				local wrapper, label
				if c.toast then
					wrapper = notice:Clone()
					wrapper.Size = UDim2.fromOffset(math.min(480, width - 32), 42)
					wrapper.Position, wrapper.AnchorPoint =
						UDim2.new(0.5, 0, 1, -92), Vector2.new(0.5, 1)
					label = wrapper:FindFirstChildWhichIsA("TextLabel")
				else
					wrapper = sourceButton:Clone()
					label = wrapper.Face.Caption
					if layout then
						layout.caption(label)
						layout.fit(wrapper, label, Vector2.new(width, height), true)
					else
						wrapper.Size = UDim2.fromOffset(if height < 600 then 264 else 320, 52)
						wrapper.Position =
							UDim2.fromOffset((width - wrapper.Size.X.Offset) / 2, height - 72)
					end
					label.TextSize = if height < 600
						then (if c.detail then 14 else 16)
						else (if c.detail then 16 else 18)
				end
				wrapper.Visible, wrapper.Parent = true, panel
				label.Text = c.text
				table.insert(entries, { c, wrapper, label })
			end
			game:GetService("RunService").RenderStepped:Wait()
			if layout then
				for _, row in entries do
					if not row[1].toast then
						layout.fit(row[2], row[3], Vector2.new(width, height), true)
					end
				end
			end
			game:GetService("RunService").RenderStepped:Wait()
			for _, row in entries do
				local c, wrapper, label = row[1], row[2], row[3]
				local r, sz = label.AbsolutePosition - wrapper.AbsolutePosition, label.AbsoluteSize
				local box = wrapper.AbsoluteSize
				local outside = r.X < -1
					or r.Y < -1
					or r.X + sz.X > box.X + 1
					or r.Y + sz.Y > box.Y + 1
				if not label.TextFits or outside or box.Y > height - 110 then
					table.insert(result.failures, {
						id = c.id,
						kind = if c.toast then "toast" else "prompt",
						text = c.text,
						box = { box.X, box.Y },
						label = { sz.X, sz.Y },
						bounds = { label.TextBounds.X, label.TextBounds.Y },
						fits = label.TextFits,
					})
				end
				if c.toast then
					result.toastCount += 1
					result.maxToastHeight = math.max(result.maxToastHeight, box.Y)
				else
					result.promptCount += 1
					result.maxPromptHeight = math.max(result.maxPromptHeight, box.Y)
				end
				wrapper:Destroy()
			end
		end
	end
	local ok, reason = pcall(measure)
	screen:Destroy()
	assert(ok, tostring(reason))
	return result
end
