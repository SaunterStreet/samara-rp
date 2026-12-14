--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

local Meshes = require(script.Parent.MeshLibrary)
local Spaces = require(script.Parent.LandmarkSpaces)
local Arrival = {}
function Arrival.create(parent: Model, part: any)
	local apron = part(
		"CourierParkingExitApron",
		Vector3.new(100, 0.16, 10),
		CFrame.new(-142.5, 0.12, 284),
		Color3.fromRGB(102, 109, 108),
		Enum.Material.Asphalt
	)
	apron.Parent = parent
	local kiosk = Meshes.place("Kiosk", parent, CFrame.new(-80, 0.22, 354))
	kiosk.Name = "StationCoffeeKiosk"
	local collision = part(
		"StationKioskProxy",
		Vector3.new(13.6, 8.8, 9.6),
		CFrame.new(-80, 4.62, 354),
		Color3.fromRGB(70, 79, 77)
	)
	collision.Transparency, collision.Parent = 1, kiosk
	collision:SetAttribute("CollisionProxy", true)
	Spaces.brandSign("Bakery", CFrame.new(-80, 8.72, 348.88), 12, part)
	Meshes.place("CycleRack", parent, CFrame.new(-62, 0.22, 349))
	local function poster(
		name: string,
		x: number,
		z: number,
		heading: string,
		body: string,
		color: Color3
	)
		local stand = Meshes.place("PosterStand", parent, CFrame.new(x, 0.22, z))
		stand.Name = name
		local board = part(
			name .. "Print",
			Vector3.new(5.65, 6.05, 0.025),
			CFrame.new(x, 5.62, z - 0.3),
			color,
			nil,
			false
		)
		board.Parent = stand
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.CanvasSize, gui.LightInfluence, gui.Parent =
			Enum.NormalId.Front, Vector2.new(400, 440), 0.4, board
		local stripe = Instance.new("Frame")
		stripe.Size, stripe.Position, stripe.BackgroundColor3, stripe.BorderSizePixel, stripe.Parent =
			UDim2.new(0, 6, 1, -36), UDim2.fromOffset(18, 18), Color3.fromRGB(231, 195, 123), 0, gui
		local function text(value: string, y: number, height: number, size: number, bold: boolean)
			local label = Instance.new("TextLabel")
			label.Size, label.Position, label.BackgroundTransparency =
				UDim2.new(1, -64, 0, height), UDim2.fromOffset(42, y), 1
			label.Font, label.TextSize, label.TextColor3 =
				if bold then Enum.Font.GothamBold else Enum.Font.GothamMedium,
				size,
				Color3.fromRGB(243, 235, 213)
			label.TextXAlignment, label.TextYAlignment, label.TextWrapped =
				Enum.TextXAlignment.Left, Enum.TextYAlignment.Top, true
			label.Text, label.Parent = value, gui
		end
		text(L10n.source("Text.afa12d985a9b"), 26, 45, 16, false)
		text(heading, 96, 160, 42, true)
		text(body, 280, 140, 22, false)
	end
	poster(
		"StationCityGuide",
		-49,
		347,
		L10n.source("Text.e832acba37e6"),
		L10n.source("Text.ed9a5df21752"),
		Color3.fromRGB(49, 78, 79)
	)
	poster(
		"StationCityPoster",
		25,
		338,
		L10n.source("Text.40d8a520f371"),
		L10n.source("Text.3533e8670702"),
		Color3.fromRGB(111, 82, 65)
	)
end
return Arrival
