--!strict
local Collection = game:GetService("CollectionService")
local Run = game:GetService("RunService")
local Audio = require(script.Parent.RoadAudio)
local Lights = {}
local colors = {
	Red = Color3.fromRGB(248, 57, 44),
	Yellow = Color3.fromRGB(255, 189, 47),
	Green = Color3.fromRGB(53, 225, 140),
	White = Color3.fromRGB(237, 239, 218),
}
local dark = Color3.fromRGB(39, 43, 42)
function Lights.start()
	local city = workspace:WaitForChild("City", 60)
	local roads = city and city:WaitForChild("Roads", 60)
	local layout = roads and roads:WaitForChild("OrderEquipment", 15)
	local junctions = layout and layout:WaitForChild("Junctions", 15)
	if not junctions or not layout then
		return
	end
	local index: { [Instance]: any } = {}
	local function mount(m: Instance)
		if not m:IsA("Model") or not m:IsDescendantOf(layout) then
			return
		end
		local id = m:GetAttribute("JunctionId")
		local group = m:GetAttribute("SignalGroup")
		if typeof(id) == "string" and typeof(group) == "string" then
			index[m] = { id = id, group = group, last = "" }
		end
	end
	for _, v in Collection:GetTagged("RoadSignalHead") do
		mount(v)
	end
	local add = Collection:GetInstanceAddedSignal("RoadSignalHead"):Connect(mount)
	local remove = Collection:GetInstanceRemovedSignal("RoadSignalHead"):Connect(function(v)
		index[v] = nil
	end)
	local flashes: { [Instance]: RBXScriptConnection } = {}
	local function watch(v: Instance)
		if not v:IsA("BasePart") or not v:IsDescendantOf(layout) or flashes[v] then
			return
		end
		flashes[v] = v:GetAttributeChangedSignal("FlashAt"):Connect(function()
			local stamp = v:GetAttribute("FlashAt")
			if typeof(stamp) ~= "number" or math.abs(workspace:GetServerTimeNow() - stamp) > 1 then
				return
			end
			local camera = layout:FindFirstChild("Cameras")
			local body = camera and camera:FindFirstChild(v.Name)
			local lens = body and body:FindFirstChild("Flash")
			if not lens or not lens:IsA("BasePart") then
				return
			end
			Audio.play("Camera", lens)
			lens.Material = Enum.Material.Neon
			lens.Color = Color3.new(1, 1, 1)
			local light = lens:FindFirstChildWhichIsA("PointLight")
			if light then
				light.Enabled = true
			end
			task.delay(0.14, function()
				if lens.Parent then
					lens.Material = Enum.Material.SmoothPlastic
					lens.Color = dark
				end
				if light then
					light.Enabled = false
				end
			end)
		end)
	end
	for _, v in Collection:GetTagged("RoadCameraTrigger") do
		watch(v)
	end
	local fa = Collection:GetInstanceAddedSignal("RoadCameraTrigger"):Connect(watch)
	local fr = Collection:GetInstanceRemovedSignal("RoadCameraTrigger"):Connect(function(v)
		if flashes[v] then
			flashes[v]:Disconnect()
			flashes[v] = nil
		end
	end)
	-- Parts can stream in/out while their tagged parent still exists. Resolve the
	-- lenses from the live head when painting; never retain a streamed-out lens.
	local children = layout.DescendantAdded:Connect(function(child)
		local row = if child.Parent then index[child.Parent] else nil
		if row and child:IsA("BasePart") then
			row.last = ""
		end
	end)
	local elapsed = 0
	local tick = Run.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.18 or not layout.Parent then
			return
		end
		elapsed = 0
		local crossing: { [Instance]: BasePart } = {}
		local view = workspace.CurrentCamera
		local blink = math.floor(workspace:GetServerTimeNow() * 2) % 2 == 0
		for head, row in index do
			local junction = junctions:FindFirstChild(row.id)
			if not junction then
				continue
			end
			local state = junction:GetAttribute(row.group) or "Red"
			if view and row.group == "Pedestrian" and state == "Green" and row.last == "Red" then
				local lens = head:FindFirstChild("Green")
				local previous = crossing[junction]
				if
					lens
					and lens:IsA("BasePart")
					and (
						not previous
						or (lens.Position - view.CFrame.Position).Magnitude
							< (previous.Position - view.CFrame.Position).Magnitude
					)
				then
					crossing[junction] = lens
				end
			end
			local shown = if state == "GreenBlink"
				then (if blink then "Green" else "Dark")
				else state
			if shown == row.last then
				continue
			end
			row.last = shown
			for _, p in head:GetChildren() do
				local role = p:GetAttribute("Lamp")
				if not role or not p:IsA("BasePart") then
					continue
				end
				local lit = role == shown
					or role == "RailTop"
					or (role == "RailGo" and shown == "Green")
				local hue = colors[role] or colors.White
				p.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
				p.Color = if lit then hue else dark
			end
		end
		for _, lens in crossing do
			Audio.play("Crossing", lens)
		end
	end)
	return function()
		tick:Disconnect()
		children:Disconnect()
		add:Disconnect()
		remove:Disconnect()
		fa:Disconnect()
		fr:Disconnect()
		for _, c in flashes do
			c:Disconnect()
		end
	end
end
return Lights
