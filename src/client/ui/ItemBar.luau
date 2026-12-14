--!strict
-- Our own item bar instead of the Roblox hotbar: Russian names, a picture of each item,
-- number keys on a keyboard, one tap on a phone. The phone lives on its own HUD button,
-- so it is not repeated here. Items are put away automatically in a vehicle.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local Replicated = game:GetService("ReplicatedStorage")
local Theme = require(script.Parent.Theme)
local E = require(script.Parent.Elements)
local ModalState = require(script.Parent.ModalState)
local Catalog = require(Replicated.Shared.civic.LifestyleCatalog)
local L10n = require(Replicated.Shared.localization.Text)

local Bar = {}

local ORDER =
	{ "OrderBox", "Bag", "Pizza", "Bread", "Apple", "Coffee", "Water", "Folder", "Umbrella" }
local KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
}
local SLOT = 58

local function hideCoreBar()
	for _ = 1, 20 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
			return
		end
		task.wait(0.5)
	end
end

local function rank(id: string): number
	return table.find(ORDER, id) or #ORDER + 1
end

-- A small 3D picture of the item itself.
local function picture(parent: GuiObject, tool: Tool)
	local view = Instance.new("ViewportFrame")
	view.Name, view.BackgroundTransparency = "Picture", 1
	view.Size, view.Position = UDim2.fromOffset(40, 36), UDim2.new(0.5, -20, 0, 4)
	view.Ambient, view.LightColor = Color3.fromRGB(190, 190, 190), Color3.new(1, 1, 1)
	view.Parent = parent
	local model = Instance.new("Model")
	for _, part in tool:GetChildren() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local copy = part:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("DataModelMesh") and not child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			copy.Anchored = true
			copy.Parent = model
		end
	end
	model.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	camera.Parent = view
	view.CurrentCamera = camera
	if #model:GetChildren() > 0 then
		local cf, size = model:GetBoundingBox()
		local distance = size.Magnitude / (2 * math.tan(math.rad(15))) + 0.2
		local eye = cf.Position + Vector3.new(0.55, 0.45, 1).Unit * distance
		camera.CFrame = CFrame.lookAt(eye, cf.Position)
	end
end

