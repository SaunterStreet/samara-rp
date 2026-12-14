--!strict

local L10n = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("localization")
		:WaitForChild("Text")
)
-- Authored civic props. Mesh shells reuse our uploaded assets; no EditableMesh/Image APIs.
local Catalog = require(script.Parent.Parent.game.PhoneCatalog)
local Scenes = {}
function Scenes.create(city: any, arrivalOnly: boolean?): any
	local root = Instance.new("Model")
	root.Name = "CivicScenes"
	root.Parent = city.model
	local function model(name: string): Model
		local m = Instance.new("Model")
		m.Name = name
		m.Parent = root
		return m
	end
	local function p(
		parent: Instance,
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		shape: Enum.PartType?
	): Part
		local v = Instance.new("Part")
		v.Name, v.Size, v.CFrame, v.Color = name, size, cf, color
		v.Shape = shape or Enum.PartType.Block
		v.Anchored, v.CanCollide, v.CanTouch, v.CanQuery = true, false, false, false
		v.Material = Enum.Material.SmoothPlastic
		v.TopSurface, v.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		v.Parent = parent
		return v
	end
	local blue, navy, paper, sun =
		Color3.fromHex("2F6BFF"),
		Color3.fromHex("172B57"),
		Color3.fromHex("FFFCF3"),
		Color3.fromHex("FFC23D")
	local function text(part: BasePart, value: string): TextLabel
		local g = Instance.new("SurfaceGui")
		g.Face, g.SizingMode, g.PixelsPerStud =
			Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 70
		g.Parent = part
		local l = Instance.new("TextLabel")
		l.Size, l.BackgroundTransparency, l.Text = UDim2.fromScale(1, 1), 1, value
		l.TextColor3, l.TextScaled, l.FontFace =
			paper,
			true,
			Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold)
		l.Parent = g
		return l
	end
	local function prompt(
		part: BasePart,
		name: string,
		action: string,
		object: string
	): ProximityPrompt
		local v = Instance.new("ProximityPrompt")
		v.Name, v.ActionText, v.ObjectText = name, action, object
		v.KeyboardKeyCode, v.RequiresLineOfSight, v.MaxActivationDistance =
			Enum.KeyCode.F, false, 10
		v:SetAttribute(
			"MarkerIcon",
			if name == "PhoneShop" then "Phone" elseif name == "Passport" then "Book" else "Bank"
		)
		v:SetAttribute("MarkerTitle", object)
		v:SetAttribute("MarkerOffset", Vector3.new(-11, 13, 0))
		v.Parent = part
		return v
	end
	local function cabinet(parent: Instance, origin: Vector3, name: string): MeshPart
		local template = game.ServerStorage.UploadedMeshTemplates.UtilityCabinet.UtilityCabinet_2
		local body = template:Clone()
		body.Name = name
		body.Size = Vector3.new(2.2, 4.4, 1.2)
		body.CFrame = CFrame.new(origin + Vector3.new(0, 2.2, 0))
		body.TextureID = ""
		body.Color = blue
		body.CanCollide, body.CanTouch, body.CanQuery = false, false, false
		body.Parent = parent
		return body
	end
	local function createArrival()
		local library = require(script.Parent.MeshLibrary)
		local demo = library.place("DeliveryMopedBody", game.ReplicatedStorage, CFrame.identity)
		demo.Name = "CinematicMoped"
		for _, z in { -2.1, 2.1 } do
			library.place("MopedWheel", demo, CFrame.new(0, -0.6, z))
		end
		local platform = model("ArrivalPlatform")
		local welcome = model("WelcomeGuide")
		local at = Vector3.new(-10, 0, 347)
		p(welcome, "Body", Vector3.new(2, 2.4, 1), CFrame.new(at + Vector3.new(0, 3, 0)), blue)
		p(
			welcome,
			"Head",
			Vector3.new(1.3, 1.3, 1.3),
			CFrame.new(at + Vector3.new(0, 4.8, 0)),
			Color3.fromHex("F1C6A0"),
			Enum.PartType.Ball
		)
		for _, side in { -1, 1 } do
			p(
				welcome,
				"Leg",
				Vector3.new(0.7, 1.8, 0.8),
				CFrame.new(at + Vector3.new(side * 0.6, 0.9, 0)),
				navy
			)
		end
		local arm = p(
			welcome,
			"WavingArm",
			Vector3.new(0.6, 2, 0.7),
			CFrame.new(at + Vector3.new(1.6, 4.4, 0)) * CFrame.Angles(0, 0, -0.6),
			blue
		)
		game:GetService("TweenService")
			:Create(
				arm,
				TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ CFrame = arm.CFrame * CFrame.Angles(0, 0, 0.7) }
			)
			:Play()
		local greeting =
			p(welcome, "Greeting", Vector3.new(3.2, 0.8, 0.1), CFrame.new(-9, 3.4, 373), blue)
		text(greeting, L10n.source("Text.71bc4a567d2c"))
		p(platform, "Platform", Vector3.new(14, 1, 68), CFrame.new(-119, 0.5, 478), paper).CanCollide =
			true
		p(platform, "SafetyLine", Vector3.new(0.25, 0.05, 66), CFrame.new(-125, 1.04, 478), sun)
		for _, x in { -134, -130 } do
			p(
				platform,
				"Rail",
				Vector3.new(0.2, 0.15, 158),
				CFrame.new(x, 0.1, 505),
				Color3.fromHex("57616D")
			)
		end
		for z = 430, 575, 8 do
			p(
				platform,
				"Sleeper",
				Vector3.new(6, 0.15, 0.5),
				CFrame.new(-132, 0, z),
				Color3.fromHex("4A4037")
			)
		end
		text(
			p(platform, "PlatformSign", Vector3.new(8, 2, 0.2), CFrame.new(-114, 6, 488), blue),
			L10n.source("Text.8702e848bb2d")
		)
		return { Platform = Vector3.new(-3, 1, 345), Exit = Vector3.new(-119, 1, 352) }
	end
	if arrivalOnly then
		game.ServerStorage.CivicPhoneModels:Clone().Parent = game.ReplicatedStorage
		return createArrival()
	end
	local passport = model("PassportStudio")
	local pos = city.locations.Passport
	p(
		passport,
		"PhotoBackdrop",
		Vector3.new(7, 9, 0.35),
		CFrame.new(pos + Vector3.new(0, 4.5, 6)),
		Color3.fromHex("D9E8FF")
	)
	p(
		passport,
		"BackdropRail",
		Vector3.new(7.4, 0.25, 0.6),
		CFrame.new(pos + Vector3.new(0, 9.1, 6)),
		blue
	)
	for _, x in { -3.5, 3.5 } do
		p(
			passport,
			"BackdropLeg",
			Vector3.new(0.25, 9, 0.4),
			CFrame.new(pos + Vector3.new(x, 4.5, 6)),
			blue
		)
	end
	local camera = pos + Vector3.new(-5, 4, -1)
	p(passport, "CameraBody", Vector3.new(1.5, 1, 1), CFrame.new(camera), navy)
	p(
		passport,
		"CameraLens",
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(camera + Vector3.new(0, 0, -0.7)),
		blue,
		Enum.PartType.Ball
	)
	p(
		passport,
		"Tripod",
		Vector3.new(0.18, 3.6, 0.18),
		CFrame.new(camera - Vector3.new(0, 2, 0)),
		navy
	)
	for _, x in { -1, 1 } do
		p(
			passport,
			"TripodFoot",
			Vector3.new(0.15, 0.15, 2),
			CFrame.new(camera + Vector3.new(x * 0.6, -3.7, 0)) * CFrame.Angles(0, x * 0.5, 0),
			navy
		)
	end
	local passportBody = cabinet(passport, pos, "PassportConsole")
	text(
		p(
			passport,
			"PassportScreen",
			Vector3.new(1.65, 1.3, 0.08),
			CFrame.new(pos + Vector3.new(0, 3, -0.66)),
			navy
		),
		L10n.source("Text.30fe568f0c8d")
	)
	city.prompts.Passport.Enabled = false
	city.prompts.Passport = prompt(
		passportBody,
		"Passport",
		L10n.source("Text.635e8ed32441"),
		L10n.source("Text.687b7210111e")
	)
	local bank = model("BankService")
	local bp = city.locations.Bank
	local bankBody = cabinet(bank, bp, "QueueTerminal")
	text(
		p(
			bank,
			"QueueScreen",
			Vector3.new(1.7, 1.5, 0.1),
			CFrame.new(bp + Vector3.new(0, 3, -0.66)),
			navy
		),
		L10n.source("Text.1b3274949eff")
	)
	p(
		bank,
		"TicketSlot",
		Vector3.new(1.2, 0.1, 0.08),
		CFrame.new(bp + Vector3.new(0, 1.8, -0.66)),
		navy
	)
	city.prompts.Bank.Enabled = false
	city.prompts.Bank =
		prompt(bankBody, "Bank", L10n.source("Text.79609dcd03a9"), L10n.source("Text.dee7345cd41d"))
	local operatorPos = Vector3.new(-34, 1, 133)
	local operatorFrame = CFrame.new(operatorPos) * CFrame.Angles(0, math.pi / 2, 0)
	local counterBody =
		p(bank, "Counter", Vector3.new(9, 1.8, 3), operatorFrame * CFrame.new(0, 0.9, 0), paper)
	p(bank, "CounterTop", Vector3.new(9.5, 0.25, 3.4), operatorFrame * CFrame.new(0, 1.95, 0), blue)
	local npc = model("BankOperatorNPC")
	local npcFrame = operatorFrame * CFrame.new(0, 0, 2)
	p(npc, "Uniform", Vector3.new(2, 2.4, 0.9), npcFrame * CFrame.new(0, 2.7, 0), blue)
	p(
		npc,
		"Head",
		Vector3.new(1.2, 1.3, 1.2),
		npcFrame * CFrame.new(0, 4.55, 0),
		Color3.fromHex("F1C6A0"),
		Enum.PartType.Ball
	)
	p(
		npc,
		"Hair",
		Vector3.new(1.25, 0.5, 1.2),
		npcFrame * CFrame.new(0, 5.04, 0.05),
		navy,
		Enum.PartType.Ball
	)
	for _, side in { -1, 1 } do
		p(npc, "Arm", Vector3.new(0.55, 1.9, 0.6), npcFrame * CFrame.new(side * 1.2, 2.65, 0), blue)
		p(
			npc,
			"Eye",
			Vector3.new(0.1, 0.12, 0.08),
			npcFrame * CFrame.new(side * 0.25, 4.6, -0.57),
			navy,
			Enum.PartType.Ball
		)
	end
	counterBody.CanCollide = true
	local operatorPrompt = prompt(
		bank.CounterTop,
		"BankOperator",
		L10n.source("Text.94a29784bab5"),
		L10n.source("Text.2c833d2d48cf")
	)
	local board = text(
		p(
			bank,
			"QueueBoard",
			Vector3.new(8, 2, 0.18),
			CFrame.new(-25.5, 7, 125) * CFrame.Angles(0, math.pi / 2, 0),
			navy
		),
		L10n.source("Text.4c88a5de070f")
	)
	local atm = model("StreetATM")
	local ap = bp + Vector3.new(-11, 0, -14)
	local atmBody = cabinet(atm, ap, "ATMBody")
	text(
		p(
			atm,
			"ATMScreen",
			Vector3.new(1.7, 1.5, 0.1),
			CFrame.new(ap + Vector3.new(0, 3, -0.66)),
			navy
		),
		L10n.source("Text.2b8b6146963b")
	)
	p(
		atm,
		"CardSlot",
		Vector3.new(1.2, 0.12, 0.1),
		CFrame.new(ap + Vector3.new(0, 1.8, -0.67)),
		sun
	)
	local atmPrompt =
		prompt(atmBody, "ATM", L10n.source("Text.58b9e0d35192"), L10n.source("Text.04973c471dd5"))
	local shop = model("PhoneStoreDisplay")
	local sp = city.locations.PhoneShop + Vector3.new(0, 0, 17)
	city.locations.PhoneShop = sp
	p(shop, "DisplayBase", Vector3.new(13, 2.5, 3), CFrame.new(sp + Vector3.new(0, 1.25, 3)), paper)
	p(
		shop,
		"GlassShelf",
		Vector3.new(13.4, 0.18, 3.4),
		CFrame.new(sp + Vector3.new(0, 2.6, 3)),
		blue
	)
	local phoneModels = Instance.new("Folder")
	phoneModels.Name = "CivicPhoneModels"
	phoneModels.Parent = game.ReplicatedStorage
	for index, entry in Catalog do
		local handset = Instance.new("Model")
		handset.Name = entry.Id
		local shell =
			game.ServerStorage.UploadedMeshTemplates.UtilityCabinet.UtilityCabinet_2:Clone()
		shell.Name, shell.Size, shell.CFrame, shell.Color =
			"HandsetShell",
			Vector3.new(entry.Width, entry.Height, 0.22),
			CFrame.identity,
			Color3.fromHex(entry.Color)
		shell.TextureID = ""
		shell.CanCollide, shell.CanQuery, shell.CanTouch = false, false, false
		shell.Parent = handset
		local color = Color3.fromHex(entry.Color)
		local radius = if entry.Id == "YouPhone"
			then 0.08
			elseif entry.Id == "GukolPixi" then 0.2
			else 0.15
		p(
			handset,
			"RoundedCaseCore",
			Vector3.new(entry.Width - radius * 2, entry.Height, 0.24),
			CFrame.new(0, 0, 0.015),
			color
		)
		p(
			handset,
			"RoundedCaseBridge",
			Vector3.new(entry.Width, entry.Height - radius * 2, 0.235),
			CFrame.new(0, 0, 0.015),
			color
		)
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				p(
					handset,
					"RoundedCorner",
					Vector3.new(radius * 2, radius * 2, 0.235),
					CFrame.new(
						sx * (entry.Width / 2 - radius),
						sy * (entry.Height / 2 - radius),
						0.015
					),
					color,
					Enum.PartType.Ball
				)
			end
		end
		p(
			handset,
			"Screen",
			Vector3.new(entry.Width - 0.13, entry.Height - 0.18, 0.04),
			CFrame.new(0, 0, -0.13),
			navy
		)
		p(
			handset,
			"DisplayGlow",
			Vector3.new(entry.Width - 0.23, entry.Height - 0.62, 0.03),
			CFrame.new(0, -0.05, -0.16),
			Color3.fromHex(entry.Color)
		)
		p(
			handset,
			"Earpiece",
			Vector3.new(0.4, 0.05, 0.03),
			CFrame.new(0, entry.Height / 2 - 0.16, -0.18),
			navy
		)
		p(
			handset,
			"SideButton",
			Vector3.new(0.05, 0.4, 0.08),
			CFrame.new(entry.Width / 2 + 0.02, 0.2, 0),
			sun
		)
		if entry.Id == "YouPhone" then
			p(
				handset,
				"Moon",
				Vector3.new(0.44, 0.44, 0.025),
				CFrame.new(0.2, 0.45, -0.185),
				paper,
				Enum.PartType.Ball
			)
			for i = 1, 3 do
				p(
					handset,
					"Star",
					Vector3.new(0.065, 0.065, 0.025),
					CFrame.new(-0.35 + (i % 2) * 0.5, 0.8 - i * 0.45, -0.19),
					sun,
					Enum.PartType.Ball
				)
			end
		elseif entry.Id == "Onsong" then
			for i = 1, 3 do
				p(
					handset,
					"Wave",
					Vector3.new(entry.Width - 0.35, 0.055, 0.025),
					CFrame.new(0, 0.5 - i * 0.4, -0.19) * CFrame.Angles(0, 0, 0.12),
					paper
				)
			end
		else
			p(
				handset,
				"Sun",
				Vector3.new(0.55, 0.55, 0.025),
				CFrame.new(0.12, 0.3, -0.185),
				sun,
				Enum.PartType.Ball
			)
		end
		for n = 1, entry.Cameras do
			p(
				handset,
				"CameraLens",
				Vector3.new(0.25, 0.25, 0.12),
				CFrame.new(-entry.Width / 2 + 0.23 + (n - 1) * 0.34, entry.Height / 2 - 0.26, 0.16),
				navy,
				Enum.PartType.Ball
			)
		end
		if entry.Id == "GukolPixi" then
			p(
				handset,
				"CameraBar",
				Vector3.new(entry.Width - 0.08, 0.4, 0.09),
				CFrame.new(0, entry.Height / 2 - 0.28, 0.13),
				navy
			)
		end
		handset.WorldPivot = CFrame.identity
		handset:ScaleTo(0.32)
		handset.Parent = phoneModels
		local display = handset:Clone()
		display.Name = "Display_" .. entry.Id
		display:PivotTo(
			CFrame.new(sp + Vector3.new((index - 2) * 4, 2.85 + entry.Height * 0.32 / 2, 3))
				* CFrame.Angles(-0.2, 0, 0)
		)
		display.Parent = shop
		p(
			shop,
			"Stand",
			Vector3.new(1.9, 0.18, 1.5),
			CFrame.new(sp + Vector3.new((index - 2) * 4, 2.8, 3)),
			navy
		)
		text(
			p(
				shop,
				entry.Id .. "Label",
				Vector3.new(3.6, 0.65, 0.08),
				CFrame.new(sp + Vector3.new((index - 2) * 4, 1.8, 1.4)),
				navy
			),
			entry.Name .. " · " .. tostring(entry.Price) .. " ₽"
		)
	end
	local shopBody =
		p(shop, "DisplayInteraction", Vector3.new(0.1, 0.1, 0.1), CFrame.new(sp), paper)
	shopBody.Transparency = 1
	city.prompts.PhoneShop.Enabled = false
	city.prompts.PhoneShop = prompt(
		shopBody,
		"PhoneShop",
		L10n.source("Text.49bd748fb0cf"),
		L10n.source("Text.8c58c2ad6a4c")
	)
	local arrival = createArrival()
	require(script.Parent.CreatorWorld).services(root)
	return {
		Root = root,
		Photo = pos + Vector3.new(0, 0, 4),
		Operator = operatorPos + Vector3.new(-5, 0, 0),
		OperatorPrompt = operatorPrompt,
		ATM = ap,
		ATMPrompt = atmPrompt,
		Board = board,
		Platform = arrival.Platform,
		Exit = arrival.Exit,
	}
end
return Scenes
