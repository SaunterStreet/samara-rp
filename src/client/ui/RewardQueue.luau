--!strict
local UI = script.Parent
local E, Theme, Icon, Motion, Feedback =
	require(UI.Elements),
	require(UI.Theme),
	require(UI.Icon),
	require(UI.Motion),
	require(UI.SoundFeedback)
local Text = require(game.ReplicatedStorage.Shared.localization.Text)
local Layout = require(UI.HUDLayout)
local Touch = game:GetService("UserInputService")
local Rewards = {}
function Rewards.create(
	parent: Instance,
	request: (string, string?) -> (),
	blocked: () -> boolean
): any
	local queue, seen = {}, {}
	local active: any
	local card: Frame?
	local remaining = 0
	local previousTick = os.clock()
	local queuedNotices = {}
	local pg = parent.Parent
	local function geometry()
		local layout =
			Layout.measure(parent.AbsoluteSize.X, parent.AbsoluteSize.Y, Touch.TouchEnabled)
		local width = layout.questWidth
		local x = layout.questX
		if layout.portrait then
			x = layout.margin + layout.mapSize + layout.gap
			width = parent.AbsoluteSize.X - x - layout.margin
		end
		return UDim2.fromOffset(x, layout.questY + layout.questH + layout.gap), width
	end
	local api = {}
	function api.tick()
		local now = os.clock()
		local elapsed = now - previousTick
		previousTick = now
		if card then
			if card.Visible then
				remaining -= elapsed
			end
			local at, width = geometry()
			card.Position = at
			card.Size = UDim2.fromOffset(width, card.Size.Y.Offset)
			card.Visible = not blocked()
			pg:SetAttribute("NoticeVisible", card.Visible)
		end
		if card and remaining <= 0 then
			card:Destroy()
			card = nil
			if active.Id then
				request("AckQuestReward", active.Id)
			else
				queuedNotices[active.Title] = nil
			end
			pg:SetAttribute("NoticeVisible", false)
			active = nil
		end
		if card or blocked() or #queue == 0 then
			return
		end
		local receipt = table.remove(queue, 1)
		active = receipt
		local at, width = geometry()
		local frame = E.frame(
			parent,
			if receipt.Id then "RewardToast" else "Notice",
			at,
			UDim2.fromOffset(width, 52),
			Theme.Colors.Surface
		)
		frame.Active = false
		frame.ZIndex = 55
		E.corner(frame, 14)
		E.stroke(frame, Theme.Colors.Accent, 1)
		-- Plain notices are city news and hints, not passport documents.
		Icon.create(frame, if receipt.Id then "Trophy" else "Quest", 10, 12, 27)
		local value = if receipt.RewardText
			then receipt.RewardText
			elseif (receipt.Money or 0) > 0 then "+" .. Text.money(receipt.Money)
			else ""
		local title = E.label(
			frame,
			receipt.Title .. (if value ~= "" then " · " .. value else ""),
			48,
			6,
			width - 58,
			40,
			16,
			Theme.Colors.Ink,
			Theme.Fonts.Strong
		)
		title.Size = UDim2.new(1, -58, 0, 40)
		title.AutomaticSize = Enum.AutomaticSize.Y
		title:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if frame.Parent then
				frame.Size =
					UDim2.fromOffset(frame.Size.X.Offset, math.max(52, title.AbsoluteSize.Y + 12))
			end
		end)
		card = frame
		remaining = receipt.Duration or 3.3
		pg:SetAttribute("NoticeVisible", true)
		if receipt.Id or receipt.Sound then
			Feedback.play(receipt.Sound or "Reward")
		end
		Motion.enter(frame)
	end
	function api.notice(title: string, duration: number?, sound: string?)
		if title ~= "" and not queuedNotices[title] then
			queuedNotices[title] = true
			table.insert(queue, { Title = title, Duration = duration, Sound = sound })
		end
	end
	function api.update(receipts: any)
		local outstanding = {}
		for _, receipt in receipts or {} do
			outstanding[receipt.Id] = true
			if not seen[receipt.Id] then
				seen[receipt.Id] = true
				table.insert(queue, receipt)
			end
		end
		for id in seen do
			if not outstanding[id] then
				seen[id] = nil
			end
		end
		api.tick()
	end
	function api.isOpen(): boolean
		return false
	end
	function api.destroy()
		if card then
			card:Destroy()
			card = nil
		end
		pg:SetAttribute("NoticeVisible", false)
		table.clear(queue)
	end
	return api
end
return Rewards
