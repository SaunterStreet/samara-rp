--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local TrackFactory = {}

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	frame: CFrame,
	color: Color3
): Part
	local object = Instance.new("Part")
	object.Name = name
	object.Anchored = true
	object.Size = size
	object.CFrame = frame
	object.Color = color
	object.Material = Enum.Material.Concrete
	object.TopSurface = Enum.SurfaceType.Smooth
	object.BottomSurface = Enum.SurfaceType.Smooth
	object.Parent = parent
	return object
end

function TrackFactory.create(parent: Instance): Model
	local track = Instance.new("Model")
	track.Name = "TestTrack"
	local road = Color3.fromRGB(67, 70, 76)
	block(
		track,
		"Ground",
		Vector3.new(600, 2, 400),
		CFrame.new(0, -1.1, 0),
		Color3.fromRGB(108, 127, 98)
	)
	block(track, "Straight", Vector3.new(24, 0.2, 240), CFrame.new(0, -0.1, 0), road)
	-- Flat ring made of overlapping segments; same surface height as the straight.
	for index = 0, 18 do
		local angle = math.rad(index * 5)
		local frame = CFrame.new(45 - 45 * math.cos(angle), -0.1, -120 - 45 * math.sin(angle))
			* CFrame.Angles(0, -angle, 0)
		block(track, "Turn", Vector3.new(24, 0.2, 6), frame, road)
	end
	block(track, "ReturnRoad", Vector3.new(150, 0.2, 24), CFrame.new(120, -0.1, -165), road)
	local slope = math.rad(5)
	block(
		track,
		"RampUp5",
		Vector3.new(20, 1, 40),
		CFrame.new(90, 1.2, 30) * CFrame.Angles(slope, 0, 0),
		road
	)
	block(
		track,
		"RampDown5",
		Vector3.new(20, 1, 40),
		CFrame.new(90, 1.2, -10) * CFrame.Angles(-slope, 0, 0),
		road
	)
	for index, height in { 0.25, 0.5 } do
		block(
			track,
			"Curb" .. index,
			Vector3.new(14, height, 1),
			CFrame.new(-60, height / 2, 30 - index * 15),
			Color3.fromRGB(221, 170, 57)
		)
	end
	for index = 0, 5 do
		block(
			track,
			"Slalom",
			Vector3.new(2, 2, 2),
			CFrame.new(-90 + (index % 2) * 12, 1, 80 - index * 24),
			Color3.fromRGB(226, 126, 44)
		)
	end
	for index = 0, 11 do
		local line = block(
			track,
			"CenterLine",
			Vector3.new(0.3, 0.02, 7),
			CFrame.new(0, 0.02, 108 - index * 20),
			Color3.fromRGB(240, 240, 218)
		)
		line.CanCollide = false
	end
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "DriverSpawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(6, 0.3, 6)
	spawn.Position = Vector3.new(-11, 0.15, 100)
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Color = Color3.fromRGB(87, 170, 120)
	spawn.Parent = track
	local sign =
		block(track, "Instructions", Vector3.new(16, 6, 0.5), CFrame.new(-20, 4, 112), road)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Front
	surface.Parent = sign
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextScaled = true
	text.Text = L10n.source("Text.fd7d8464db74")
	text.Parent = surface
	track.Parent = parent
	return track
end

return TrackFactory
