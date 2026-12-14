--!strict
local Input = game:GetService("UserInputService")
local Audio = require(script.Parent.Parent.audio.AudioController)
local Feedback = {}
local last: { [string]: number } = {}
local overlays = {
	"CivicOverlay",
	"CityMapOpen",
	"DealerOverlay",
	"HUDOverlay",
	"LegacyOverlay",
	"SchoolOverlay",
}

function Feedback.play(key: string, muted: boolean?)
	if muted then
		return
	end
	if key == "Click" then
		key = "UIClick"
	elseif key == "Success" then
		key = "UISuccess"
	end
	local now = os.clock()
	if now - (last[key] or -math.huge) < 0.12 then
		return
	end
	last[key] = now
	Audio.play(key)
end

function Feedback.tap(button: GuiButton)
	if button:GetAttribute("SilentTap") then
		return
	end
	Feedback.play("UIClick")
end

function Feedback.attach(gui: PlayerGui): () -> ()
	local buttons: { [GuiButton]: RBXScriptConnection } = {}
	local events: { RBXScriptConnection } = {}
	local touches: { [InputObject]: Vector3 } = {}
	local previous = ""
	local queued, alive = false, true
	local function screen()
		for _, key in overlays do
			if gui:GetAttribute(key) then
				return key
			end
		end
		return ""
	end
	previous = screen()
	local function navigation()
		if queued then
			return
		end
		queued = true
		task.defer(function()
			queued = false
			if not alive then
				return
			end
			local active = screen()
			if active ~= previous then
				Feedback.play(
					if previous == "" then "UIOpen" elseif active == "" then "UIClose" else "UISwipe"
				)
				previous = active
			end
		end)
	end
	local function watch(o: Instance)
		if not o:IsA("GuiButton") or buttons[o] or o:GetAttribute("ThemedSound") then
			return
		end
		local root = o:FindFirstAncestorOfClass("ScreenGui")
		if not root or root.Name == "TouchGui" or root.Name == "DrivingControls" then
			return
		end
		buttons[o] = o.Activated:Connect(function()
			Feedback.tap(o)
		end)
	end
	for _, o in gui:GetDescendants() do
		watch(o)
	end
	table.insert(events, gui.DescendantAdded:Connect(watch))
	table.insert(
		events,
		gui.DescendantRemoving:Connect(function(o)
			if o:IsA("GuiButton") and buttons[o] then
				buttons[o]:Disconnect()
				buttons[o] = nil
			end
		end)
	)
	for _, key in overlays do
		table.insert(events, gui:GetAttributeChangedSignal(key):Connect(navigation))
	end
	table.insert(
		events,
		Input.TouchStarted:Connect(function(input)
			if screen() == "" then
				return
			end
			for _, o in gui:GetGuiObjectsAtPosition(input.Position.X, input.Position.Y) do
				local list = if o:IsA("ScrollingFrame")
					then o
					else o:FindFirstAncestorOfClass("ScrollingFrame")
				if list and list.Name ~= "VolumeSliders" then
					touches[input] = input.Position
					break
				end
			end
		end)
	)
	table.insert(
		events,
		Input.TouchEnded:Connect(function(input)
			local start = touches[input]
			touches[input] = nil
			if start and (input.Position - start).Magnitude >= 48 then
				Feedback.play("UISwipe")
			end
		end)
	)
	return function()
		alive = false
		for _, e in events do
			e:Disconnect()
		end
		for _, e in buttons do
			e:Disconnect()
		end
		table.clear(touches)
	end
end

return Feedback
