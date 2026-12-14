--!strict
local RS = game.ReplicatedStorage
local Shared = RS.Shared
local Text = require(Shared.localization.Text)
local Catalog = require(Shared.civic.LifestyleCatalog)
local Art = require(Shared.civic.LifestyleArt)
local UI = script.Parent.Parent.ui
local E, Button, Card, Theme =
	require(UI.Elements), require(UI.Button), require(UI.Card), require(UI.Theme)
local PanelScroll = require(UI.PanelScroll)
local Sound = require(UI.SoundFeedback)
local Atelier = require(script.Parent.AtelierView)
local Input = game:GetService("UserInputService")
local Screen = {}
local function preview(parent: Instance, player: Player, id: string?, look: any?, state: any?)
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Preview"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Theme.Colors.Canvas
	frame.BorderSizePixel = 0
	frame.Ambient, frame.LightColor = Color3.fromRGB(195, 196, 185), Color3.fromRGB(255, 247, 230)
	frame.LightDirection = Vector3.new(-1, -1, -1)
	frame.Parent = parent
	E.corner(frame, 12)
	local world = Instance.new("WorldModel")
	world.Parent = frame
	local model: Model
	if id then
		local tool = Art.item(id)
		model = Instance.new("Model")
		for _, p in tool:GetChildren() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.Parent = model
			end
		end
		tool:Destroy()
	else
		local ch = player.Character
		if not ch then
			return
		end
		local archive = ch.Archivable
		ch.Archivable = true
		model = ch:Clone()
		ch.Archivable = archive
		for _, obj in model:GetDescendants() do
			if
				obj:IsA("LuaSourceContainer")
				or obj:IsA("Tool")
				or obj:IsA("BillboardGui")
				or obj.Name == "ShiftUniform"
				or obj.Name == "ShiftRole"
			then
				obj:Destroy()
			elseif obj:IsA("BasePart") then
				obj.Anchored = true
			end
		end
		model:PivotTo(CFrame.identity)
		Art.dress(model, look)
	end
	model.Parent = world
	local center, sz = model:GetBoundingBox()
	local target = center.Position
	local cam = Instance.new("Camera")
	cam.FieldOfView = 37
	local offset = if id
		then Vector3.new(1, 0.45, -1.9).Unit * math.max(sz.X, sz.Y, sz.Z) * 1.95
		else Vector3.new(-0.25, 0.06, -1).Unit * sz.Y * 1.9
	cam.CFrame = CFrame.lookAt(target + offset, target)
	cam.Parent = frame
	frame.CurrentCamera = cam
	if state then
		frame.Active = true
		local function orbit()
			local angle = state.angle
			cam.CFrame = CFrame.lookAt(
				target + Vector3.new(math.sin(angle), 0.055, -math.cos(angle)).Unit * sz.Y * 1.85,
				target
			)
		end
		orbit()
		local finger: InputObject? = nil
		local prev = 0
		frame.InputBegan:Connect(function(i)
			if
				i.UserInputType == Enum.UserInputType.Touch
				or i.UserInputType == Enum.UserInputType.MouseButton1
			then
				finger = i
				prev = i.Position.X
			end
		end)
		local change = Input.InputChanged:Connect(function(i)
			if
				finger
				and (
					i == finger
					or (
						finger.UserInputType == Enum.UserInputType.MouseButton1
						and i.UserInputType == Enum.UserInputType.MouseMovement
					)
				)
			then
				state.angle += (i.Position.X - prev) * 0.015
				prev = i.Position.X
				orbit()
			end
		end)
		local ended = Input.InputEnded:Connect(function(i)
			if finger == i then
				finger = nil
			end
		end)
		frame.Destroying:Connect(function()
			change:Disconnect()
			ended:Disconnect()
		end)
	end