function Bar.start(): () -> ()
	task.spawn(hideCoreBar)
	local player = Players.LocalPlayer
	local pg = player:WaitForChild("PlayerGui") :: PlayerGui
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.DisplayOrder = "ItemBar", false, 5
	gui.IgnoreGuiInset = false
	gui.Parent = pg
	local row = E.frame(gui, "Row", UDim2.new(0.5, 0, 1, -10), UDim2.fromOffset(0, SLOT + 18))
	row.AnchorPoint = Vector2.new(0.5, 1)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = row

	-- Holding food shows a big "Eat" button next to the bar: no need to know about clicks.
	local eat = Instance.new("TextButton")
	eat.Name, eat.AnchorPoint, eat.Visible = "Eat", Vector2.new(0, 1), false
	eat.Size, eat.Position = UDim2.fromOffset(120, SLOT), UDim2.new(0.5, 0, 1, -28)
	eat.BackgroundColor3, eat.TextColor3 = Theme.Colors.ButtonAccent, Theme.Colors.OnAccent
	eat.FontFace, eat.TextSize, eat.AutoButtonColor = Theme.Fonts.Strong, 18, true
	E.corner(eat, 12)
	eat.Parent = gui
	local tools: { Tool } = {}
	local slots: { [Tool]: TextButton } = {}
	local connections: { RBXScriptConnection } = {}

	local function humanoid(): Humanoid?
		local char = player.Character
		return char and char:FindFirstChildOfClass("Humanoid")
	end
	local function held(): Tool?
		local char = player.Character
		return char and char:FindFirstChildWhichIsA("Tool")
	end
	local function toggle(tool: Tool)
		local h = humanoid()
		if not h or h.SeatPart then
			return
		end
		if tool.Parent == player.Character then
			h:UnequipTools()
		else
			h:EquipTool(tool)
		end
	end

	local function rebuild()
		table.clear(tools)
		local seen = {}
		for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
			if container then
				for _, t in container:GetChildren() do
					local id = t:GetAttribute("LifestyleItem")
					if t:IsA("Tool") and type(id) == "string" and id ~= "Phone" and not seen[t] then
						seen[t] = true
						table.insert(tools, t)
					end
				end
			end
		end
		table.sort(tools, function(a, b)
			return rank(a:GetAttribute("LifestyleItem") :: string)
				< rank(b:GetAttribute("LifestyleItem") :: string)
		end)
		for t, slot in slots do
			if not seen[t] then
				slot:Destroy()
				slots[t] = nil
			end
		end
		for i, t in tools do
			local slot = slots[t]
			if not slot then
				local s = Instance.new("TextButton")
				s.Name, s.Text, s.AutoButtonColor = "Slot", "", false
				s.Size = UDim2.fromOffset(SLOT, SLOT + 18)
				s.BackgroundColor3, s.BackgroundTransparency = Theme.Colors.HUD, Theme.Glass.HUD
				E.corner(s, 12)
				local stroke = E.stroke(s, Theme.Colors.Border, 1)
				stroke.Name = "Edge"
				picture(s, t)
				local key =
					E.label(s, "", 6, 2, 16, 16, 14, Theme.Colors.HUDMuted, Theme.Fonts.Strong)
				key.Name = "Key"
				local name = E.label(
					s,
					"",
					2,
					SLOT - 4,
					SLOT - 4,
					20,
					14,
					Theme.Colors.HUDText,
					Theme.Fonts.Strong
				)
				name.Name, name.TextXAlignment, name.TextScaled =
					"Name", Enum.TextXAlignment.Center, true
				local limit = Instance.new("UITextSizeConstraint")
				limit.MaxTextSize, limit.MinTextSize, limit.Parent = 13, 9, name
				s.Activated:Connect(function()
					toggle(t)
				end)
				s.Parent = row
				slots[t] = s
				slot = s
			end
			slot.LayoutOrder = i
			local id = t:GetAttribute("LifestyleItem") :: string
			local item = Catalog.Items[id];
			(slot:FindFirstChild("Name") :: TextLabel).Text = if item
				then L10n.text(item.key)
				else t.Name
			local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled;
			(slot:FindFirstChild("Key") :: TextLabel).Text = if touch or i > #KEYS
				then ""
				else tostring(i)
		end
		row.Size = UDim2.fromOffset(#tools * (SLOT + 8), SLOT + 18)
		-- The eat button sits right of the bar, clear of notices above it.
		eat.Position = UDim2.new(0.5, #tools * (SLOT + 8) / 2 + 6, 1, -28)
	end

	local function refresh()
		local h = humanoid()
		local seated = h ~= nil and h.SeatPart ~= nil
		if seated and held() then
			h:UnequipTools()
		end
		row.Visible = #tools > 0
			and not seated
			and not ModalState.blocked(pg)
			and pg:GetAttribute("HudMenuOpen") ~= true
			and pg:GetAttribute("VehicleMenuOpen") ~= true
		local current = held()
		local food = current and Catalog.Items[current:GetAttribute("LifestyleItem") :: any]
		eat.Visible = row.Visible and food ~= nil and food.food == true
		if eat.Visible then
			eat.Text = L10n.text("PX.Eat")
		end
		for t, slot in slots do
			-- A tool can replicate before its parts do: draw its picture once they arrive.
			local view = slot:FindFirstChild("Picture")
			local model = view and view:FindFirstChildOfClass("Model")
			if view and model and #model:GetChildren() == 0 and #t:GetChildren() > 1 then
				view:Destroy()
				picture(slot, t)
			end
			local edge = slot:FindFirstChild("Edge") :: UIStroke
			local on = t == current
			edge.Color = if on then Theme.Colors.HUDAccessory else Theme.Colors.Border
			edge.Thickness = if on then 2 else 1
			slot.BackgroundColor3 = if on then Theme.Colors.Sun else Theme.Colors.HUD
		end
	end

	local watched: { [Instance]: { RBXScriptConnection } } = {}
	local function watch(container: Instance?)
		if not container or watched[container] then
			return
		end
		watched[container] = {
			container.ChildAdded:Connect(function()
				task.defer(rebuild)
			end),
			container.ChildRemoved:Connect(function()
				task.defer(rebuild)
			end),
		}
		container.Destroying:Once(function()
			for _, c in watched[container] or {} do
				c:Disconnect()
			end
			watched[container] = nil
		end)
	end
	local function attach()
		watch(player:FindFirstChildOfClass("Backpack"))
		watch(player.Character)
		rebuild()
	end
	eat.Activated:Connect(function()
		local tool = held()
		if tool then
			tool:Activate()
		end
	end)
	attach()
	table.insert(
		connections,
		player.CharacterAdded:Connect(function()
			task.defer(attach)
		end)
	)
	table.insert(
		connections,
		player.ChildAdded:Connect(function(child)
			if child:IsA("Backpack") then
				task.defer(attach)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed or UserInputService:GetFocusedTextBox() then
				return
			end
			local i = table.find(KEYS, input.KeyCode)
			if i and tools[i] and row.Visible then
				toggle(tools[i])
			end
		end)
	)
	local offLanguage = L10n.changed(rebuild)
	local elapsed = 0
	table.insert(
		connections,
		game:GetService("RunService").Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed >= 0.15 then
				elapsed = 0
				refresh()
			end
		end)
	)
	return function()
		offLanguage()
		for _, c in connections do
			c:Disconnect()
		end
		for _, list in watched do
			for _, c in list do
				c:Disconnect()
			end
		end
		gui:Destroy()
	end
end

return table.freeze(Bar)
