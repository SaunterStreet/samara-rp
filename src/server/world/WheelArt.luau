--!strict
-- Cosmetic wheels only. Welds inherit the existing Motor6D spin/steering.
local Art = {}
function Art.create(parent: Instance, frame: CFrame): Model
	local style = parent:GetAttribute("WheelStyle") or "Steel"
	local model = Instance.new("Model")
	model.Name = "ClassWheel"
	local radius = if style == "Utility" then 1.45 else 1.36
	local function cylinder(name: string, x: number, diameter: number, width: number, color: Color3)
		local p = Instance.new("Part")
		p.Name, p.Shape = name, Enum.PartType.Cylinder
		p.Size, p.CFrame = Vector3.new(width, diameter, diameter), frame * CFrame.new(x, -0.12, 0)
		p.Color, p.Material = color, Enum.Material.SmoothPlastic
		p.Anchored, p.Massless, p.CanCollide, p.CanQuery, p.CanTouch =
			true, true, false, false, false
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	cylinder("TyreSidewall", 0, radius * 2, 0.78, Color3.fromRGB(23, 25, 27))
	for _, side in { -1, 1 } do
		cylinder("Rim", side * 0.4, 1.65, 0.08, Color3.fromRGB(89, 94, 98))
		if style == "Classic" then
			cylinder("Hubcap", side * 0.46, 1.13, 0.12, Color3.fromRGB(161, 163, 156))
		elseif style == "Alloy" or style == "Hatch" then
			cylinder("Recess", side * 0.45, 1.46, 0.03, Color3.fromRGB(30, 34, 38))
			local count = if style == "Hatch" then 8 else 10
			for i = 1, count do
				local angle = i * math.pi * 2 / count
				local p = cylinder("Spoke", side * 0.48, 0.15, 0.06, Color3.fromRGB(160, 166, 170))
				p.Shape, p.Size = Enum.PartType.Block, Vector3.new(0.07, 0.64, 0.12)
				p.CFrame = frame
					* CFrame.new(side * 0.48, -0.12, 0)
					* CFrame.Angles(angle, 0, 0)
					* CFrame.new(0, 0.39, 0)
			end
		else
			for i = 1, 8 do
				local a = i * math.pi / 4
				local hole = cylinder("Vent", side * 0.46, 0.22, 0.03, Color3.fromRGB(24, 27, 29))
				hole.CFrame *= CFrame.new(0, math.sin(a) * 0.58, math.cos(a) * 0.58)
			end
		end
		cylinder("AxleCap", side * 0.51, 0.35, 0.07, Color3.fromRGB(104, 108, 110))
	end
	model.WorldPivot, model.Parent = frame, parent
	return model
end
return Art