end
function Screen.create(player: Player, openPhone: () -> ()): () -> ()
	local pg = player.PlayerGui
	local remote = RS:WaitForChild("CityLifestyle") :: RemoteEvent
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled, gui.Parent =
		"CityLifestyle", false, 58, false, pg
	local data: any
	local slot = 1
	local atelier = { category = "Top", angle = -0.22, gridY = 0, slot = 1 }
	local selected: any
	local status: string?
	local inFlight = false
	local screen: Frame?
	local function close()
		gui.Enabled = false
		pg:SetAttribute("LifestyleOverlay", false)
		data = nil
		selected = nil
		inFlight = false
		if screen then
			screen:Destroy()
			screen = nil
		end
	end
	local draw
	local function readLook()
		selected = table.clone(data.looks[tostring(slot)] or {})
		for _, c in Catalog.Categories do
			selected[c] = selected[c] or "Original"
		end
	end
	draw = function()
		if not data or not gui.Enabled then
			return
		end
		local scrollY = 0
		local prior = screen and screen:FindFirstChildWhichIsA("ScrollingFrame", true)
		if prior then
			scrollY = prior.CanvasPosition.Y
		end
		if screen then
			screen:Destroy()
		end
		local viewport = gui.AbsoluteSize
		local w, h = math.min(730, viewport.X - 20), math.min(550, viewport.Y - 14)
		screen = Card.create(gui, UDim2.new(0.5, -w / 2, 0.5, -h / 2), UDim2.fromOffset(w, h))
		local shell = screen :: Frame
		E.label(
			shell,
			Text.text("PX.Store." .. data.shop),
			15,
			4,
			w - 90,
			46,
			22,
			Theme.Colors.Ink,
			Theme.Fonts.Heading
		)
		local quit = Button.create(
			shell,
			"×",
			UDim2.fromOffset(w - 57, 4),
			UDim2.fromOffset(48, 48),
			close,
			true
		)
		quit.Name = "CloseLifestyle"
		local clothing = data.shop == "Clothes"
		local book = Catalog.Stores[data.shop] or {}
		if clothing then
			atelier.slot = slot
			Atelier.draw(
				shell,
				w,
				h,
				data,
				atelier,
				selected,
				status,
				function(stand, state)
					preview(stand, player, nil, selected, state)
				end,
				draw,
				function(i)
					slot = i
					readLook()
					status = nil
					draw()
				end,
				function()
					if not inFlight then
						inFlight = true
						remote:FireServer("Save", data.token, slot, selected)
					end
				end
			)
			return
		end
		local top = 54
		local body = PanelScroll.body(shell, top, w, h - top - 54, #book * 77 + 4)
		do
			for index, id in book do
				local row = E.frame(
					body,
					"Item_" .. id,
					UDim2.fromOffset(8, (index - 1) * 77),
					UDim2.fromOffset(w - 22, 72),
					Theme.Colors.Canvas
				)
				local thumb =
					E.frame(row, "Thumbnail", UDim2.fromOffset(2, 3), UDim2.fromOffset(64, 64))
				preview(thumb, player, id, nil)
				E.label(
					row,
					Text.text(Catalog.Items[id].key),
					74,
					2,
					w - 203,
					64,
					17,
					Theme.Colors.Ink,
					Theme.Fonts.Strong
				)
				local buy = Button.create(
					row,
					Text.money(data.prices[id]),
					UDim2.new(1, -106, 0, 11),
					UDim2.fromOffset(100, 48),
					function()
						if not inFlight then
							inFlight = true
							remote:FireServer("Buy", data.token, id)
						end
					end
				)
				buy.Name = "Buy" .. id
			end
		end
		local message = if status
				and (
					status == "Bought"
					or status == "Saved"
					or status == "Funds"
					or status == "Full"
				)
			then Text.text("PX.Status." .. status)
			else Text.money(data.cash)
		E.label(
			shell,
			message,
			14,
			h - 49,
			w - 28,
			45,
			16,
			Theme.Colors.AccentEdge,
			Theme.Fonts.Strong
		)
		local scroll = body.Parent :: ScrollingFrame
		scroll.CanvasPosition = Vector2.new(0, scrollY)
	end
	local conn = remote.OnClientEvent:Connect(function(stage, info)
		if stage == "Phone" then
			close()
			openPhone()
			return
		end
		if stage ~= "Shop" then
			return
		end
		local fresh = not data or data.shop ~= info.shop
		data = info
		status = info.status
		inFlight = false
		if fresh then
			atelier.category, atelier.gridY, atelier.angle = "Top", 0, -0.22
			slot = math.max(1, data.active)
			readLook()
		end
		if status == "Bought" or status == "Saved" then
			Sound.play("Success")
		end
		gui.Enabled = true
		pg:SetAttribute("LifestyleOverlay", true)
		draw()
	end)
	-- Parenting the first card can resolve the ScreenGui size synchronously on a new
	-- device. Let that render finish before replacing its card for the final viewport.
	local resizeQueued = false
	local resized = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if resizeQueued or not gui.Enabled then
			return
		end
		resizeQueued = true
		task.defer(function()
			resizeQueued = false
			if gui.Parent and gui.Enabled then
				draw()
			end
		end)
	end)
	local watchers: { RBXScriptConnection } = {}
	local seen: { [Instance]: RBXScriptConnection } = {}
	local function localName(t: Instance)
		if t:IsA("Tool") then
			local item = Catalog.Items[t:GetAttribute("LifestyleItem")]
			if item then
				t.Name = Text.text(item.key)
			end
		end
	end
	local function watch(container: Instance?)
		if not container then
			return
		end
		for _, child in container:GetChildren() do
			localName(child)
		end
		if seen[container] then
			return
		end
		seen[container] = container.ChildAdded:Connect(localName)
		container.Destroying:Once(function()
			if seen[container] then
				seen[container]:Disconnect()
				seen[container] = nil
			end
		end)
	end
	local function refreshNames()
		watch(player.Character)
		watch(player:FindFirstChildOfClass("Backpack"))
	end
	refreshNames()
	table.insert(watchers, player.CharacterAdded:Connect(watch))
	table.insert(
		watchers,
		player.ChildAdded:Connect(function(child)
			if child:IsA("Backpack") then
				watch(child)
			end
		end)
	)
	local off = Text.changed(function()
		refreshNames()
		draw()
	end)
	return function()
		conn:Disconnect()
		for _, listener in seen do
			listener:Disconnect()
		end
		for _, watcher in watchers do
			watcher:Disconnect()
		end
		resized:Disconnect()
		off()
		close()
		gui:Destroy()
	end
end
return Screen
