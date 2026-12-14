--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Rules = require(script.Parent.Parent.game.DrivingSchoolRules)
local Scene = {}
function Scene.create(city: Instance, geometry: any?, roadSurface: Instance?)
	local folder = Instance.new("Folder")
	folder.Name, folder.Parent = "SchoolCourse", city
	folder:SetAttribute("Epoch", workspace:GetServerTimeNow())
	local function part(name: string, size: Vector3, frame: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Parent =
			true, false, false, false, folder
		return p
	end
	local ivory = Color3.fromRGB(250, 235, 184)
	local function vec(value: any): Vector3
		return Vector3.new(table.unpack(value))
	end
	local normal = if geometry then vec(geometry.normal) else Vector3.zAxis
	local right = normal:Cross(Vector3.yAxis)
	local stopLine = if geometry then geometry.stopLine else { 460, 0.3, 322 }
	local signalLine = if geometry then geometry.signalLine else { 460, 0.3, 348 }
	local function groundPoint(value: any): Vector3
		local p = vec(value)
		local roads = roadSurface or workspace:FindFirstChild("CityV2Roads")
		if geometry and roads then
			local ray = RaycastParams.new()
			ray.FilterType = Enum.RaycastFilterType.Include
			ray.FilterDescendantsInstances = { roads }
			ray.RespectCanCollide = true
			local hit = workspace:Raycast(p + Vector3.yAxis * 8, -Vector3.yAxis * 16, ray)
			if hit then
				p = Vector3.new(p.X, hit.Position.Y, p.Z)
			end
		end
		return p
	end
	local function markerFrame(value: any, side: number, ahead: number, height: number): CFrame
		local p = groundPoint(value) + right * side + normal * ahead + Vector3.yAxis * height
		return CFrame.lookAt(p, p - normal)
	end
	local function lineFrame(value: any): CFrame
		local p = groundPoint(value) + (if geometry then Vector3.yAxis * 0.025 else Vector3.zero)
		return CFrame.lookAt(p, p - normal)
	end
	local function label(p: BasePart, text: string)
		local g = Instance.new("SurfaceGui")
		g.Face, g.CanvasSize, g.Parent = Enum.NormalId.Front, Vector2.new(220, 150), p
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.Text, t.TextColor3 =
			UDim2.fromScale(1, 1), 1, text, ivory
		t.FontFace, t.TextSize, t.TextWrapped, t.Parent =
			Font.fromEnum(Enum.Font.GothamBold), 45, true, g
	end
	part("StopLine", Vector3.new(15, 0.025, 0.45), lineFrame(stopLine), ivory)
	part("SignalLine", Vector3.new(15, 0.025, 0.45), lineFrame(signalLine), ivory)
	part(
		"StopPole",
		Vector3.new(0.2, 6, 0.2),
		if geometry then markerFrame(stopLine, 10, 1.1, 3) else CFrame.new(470, 3, 323),
		Color3.fromRGB(80, 98, 112)
	)
	-- Sign 2.5 "STOP": a red octagon with a white rim, as on Russian roads.
	local sign = part(
		"StopSign",
		Vector3.new(3.4, 3.4, 0.12),
		if geometry then markerFrame(stopLine, 10, 1, 6.6) else CFrame.new(470, 6.6, 323),
		Color3.fromRGB(239, 78, 87)
	)
	sign.Transparency = 1
	local face = Instance.new("SurfaceGui")
	face.Face, face.CanvasSize, face.LightInfluence, face.Parent =
		Enum.NormalId.Front, Vector2.new(200, 200), 0.4, sign
	local octagon = Instance.new("Frame")
	octagon.Size, octagon.BackgroundColor3, octagon.BorderSizePixel =
		UDim2.fromScale(1, 1), Color3.fromRGB(214, 30, 38), 0
	octagon.Parent = face
	local cut = Instance.new("UICorner")
	cut.CornerRadius, cut.Parent = UDim.new(0.22, 0), octagon
	local rim = Instance.new("UIStroke")
	rim.Color, rim.Thickness, rim.ApplyStrokeMode, rim.Parent =
		Color3.new(1, 1, 1), 10, Enum.ApplyStrokeMode.Border, octagon
	local word = Instance.new("TextLabel")
	word.Size, word.BackgroundTransparency, word.Text, word.TextColor3 =
		UDim2.fromScale(1, 1), 1, "STOP", Color3.new(1, 1, 1)
	word.FontFace, word.TextSize, word.Parent = Font.fromEnum(Enum.Font.GothamBlack), 62, octagon
	part(
		"SignalPole",
		Vector3.new(0.25, 10.6, 0.25),
		if geometry then markerFrame(signalLine, 10, 1.6, 5.3) else CFrame.new(470, 5.3, 349),
		Color3.fromRGB(80, 98, 112)
	)
	-- The signal head hangs at a driver's eye height, beside the stop line it controls.
	local head = part(
		"SignalHead",
		Vector3.new(2.4, 6.4, 1),
		if geometry then markerFrame(signalLine, 10, 1, 7.4) else CFrame.new(470, 7.4, 349),
		Color3.fromRGB(28, 30, 32)
	)
	for i = 0, 2 do
		part(
			"SignalVisor",
			Vector3.new(1.9, 0.15, 0.9),
			head.CFrame * CFrame.new(0, 2.85 - i * 2, -0.9),
			Color3.fromRGB(28, 30, 32)
		)
	end
	for i, key in { "Red", "Yellow", "Green" } do
		local p = part(
			key,
			Vector3.new(1.5, 1.5, 0.2),
			head.CFrame * CFrame.new(0, 2 - (i - 1) * 2, -0.6),
			Color3.fromRGB(50, 63, 83)
		)
		p.Shape = Enum.PartType.Ball
	end
	-- Exam bay in the existing visitor row fits the 8.86 x 14.58 body +30%; school visitor bays remain open.

	local bay = if geometry
		then CFrame.lookAt(
			groundPoint(geometry.bay),
			groundPoint(geometry.bay) + vec(geometry.bayDirection)
		)
		else nil
	part(
		"ExamBayEnd",
		Vector3.new(12, 0.025, 0.18),
		if bay
			then bay * CFrame.new(0, 0.025, -geometry.baySize[2] / 2)
			else CFrame.new(416, 0.31, 381),
		ivory
	)
	local plate = part(
		"ExamParking",
		Vector3.new(9, 2, 0.15),
		if bay
			then bay * CFrame.new(0, 2.5, -geometry.baySize[2] / 2 - 2)
			else CFrame.new(416, 2.5, 383),
		Color3.fromRGB(47, 107, 255)
	)
	label(plate, L10n.source("Text.cf0d4e2cc0ad"))
	-- V2 already has lane markings and phone guidance. Do not draw a second
	-- polyline across its intersections; retain the legacy course decoration.
	if geometry then
		return
	end
	-- Slim lane edges avoid overlays on the wide parking surface; no new barriers in the aisle.
	for i = 2, #Rules.Path - 1 do
		local a, b = Rules.Path[i - 1], Rules.Path[i]
		local delta = (b - a) * Vector3.new(1, 0, 1)
		if delta.Magnitude < 1 then
			continue
		end
		local frame = CFrame.lookAt(
			Vector3.new((a.X + b.X) / 2, 0.3, (a.Z + b.Z) / 2),
			Vector3.new(b.X, 0.3, b.Z)
		)
		for _, side in { -1, 1 } do
			part(
				"CourseLaneEdge",
				Vector3.new(0.16, 0.025, math.max(1, delta.Magnitude - 3)),
				frame * CFrame.new(side * 10, 0, 0),
				ivory
			)
		end
	end
end
function Scene.signal(city: Instance): string
	local folder = city:FindFirstChild("SchoolCourse")
	if not folder then
		return "Red"
	end
	local state = Rules.signalAt(workspace:GetServerTimeNow() - (folder:GetAttribute("Epoch") or 0))
	if folder:GetAttribute("SignalState") ~= state then
		folder:SetAttribute("SignalState", state)
		for _, name in { "Red", "Yellow", "Green" } do
			local p = folder:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				p.Color = if state == name
					then ({
						Red = Color3.fromRGB(255, 75, 87),
						Yellow = Color3.fromRGB(255, 194, 61),
						Green = Color3.fromRGB(53, 204, 116),
					})[name]
					else Color3.fromRGB(50, 63, 83)
				p.Material = if state == name
					then Enum.Material.Neon
					else Enum.Material.SmoothPlastic
			end
		end
	end
	return state
end
return Scene
