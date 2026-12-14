--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Original architecture and existing authored bodies; static displays have no vehicle controllers.
local Meshes = require(script.Parent.MeshLibrary)
local Catalog = require(script.Parent.Parent.game.VehicleCatalog)
local Config = require(script.Parent.Parent.game.DealerConfig)
local Scene = {}
function Scene.create(city: Model): any
	local model = Instance.new("Model")
	model.Name, model.Parent = "DealerShowroom", city
	local function part(
		name: string,
		size: Vector3,
		pose: CFrame,
		color: Color3,
		collide: boolean?
	): Part
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame, p.Color = name, size, pose, color
		p.Anchored, p.CanTouch, p.CanCollide, p.CanQuery =
			true, false, collide ~= false, collide ~= false
		p.Material, p.Parent = Enum.Material.SmoothPlastic, model
		return p
	end
	local blue, navy, ivory, sun =
		Color3.fromRGB(47, 107, 255),
		Color3.fromRGB(23, 43, 87),
		Color3.fromRGB(246, 241, 223),
		Color3.fromRGB(255, 194, 61)
	local function label(p: BasePart, text: string, size: number?)
		local g = Instance.new("SurfaceGui")
		g.Face, g.CanvasSize, g.Parent = Enum.NormalId.Front, Vector2.new(600, 160), p
		local t = Instance.new("TextLabel")
		t.Size, t.BackgroundTransparency, t.Text, t.TextColor3 =
			UDim2.fromScale(1, 1), 1, text, ivory
		t.FontFace, t.TextSize, t.TextWrapped, t.Parent =
			Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold),
			size or 45,
			true,
			g
	end
	-- Extend only this existing parcel; front entry and the original personal parking stay in place.
	part("Floor", Vector3.new(90, 0.3, 78), CFrame.new(195, 0.15, 151), ivory).Material =
		Enum.Material.Marble
	for _, x in { 150, 240 } do
		local w = part(
			"GlassWall",
			Vector3.new(0.3, 14, 78),
			CFrame.new(x, 7.3, 151),
			Color3.fromRGB(180, 215, 230)
		)
		w.Material, w.Transparency = Enum.Material.Glass, 0.72
	end
	part("BackWall", Vector3.new(90, 14, 0.3), CFrame.new(195, 7.3, 190), ivory)
	for _, x in { 169.5, 220.5 } do
		local w = part(
			"FrontGlazing",
			Vector3.new(39, 12, 0.3),
			CFrame.new(x, 6.3, 112),
			Color3.fromRGB(180, 215, 230)
		)
		w.Material, w.Transparency = Enum.Material.Glass, 0.72
	end
	part("Roof", Vector3.new(92, 0.45, 80), CFrame.new(195, 14.7, 151), navy)
	local fascia = part("Fascia", Vector3.new(90, 2.4, 0.5), CFrame.new(195, 13.2, 111.7), blue)
	label(fascia, L10n.source("Text.d897a753ab53"))
	for _, x in { 151, 239 } do
		for _, z in { 113, 189 } do
			part("Column", Vector3.new(0.7, 14, 0.7), CFrame.new(x, 7, z), blue)
		end
	end
	part(
		"PersonalParkingTurningAisle",
		Vector3.new(140, 0.16, 20),
		CFrame.new(195, 0.12, 52),
		Color3.fromRGB(86, 91, 94)
	).Material =
		Enum.Material.Asphalt
	local displays = Instance.new("Folder")
	displays.Name, displays.Parent = "Displays", model
	local positions, prompts = {}, {}
	for i, entry in Catalog.list() do
		local x = 163 + ((i - 1) % 5) * 16
		local z = if i <= 5 then 130 else 169
		part(
			"Podium",
			Vector3.new(12, 0.6, 19),
			CFrame.new(x, 0.55, z),
			Color3.fromRGB(210, 224, 243)
		).Material =
			Enum.Material.Marble
		local display = Instance.new("Model")
		display.Name, display.Parent = entry.Id, displays
		display.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		display:SetAttribute("CatalogId", entry.Id)
		display:SetAttribute("SceneryOnly", true)
		local pose = CFrame.new(x, 3.5, z) * CFrame.Angles(0, math.rad(-12), 0)
		Meshes.prepareAll({ entry.Asset, "CarWheel" })
		local shell = Meshes.place(entry.Asset, display, pose)
		Meshes.tint(shell, "VehiclePaint", entry.Paint)
		for _, side in { -1, 1 } do
			for _, axle in { -1, 1 } do
				Meshes.place("CarWheel", display, pose * CFrame.new(side * 3.6, -1.15, axle * 4))
			end
		end
		local proxy =
			part("DisplayBodyProxy", Vector3.new(8, 3.6, 14), pose * CFrame.new(0, 0.5, 0), navy)
		proxy.Transparency = 1
		proxy.Parent = display
		local stand = part(
			"CarInformation",
			Vector3.new(2.5, 1.5, 0.25),
			CFrame.new(x, 1.8, z - 11) * CFrame.Angles(math.rad(-12), 0, 0),
			blue
		)
		label(stand, entry.Name, 35)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name, prompt.ActionText, prompt.ObjectText =
			"DisplayCar", L10n.source("Text.d0d892022cc1"), entry.Name
		prompt.KeyboardKeyCode, prompt.RequiresLineOfSight, prompt.MaxActivationDistance =
			Enum.KeyCode.F, false, 12
		prompt.Parent = stand
		positions[entry.Id], prompts[entry.Id] = stand.Position, prompt
	end
	for _, z in { 121, 150, 180 } do
		local light =
			part("CeilingLight", Vector3.new(60, 0.1, 1), CFrame.new(195, 14.3, z), ivory, false)
		light.Material = Enum.Material.Neon
		local p = Instance.new("SurfaceLight")
		p.Face, p.Range, p.Brightness, p.Shadows, p.Parent =
			Enum.NormalId.Bottom, 24, 1.5, false, light
	end
	-- Fenced road surface, open pedestrian gate on the east; server bounds end any escape.
	local low, high = Config.TestMin, Config.TestMax
	part(
		"TestAsphalt",
		Vector3.new(high.X - low.X, 0.25, high.Y - low.Y),
		CFrame.new((low.X + high.X) / 2, 0.125, (low.Y + high.Y) / 2),
		Color3.fromRGB(86, 91, 94)
	).Material =
		Enum.Material.Asphalt
	for _, z in { low.Y, high.Y } do
		part(
			"TestFence",
			Vector3.new(high.X - low.X, 3, 0.4),
			CFrame.new((low.X + high.X) / 2, 1.6, z),
			navy
		)
	end
	part(
		"TestFence",
		Vector3.new(0.4, 3, high.Y - low.Y),
		CFrame.new(low.X, 1.6, (low.Y + high.Y) / 2),
		navy
	)
	for _, range in { { low.Y, 137 }, { 153, high.Y } } do
		part(
			"TestFence",
			Vector3.new(0.4, 3, range[2] - range[1]),
			CFrame.new(high.X, 1.6, (range[1] + range[2]) / 2),
			navy
		)
	end
	local sign = part("TestSign", Vector3.new(18, 3, 0.3), CFrame.new(105, 4, 99), blue, false)
	label(sign, L10n.source("Text.488c714dbc70"))
	for i, a in Config.Circuit do
		local b = Config.Circuit[i % #Config.Circuit + 1]
		local d = b - a
		part(
			"TestGuide",
			Vector3.new(0.2, 0.025, d.Magnitude),
			CFrame.lookAt(
				Vector3.new((a.X + b.X) / 2, 0.28, (a.Z + b.Z) / 2),
				Vector3.new(b.X, 0.28, b.Z)
			),
			sun,
			false
		)
	end
	-- Join existing lots at their edges; no coplanar paving laid over their surfaces.
	part(
		"FuelBridge",
		Vector3.new(15, 0.25, 7),
		CFrame.new(256.5, 0.125, 91.5),
		Color3.fromRGB(86, 91, 94)
	).Material =
		Enum.Material.Asphalt
	part(
		"FuelPaving",
		Vector3.new(38, 0.25, 28),
		CFrame.new(266, 0.125, 109),
		Color3.fromRGB(86, 91, 94)
	).Material =
		Enum.Material.Asphalt
	for _, z in { 99, 121 } do
		part("CanopySupport", Vector3.new(0.6, 10, 0.6), CFrame.new(283, 5, z), blue)
	end
	local roof = part("FuelCanopy", Vector3.new(34, 0.7, 26), CFrame.new(268, 10.5, 109), blue)
	local sign2 =
		part("FuelSign", Vector3.new(20, 2.3, 0.3), CFrame.new(268, 10, 95.7), blue, false)
	label(sign2, L10n.source("Text.5f5f9af4ee51"))
	local pump = Instance.new("Model")
	pump.Name, pump.Parent = "FuelPump", model
	local body = part(
		"PumpHousing",
		Vector3.new(3, 4.5, 2),
		CFrame.new(Config.FuelPump + Vector3.new(0, 1.25, 0)),
		ivory
	)
	body.Parent = pump
	local plinth = part("PumpPlinth", Vector3.new(5, 0.5, 4), CFrame.new(270, 0.5, 111), navy)
	plinth.Parent = pump
	local display =
		part("PumpDisplay", Vector3.new(2.6, 1.3, 0.15), CFrame.new(270, 3.6, 109.9), navy, false)
	display.Parent = pump
	label(
		display,
		tostring(require(script.Parent.Parent.game.EconomyConfig).FuelPricePerLitre)
			.. L10n.source("Text.cb7510c5178a"),
		45
	)
	local nozzle =
		part("Nozzle", Vector3.new(0.3, 0.9, 0.3), CFrame.new(268.3, 2.7, 111), sun, false)
	nozzle.Parent = pump
	local socket = Instance.new("Attachment")
	socket.Name, socket.Parent = "HoseSocket", nozzle
	local fuel = Instance.new("ProximityPrompt")
	fuel.Name, fuel.ActionText, fuel.ObjectText =
		"Fuel", L10n.source("Text.a8d321690bd9"), L10n.source("Text.b635a2feac2e")
	fuel.KeyboardKeyCode, fuel.MaxActivationDistance, fuel.RequiresLineOfSight =
		Enum.KeyCode.F, 22, false
	fuel.Parent = nozzle
	roof:SetAttribute("FuelStation", true)
	return {
		Displays = positions,
		Prompts = prompts,
		FuelPrompt = fuel,
		HoseSocket = socket,
		Model = model,
	}
end
return Scene
