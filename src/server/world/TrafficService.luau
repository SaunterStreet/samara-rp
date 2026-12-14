--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local RunService = game:GetService("RunService")
local Meshes = require(script.Parent.MeshLibrary)
local Traffic = {}
-- One approach at a time: opposing and crossing approaches cannot be green together.
local sequence = {}
for _, approach in { "N", "W", "S", "E" } do
	for _, phase in { { "Ready", 1 }, { "Go", 8 }, { "Yellow", 2 }, { "Clear", 1 } } do
		table.insert(sequence, { approach = approach, phase = phase[1], seconds = phase[2] })
	end
end
for _, phase in { { "Pedestrian", 7 }, { "PedestrianFlash", 3 }, { "Clear", 1 } } do
	table.insert(sequence, { approach = "", phase = phase[1], seconds = phase[2] })
end
Traffic.Period = 59
function Traffic.stateAt(seconds: number): any
	local offset = seconds % Traffic.Period
	for index, phase in sequence do
		if offset < phase.seconds then
			local states = { N = "Red", W = "Red", S = "Red", E = "Red" }
			if phase.approach ~= "" then
				states[phase.approach] = if phase.phase == "Go"
					then "Green"
					elseif phase.phase == "Ready" then "RedYellow"
					elseif phase.phase == "Yellow" then "Yellow"
					else "Red"
			end
			return {
				index = index,
				phase = phase.phase,
				signals = states,
				pedestrian = phase.phase == "Pedestrian"
					or (phase.phase == "PedestrianFlash" and math.floor(offset * 2) % 2 == 0),
			}
		end
		offset -= phase.seconds
	end
	error("Traffic cycle duration mismatch")
end
function Traffic.start(city: Model, junctions: { Vector2 }, approaches: { { string } }?)
	local network = Instance.new("Folder")
	network.Name, network.Parent = "TrafficSignals", city
	local heads, pedestrianHeads = {}, {}
	local function part(name: string, size: Vector3, frame: CFrame, color: Color3): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
		p.Material, p.Parent = Enum.Material.SmoothPlastic, network
		return p
	end
	local ivory, dark = Color3.fromRGB(235, 232, 207), Color3.fromRGB(30, 39, 39)
	for junctionIndex, center in junctions do
		for side, approach in { "N", "W", "S", "E" } do
			if approaches and not table.find(approaches[junctionIndex], approach) then
				continue
			end
			local frame = CFrame.new(center.X, 0, center.Y)
				* CFrame.Angles(0, (side - 1) * math.pi / 2, 0)
			local head = Meshes.place("TrafficMast", network, frame * CFrame.new(-22, 0, -27))
			head.Name = "Junction" .. junctionIndex .. "_" .. approach
			head:SetAttribute("Approach", approach)
			local row = { model = head, approach = approach, lamps = {} }
			for i, color in
				{
					Color3.fromRGB(244, 60, 48),
					Color3.fromRGB(255, 195, 45),
					Color3.fromRGB(56, 226, 122),
				}
			do
				local lamp = part(
					({ "Red", "Yellow", "Green" })[i],
					Vector3.new(0.12, 0.9, 0.9),
					frame
						* CFrame.new(-22, 13.1 - i * 1.3, -27.62)
						* CFrame.Angles(0, math.pi / 2, 0),
					dark
				)
				lamp.Shape, lamp.Parent = Enum.PartType.Cylinder, head
				table.insert(row.lamps, { part = lamp, color = color })
			end
			Meshes.place("RoadSign", network, frame * CFrame.new(-22, 0, -36), 0.8)
			table.insert(heads, row)
			-- Stop line belongs only to the lane approaching the intersection.
			part(
				"StopLine",
				Vector3.new(13.5, 0.025, 0.5),
				frame * CFrame.new(-7.2, 0.265, -31),
				ivory
			)
			for stripe = -3, 3 do
				part(
					"Crosswalk",
					Vector3.new(2.2, 0.025, 7),
					frame * CFrame.new(stripe * 4, 0.265, -22),
					ivory
				)
			end
			local ped = part(
				"PedestrianSignal",
				Vector3.new(0.9, 1.5, 0.3),
				frame * CFrame.new(22, 6, -26),
				dark
			)
			local pole = part(
				"PedestrianMast",
				Vector3.new(0.16, 6.8, 0.16),
				frame * CFrame.new(22, 3.4, -25.7),
				dark
			)
			pole.Material = Enum.Material.Metal
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.CanvasSize, gui.Parent = Enum.NormalId.Front, Vector2.new(70, 100), ped
			local glyph = Instance.new("TextLabel")
			glyph.Size, glyph.BackgroundTransparency, glyph.Font, glyph.TextScaled, glyph.Text =
				UDim2.fromScale(1, 1),
				1,
				Enum.Font.GothamBold,
				true,
				L10n.source("Text.8edb3ae5469d")
			glyph.Parent = gui
			table.insert(pedestrianHeads, { part = ped, glyph = glyph })
		end
	end
	local epoch = workspace:GetServerTimeNow()
	network:SetAttribute("Epoch", epoch)
	network:SetAttribute("Period", Traffic.Period)
	local previous = ""
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		if not network.Parent then
			return
		end
		elapsed += dt
		if elapsed < 0.1 then
			return
		end
		elapsed = 0
		local state = Traffic.stateAt(workspace:GetServerTimeNow() - epoch)
		local key = tostring(state.index) .. tostring(state.pedestrian)
		if previous == key then
			return
		end
		previous = key
		network:SetAttribute("Phase", state.phase)
		network:SetAttribute("PhaseIndex", state.index)
		network:SetAttribute("PedestrianGreen", state.pedestrian)
		for _, row in heads do
			local signal = state.signals[row.approach]
			row.model:SetAttribute("SignalState", signal)
			for index, lamp in row.lamps do
				local lit = (index == 1 and (signal == "Red" or signal == "RedYellow"))
					or (index == 2 and (signal == "Yellow" or signal == "RedYellow"))
					or (index == 3 and signal == "Green")
				lamp.part.Color = if lit then lamp.color else dark
				lamp.part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
				lamp.part:SetAttribute("Lit", lit)
			end
		end
		for _, row in pedestrianHeads do
			row.glyph.Text = if state.pedestrian
				then L10n.source("Text.d759297fbcf8")
				else L10n.source("Text.8edb3ae5469d")
			row.glyph.TextColor3 = if state.pedestrian
				then Color3.fromRGB(56, 226, 122)
				else Color3.fromRGB(244, 60, 48)
			row.part:SetAttribute("Green", state.pedestrian)
		end
	end)
end
return Traffic
