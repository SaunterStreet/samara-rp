--!strict
-- Edit-only props on two existing benches. All distances are in the bench's local frame.
local Details = {}
local ivory = Color3.fromRGB(231, 225, 202)
local pine = Color3.fromRGB(64, 105, 93)
local ink = Color3.fromRGB(46, 58, 66)
local brass = Color3.fromRGB(172, 141, 83)

local function group(stop: Instance, name: string): (Model?, CFrame)
	local bench = stop:FindFirstChild("Bench")
	assert(bench and bench:IsA("BasePart"), stop:GetFullName())
	local base = bench.CFrame * CFrame.new(2.85, bench.Size.Y / 2, 0) * CFrame.Angles(0, 0.21, 0)
	if stop:FindFirstChild(name) then
		return nil, base
	end
	local model = Instance.new("Model")
	model.Name, model.Parent = name, stop
	return model, base
end

local function piece(
	parent: Model,
	name: string,
	at: CFrame,
	size: Vector3,
	color: Color3,
	cylinder: boolean?
): Part
	local p = Instance.new("Part")
	p.Name, p.CFrame, p.Size, p.Color = name, at, size, color
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Material = if cylinder then Enum.Material.Metal else Enum.Material.SmoothPlastic
	if cylinder then
		p.Shape = Enum.PartType.Cylinder
	end
	p.Parent = parent
	return p
end

function Details.install(city: any): number
	assert(not game.RunService:IsRunning(), "Edit only")
	local stops = city.TransitNetwork.Stops
	local books, shelf = group(stops.T_River, "BookExchange")
	if books then
		for i, colour in { pine, brass } do
			local cf = shelf
				* CFrame.new(if i == 2 then 0.09 else 0, (i - 1) * 0.157, 0)
				* CFrame.Angles(0, (i - 1) * -0.24, 0)
			piece(
				books,
				"Cover",
				cf * CFrame.new(0, 0.011, 0),
				Vector3.new(0.84, 0.022, 0.58),
				colour
			)
			piece(
				books,
				"Pages",
				cf * CFrame.new(0, 0.078, 0),
				Vector3.new(0.8, 0.112, 0.54),
				ivory
			)
			piece(
				books,
				"Cover",
				cf * CFrame.new(0, 0.145, 0),
				Vector3.new(0.84, 0.022, 0.58),
				colour
			)
			piece(
				books,
				"Spine",
				cf * CFrame.new(0, 0.078, -0.281),
				Vector3.new(0.84, 0.112, 0.018),
				colour
			)
		end
		piece(
			books,
			"Bookmark",
			shelf * CFrame.new(0.18, 0.232, 0.26) * CFrame.Angles(0, -0.24, 0),
			Vector3.new(0.12, 0.012, 0.27),
			Color3.fromRGB(161, 82, 55)
		)
	end
	local tea, bench = group(stops.T_FoundryGate, "EarlyShiftTea")
	if tea then
		local function round(
			name: string,
			x: number,
			y: number,
			height: number,
			diameter: number,
			color: Color3
		)
			piece(
				tea :: Model,
				name,
				bench * CFrame.new(x, y, 0) * CFrame.Angles(0, 0, math.pi / 2),
				Vector3.new(height, diameter, diameter),
				color,
				true
			)
		end
		round("Flask", 0, 0.33, 0.66, 0.34, pine)
		round("Base", 0, 0.035, 0.07, 0.36, ink)
		round("Lid", 0, 0.73, 0.14, 0.32, brass)
		round("EnamelCup", -0.51, 0.14, 0.28, 0.34, ivory)
		round("Lip", -0.51, 0.282, 0.026, 0.35, ink)
		round("Tea", -0.51, 0.297, 0.009, 0.286, Color3.fromRGB(115, 75, 47))
		piece(
			tea,
			"Handle",
			bench * CFrame.new(-0.735, 0.14, 0),
			Vector3.new(0.038, 0.155, 0.045),
			ivory
		)
		for _, y in { 0.065, 0.215 } do
			piece(
				tea,
				"HandleJoint",
				bench * CFrame.new(-0.698, y, 0),
				Vector3.new(0.09, 0.031, 0.045),
				ivory
			)
		end
	end
	return (if books then #books:GetChildren() else 0) + (if tea then #tea:GetChildren() else 0)
end
return Details
