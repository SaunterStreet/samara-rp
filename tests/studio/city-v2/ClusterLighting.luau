--!strict
-- Client-only visual budget. No more than twelve block lights, on every device.
local Module = {}
function Module.start(): () -> ()
	local Players, Run = game:GetService("Players"), game:GetService("RunService")
	local Lighting = game:GetService("Lighting")
	workspace:WaitForChild("CityV2Cluster")
	local player = Players.LocalPlayer
	local lights: { [PointLight]: boolean } = {}
	local otherLights: { [Light]: boolean } = {}
	local windows: { [BasePart]: { material: Enum.Material, color: Color3 } } = {}
	local function added(item: Instance)
		if item:IsA("PointLight") and item:GetAttribute("ClusterLight") then
			lights[item] = true
		end
		if item:IsA("Light") and not item:GetAttribute("ClusterLight") then
			otherLights[item] = true
		end
		if item:IsA("BasePart") and item:GetAttribute("NightGlass") then
			windows[item] = { material = item.Material, color = item.Color }
		end
	end
	for _, item in workspace:GetDescendants() do
		added(item)
	end
	local a = workspace.DescendantAdded:Connect(added)
	local r = workspace.DescendantRemoving:Connect(function(item: Instance)
		if item:IsA("PointLight") then
			lights[item] = nil
		end
		if item:IsA("Light") then
			otherLights[item] = nil
		end
		if item:IsA("BasePart") then
			windows[item] = nil
		end
	end)
	local elapsed = 0
	local heartbeat = Run.Heartbeat:Connect(function(dt: number)
		elapsed += dt
		if elapsed < 0.5 then
			return
		end
		elapsed = 0
		local night = Lighting.ClockTime >= 18 or Lighting.ClockTime < 7
		Lighting.Ambient = if night
			then Color3.fromRGB(65, 78, 104)
			else Color3.fromRGB(114, 122, 132)
		Lighting.OutdoorAmbient = if night
			then Color3.fromRGB(79, 94, 124)
			else Color3.fromRGB(153, 158, 168)
		local character = player.Character
		local p = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local candidates: { { light: PointLight, distance: number } } = {}
		for light in lights do
			light.Enabled = false
			local parent = light.Parent
			if
				p
				and parent
				and parent:IsA("BasePart")
				and (night or light:GetAttribute("Indoor"))
			then
				local distance = (p.Position - parent.Position).Magnitude
				if distance <= 125 then
					table.insert(candidates, {
						light = light,
						distance = distance - (if light:GetAttribute("Indoor") then 15 else 0),
					})
				end
			end
		end
		table.sort(candidates, function(x, y)
			return x.distance < y.distance
		end)
		local reserved = 0
		for light in otherLights do
			local anchor = light:FindFirstAncestorWhichIsA("BasePart") :: BasePart?
			if
				p
				and light.Enabled
				and anchor
				and (anchor.Position - p.Position).Magnitude <= 125
			then
				reserved += 1
			end
		end
		local enabled = math.min(math.max(0, 12 - reserved), #candidates)
		for i = 1, enabled do
			candidates[i].light.Enabled = true
		end
		for pane, day in windows do
			local material = if night then Enum.Material.Neon else day.material
			local color = if night then Color3.fromRGB(161, 151, 124) else day.color
			if pane.Material ~= material then
				pane.Material = material
			end
			if pane.Color ~= color then
				pane.Color = color
			end
		end
		workspace:SetAttribute("CityV2ActiveBlockLights", enabled)
	end)
	return function()
		a:Disconnect()
		r:Disconnect()
		heartbeat:Disconnect()
		for pane, day in windows do
			if pane.Parent then
				pane.Material, pane.Color = day.material, day.color
			end
		end
		for light in lights do
			if light.Parent then
				light.Enabled = false
			end
		end
	end
end
return Module
