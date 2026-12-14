--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)

-- Parked scenery only: anchored mesh instances and one simple body proxy.
-- No VehicleFactory, Seat, Humanoid, VectorForce, motor or driving connection.
local Meshes = require(script.Parent.MeshLibrary)
local Street = {}
local styles = {
	Sedan = {
		body = "VolnaBody",
		wheelbase = 8,
		track = 7.2,
		length = 14.2,
		width = 7.9,
		height = 4.3,
	},
	Hatch = {
		body = "ParkedHatchBody",
		wheelbase = 7,
		track = 7.1,
		length = 12,
		width = 7.6,
		height = 3.8,
	},
	Van = {
		body = "ParkedVanBody",
		wheelbase = 9.2,
		track = 7.5,
		length = 14,
		width = 8,
		height = 5.6,
	},
	Bus = {
		body = "ParkedBusBody",
		wheelbase = 20,
		track = 9.2,
		length = 31.2,
		width = 9.5,
		height = 7.2,
	},
}
function Street.create(parent: Model, map: any)
	Meshes.prepareAll({
		"VolnaBody",
		"CarWheel",
		"ParkedHatchBody",
		"ParkedVanBody",
		"ParkedBusBody",
		"DeliveryMopedBody",
		"MopedWheel",
	})
	local folder = Instance.new("Model")
	folder.Name, folder.Parent = "ParkedStreetVehicles", parent
	local function parked(
		kind: string,
		name: string,
		x: number,
		z: number,
		yaw: number,
		color: Color3,
		taxi: boolean?
	)
		local style = styles[kind]
		local frame = CFrame.new(x, 2.9, z) * CFrame.Angles(0, math.rad(yaw), 0)
		local model = Meshes.place(style.body, folder, frame)
		model.Name = name
		model:SetAttribute("SceneryOnly", true)
		Meshes.tint(model, "VehiclePaint", color)
		for _, side in { -1, 1 } do
			for _, axle in { -1, 1 } do
				Meshes.place(
					"CarWheel",
					model,
					frame * CFrame.new(side * style.track / 2, -1.15, axle * style.wheelbase / 2)
				)
			end
		end
		local proxy = Instance.new("Part")
		proxy.Name, proxy.Anchored, proxy.Transparency = "ParkedBodyProxy", true, 1
		proxy.Size = Vector3.new(style.width, style.height, style.length)
		proxy.CFrame = frame * CFrame.new(0, style.height / 2 - 0.9, 0)
		proxy.CanTouch, proxy.Parent = false, model
		proxy:SetAttribute("CollisionProxy", true)
		if taxi then
			local lamp = Instance.new("Part")
			lamp.Name, lamp.Anchored, lamp.CanCollide, lamp.CanQuery, lamp.CanTouch =
				"TaxiRoofLamp", true, false, false, false
			lamp.Size, lamp.CFrame =
				Vector3.new(1.7, 0.35, 0.65), frame * CFrame.new(0, 3.596, -0.5)
			lamp.Color, lamp.Material, lamp.Parent =
				Color3.fromRGB(231, 187, 81), Enum.Material.SmoothPlastic, model
		end
		return model
	end
	local cream, blue, wine, gray =
		Color3.fromRGB(206, 202, 182),
		Color3.fromRGB(60, 85, 104),
		Color3.fromRGB(118, 65, 62),
		Color3.fromRGB(112, 121, 120)
	parked("Sedan", "StationTaxiWest", 136, 415, 0, cream, true)
	parked("Sedan", "StationTaxiEast", 180, 415, 0, cream, true)
	local bus = parked("Bus", "StationUrbanBus", 104, 323, 0, Color3.fromRGB(95, 130, 120))
	local display = Instance.new("Part")
	display.Name, display.Size, display.CFrame =
		"BusRouteDisplay", Vector3.new(8.5, 0.6, 0.04), CFrame.new(104, 8.2, 307.41)
	display.Anchored, display.CanCollide, display.CanQuery, display.CanTouch =
		true, false, false, false
	display.Color, display.Parent = Color3.fromRGB(25, 35, 36), bus
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.CanvasSize, gui.Parent = Enum.NormalId.Front, Vector2.new(680, 55), display
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency, label.Font =
		UDim2.fromScale(1, 1), 1, Enum.Font.GothamBold
	label.Text, label.TextColor3, label.TextScaled, label.Parent =
		L10n.source("Text.d92d6f00fa9b"), Color3.fromRGB(224, 188, 92), true, gui
	parked("Hatch", "MallHatch", 306, 59, 0, wine)
	parked("Sedan", "MallSedan", 319, 59, 0, blue)
	parked("Van", "MallDeliveryVan", 386, 59, 0, cream)
	parked("Hatch", "DistrictHatch", -382, 126, 0, gray)
	local placed = 0
	for index, court in map.Courtyards do
		if court.Kind == "Play" and court.W > 100 and court.D > 55 and index % 2 == 0 then
			parked(
				if placed % 2 == 0 then "Hatch" else "Sedan",
				"CourtCar_" .. court.Name,
				court.X + court.W * 0.24,
				court.Z + court.D * 0.25,
				0,
				if placed % 2 == 0 then cream else blue
			)
			placed += 1
		end
	end
	local scooterFrame = CFrame.new(-69, 2.02, 253) * CFrame.Angles(0, math.rad(90), 0)
	local scooter = Meshes.place("DeliveryMopedBody", folder, scooterFrame)
	scooter.Name = "ParkedCityScooter"
	scooter:SetAttribute("SceneryOnly", true)
	for _, axle in { -1, 1 } do
		Meshes.place("MopedWheel", scooter, scooterFrame * CFrame.new(0, -0.95, axle * 2))
	end
	folder:SetAttribute("CourtCars", placed)
end
return Street
