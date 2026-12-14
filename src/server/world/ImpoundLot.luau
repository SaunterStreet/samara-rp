--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
local Data = require(game:GetService("ReplicatedStorage").Shared.world.PersonalParking)
local Lot = {}
function Lot.create(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "ImpoundLot"
	-- Parking marks span several parcels; do not make them one atomic city-wide bundle.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Default
	local function part(
		name: string,
		size: Vector3,
		pos: Vector3,
		color: Color3,
		collide: boolean
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.Position, p.Color = name, size, pos, color
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, collide, false, collide
		p.Material, p.Parent = Enum.Material.Metal, model
		return p
	end
	local c = Data.Impound
	part(
		"ImpoundPaving",
		Vector3.new(53, 0.16, 38),
		Vector3.new(c.X, 0.12, c.Z),
		Color3.fromRGB(66, 73, 78),
		true
	)
	local color = Color3.fromRGB(68, 86, 100)
	-- Open gate on the north side: 16 studs clear for a car and pedestrians.
	for _, offset in
		{
			Vector3.new(-27, 2, 0),
			Vector3.new(27, 2, 0),
			Vector3.new(0, 2, 19),
			Vector3.new(-17.5, 2, -19),
			Vector3.new(17.5, 2, -19),
		}
	do
		local side = math.abs(offset.X) == 27
		part(
			"ImpoundFence",
			Vector3.new(
				if side then 0.25 else (if offset.Z == 19 then 54 else 19),
				4,
				if side then 38 else 0.25
			),
			Vector3.new(c.X + offset.X, offset.Y, c.Z + offset.Z),
			color,
			true
		)
	end
	for _, frame in Data.ImpoundSlots do
		for _, x in { -5, 5 } do
			part(
				"ParkingLine",
				Vector3.new(0.12, 0.02, 20),
				Vector3.new(frame.X + x, 0.22, frame.Z),
				Color3.fromRGB(241, 227, 183),
				false
			)
		end
	end
	local sign =
		part("ImpoundSign", Vector3.new(13, 2, 0.2), Vector3.new(c.X, 4.5, c.Z - 19), color, false)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.Parent = Enum.NormalId.Front, Vector2.new(650, 100), sign
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency, text.Text =
		UDim2.fromScale(1, 1), 1, L10n.source("Text.157588bbebe5")
	text.Font, text.TextSize, text.TextColor3, text.Parent =
		Enum.Font.GothamBold, 44, Color3.fromRGB(248, 241, 212), gui
	for _, frame in Data.Bays do
		local hit = workspace:Raycast(frame.Position, Vector3.new(0, -8, 0))
		local height = if hit then hit.Position.Y else 0
		if hit and hit.Instance.Name == "Land" then
			part(
				"SummonParkingPad",
				Vector3.new(13, 0.16, 24),
				Vector3.new(frame.X, height + 0.08, frame.Z),
				Color3.fromRGB(66, 73, 78),
				true
			)
			height += 0.16
		end
		for _, x in { -5.5, 5.5 } do
			local line = part(
				"SummonBayLine",
				Vector3.new(0.12, 0.02, 22),
				Vector3.new(frame.X + x, height + 0.025, frame.Z),
				Color3.fromRGB(241, 227, 183),
				false
			)
			line.CFrame = frame * CFrame.new(x, height + 0.025 - frame.Y, 0)
		end
	end
	model.Parent = parent
end
return Lot
