--!strict
local Collection = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Catalog = require(game.ReplicatedStorage.Shared.world.PostcardCatalog)
local Theme = require(script.Parent.Parent.ui.Theme)
local E = require(script.Parent.Parent.ui.Elements)
local Signs = {}
function Signs.start(): () -> ()
	local player = Players.LocalPlayer
	local positions = {}
	for index, row in Catalog do
		positions[row.Id] = index
	end
	local active: { [Instance]: BillboardGui } = {}
	local listeners: { [Instance]: RBXScriptConnection } = {}
	local function refresh(anchor: Instance, gui: BillboardGui)
		local id = positions[anchor.Name]
		local missing = id
			and bit32.band(player:GetAttribute("PostcardMask") or 0, bit32.lshift(1, id - 1))
				== 0
		local visible = player:GetAttribute("PostcardUnlocked") == true and missing == true
		gui.Enabled = visible
		local prompt = anchor:FindFirstChild("CollectPostcard")
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = visible
		end
	end
	local function bind(anchor: Instance)
		if not anchor:IsA("BasePart") or active[anchor] then
			return
		end
		local gui = Instance.new("BillboardGui")
		gui.Name, gui.Size, gui.MaxDistance, gui.LightInfluence =
			"PostcardSign", UDim2.fromOffset(28, 25), 34, 0
		gui.StudsOffset = Vector3.new(0, 0.85, 0)
		gui.Adornee, gui.Parent = anchor, anchor
		local body = E.frame(
			gui,
			"Camera",
			UDim2.fromOffset(1, 6),
			UDim2.fromOffset(26, 18),
			Theme.Colors.HUD
		)
		E.corner(body, 4)
		local top = E.frame(
			gui,
			"Shutter",
			UDim2.fromOffset(5, 3),
			UDim2.fromOffset(8, 4),
			Theme.Colors.HUD
		)
		E.corner(top, 1)
		local lens = E.frame(
			body,
			"Lens",
			UDim2.fromOffset(9, 4),
			UDim2.fromOffset(10, 10),
			Theme.Colors.HUDAccessory
		)
		E.corner(lens, 6)
		active[anchor] = gui
		listeners[anchor] = anchor.ChildAdded:Connect(function(child)
			if child:IsA("ProximityPrompt") then
				refresh(anchor, gui)
			end
		end)
		refresh(anchor, gui)
	end
	local function remove(anchor: Instance)
		local gui = active[anchor]
		if listeners[anchor] then
			listeners[anchor]:Disconnect()
			listeners[anchor] = nil
		end
		if gui then
			gui:Destroy()
		end
		active[anchor] = nil
	end
	local function update()
		for anchor, gui in active do
			refresh(anchor, gui)
		end
	end
	local conns = {
		Collection:GetInstanceAddedSignal("SamaraPostcardSpot"):Connect(bind),
		Collection:GetInstanceRemovedSignal("SamaraPostcardSpot"):Connect(remove),
		player:GetAttributeChangedSignal("PostcardMask"):Connect(update),
		player:GetAttributeChangedSignal("PostcardUnlocked"):Connect(update),
	}
	for _, anchor in Collection:GetTagged("SamaraPostcardSpot") do
		bind(anchor)
	end
	return function()
		for _, c in conns do
			c:Disconnect()
		end
		for anchor in active do
			remove(anchor)
		end
	end
end
return Signs
