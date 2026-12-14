--!strict
-- Cosmetics and driver intentions only; no forces, mass or physics tuning.
local Equipment = {}
function Equipment.attach(record: any)
	local car = record.car
	local model, root = car.model, car.chassis
	local bike = model:GetAttribute("VehicleKernel") == "DeliveryBikeV1"
	local lamps = {}
	local shell: Model? = nil
	for _, child in model:GetChildren() do
		if child:IsA("Model") and not child:GetAttribute("VehicleVisualRole") then
			shell = child
			break
		end
	end
	local layouts: { [string]: any } = {
		VolnaClassicBody = {
			Head = { "Visual_65" },
			Brake = { "Visual_68" },
			Left = { "Visual_66", "Visual_69" },
			Right = { "Visual_71", "Visual_70" },
		},
		VolnaSedanBody = { Brake = { "Visual_14" } },
		YantarHatchBody = { Brake = { "Visual_2" } },
		TaigaSUVBody = { Head = { "Visual_24" }, Brake = { "Visual_27" } },
		TerekCrossoverBody = { Head = { "Visual_24" }, Brake = { "Visual_27" } },
		KurganVanBody = { Head = { "Visual_7" }, Brake = { "Visual_8" } },
		DeliveryMopedBody = { Head = { "Visual_11" }, Brake = { "Visual_193" } },
	}
	local colors = {
		Head = Color3.fromRGB(255, 242, 204),
		Brake = Color3.fromRGB(255, 54, 73),
		Left = Color3.fromRGB(255, 177, 44),
		Right = Color3.fromRGB(255, 177, 44),
	}
	local used: { [BasePart]: boolean } = {}
	local function register(p: BasePart, role: string)
		used[p] = true
		p:SetAttribute("VehicleLampRole", role)
		p:SetAttribute("CreatorPaint", nil)
		local light: SpotLight? = nil
		if role == "Head" then
			-- The emitter follows the chassis heading even if a donor lamp mesh
			-- has its local axes rotated. No duplicate luminous plane is added.
			local a = Instance.new("Attachment")
			a.Name, a.Position, a.Parent =
				"HeadEmitter", root.CFrame:PointToObjectSpace(p.Position), root
			light = Instance.new("SpotLight")
			light.Face, light.Angle, light.Range, light.Brightness, light.Shadows =
				Enum.NormalId.Front, 75, 60, 3, false
			light.Color, light.Enabled, light.Parent = colors.Head, false, a
		end
		table.insert(
			lamps,
			{ Part = p, Color = colors[role], Light = light, Kind = "Equipment" .. role }
		)
	end
	local layout = shell and layouts[shell.Name] or {}
	for role, names in layout do
		for _, name in names do
			local p = shell and shell:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				register(p, role)
			end
		end
	end
	local low, high = Vector3.new(-3, 0, -6), Vector3.new(3, 0, 6)
	if shell then
		low, high =
			Vector3.new(math.huge, math.huge, math.huge),
			Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, p in shell:GetDescendants() do
			if not p:IsA("BasePart") then
				continue
			end
			if p.Material == Enum.Material.Neon and not used[p] then
				p.Material = Enum.Material.SmoothPlastic
			end
			for _, x in { -1, 1 } do
				for _, y in { -1, 1 } do
					for _, z in { -1, 1 } do
						local v = root.CFrame:PointToObjectSpace(
							p.CFrame:PointToWorldSpace(p.Size * Vector3.new(x, y, z) / 2)
						)
						low = Vector3.new(
							math.min(low.X, v.X),
							math.min(low.Y, v.Y),
							math.min(low.Z, v.Z)
						)
						high = Vector3.new(
							math.max(high.X, v.X),
							math.max(high.Y, v.Y),
							math.max(high.Z, v.Z)
						)
					end
				end
			end
		end
	end
	model:SetAttribute("VisualEnvelopeWidth", high.X - low.X)
	model:SetAttribute("VisualEnvelopeLength", high.Z - low.Z)
	local function lens(role: string, position: Vector3)
		local p = Instance.new("Part")
		p.Name, p.Shape = "EquipmentLens" .. role, Enum.PartType.Ball
		p.Size = if bike then Vector3.new(0.16, 0.16, 0.12) else Vector3.new(0.42, 0.22, 0.12)
		p.CFrame = root.CFrame * CFrame.new(position)
		p.Massless, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow =
			true, false, false, false, false
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1, w.Parent = root, p, p
		if bike and (role == "Left" or role == "Right") then
			local a = Vector3.new(0, if position.Z > 0 then 0.72 else 1.1, position.Z)
			local stem = Instance.new("Part")
			stem.Name, stem.Size =
				"IndicatorStem", Vector3.new(0.065, 0.065, (position - a).Magnitude)
			stem.CFrame = root.CFrame * CFrame.lookAt((a + position) / 2, position)
			stem.Color = Color3.fromRGB(44, 50, 55)
			stem.Massless, stem.CanCollide, stem.CanTouch, stem.CanQuery = true, false, false, false
			stem.Parent = model
			local joint = Instance.new("WeldConstraint")
			joint.Part0, joint.Part1, joint.Parent = root, stem, stem
		end
		register(p, role)
	end
	local width = if bike then 0.42 else math.min(2.65, (high.X - low.X) * 0.33)
	local front = if bike then -2.2 else low.Z + 0.2
	local rear = if bike then 3.3 else high.Z - 0.12
	for _, side in { -1, 1 } do
		if not layout.Head then
			lens("Head", Vector3.new(side * width, if bike then 2.15 else 0.65, front))
		end
		if not layout.Brake then
			lens("Brake", Vector3.new(side * width, if bike then 0.72 else 0.8, rear))
		end
		local role = if side < 0 then "Left" else "Right"
		if not layout[role] then
			for _, z in { front + 0.08, rear - 0.08 } do
				lens(
					role,
					Vector3.new(
						side * (width + (if bike then 0.05 else 0.45)),
						if bike then 1.1 else 0.65,
						z
					)
				)
			end
		end
	end
	record.equipment = {
		Lamps = lamps,

		Signal = 0,
		Lights = false,
		Belt = false,
		Next = {},
	}
	model:SetAttribute("LightsOn", false)
	model:SetAttribute("BeltOn", false)
	model:SetAttribute("BeltRequired", not bike)
	model:SetAttribute("TurnSignal", 0)
	model:SetAttribute("BrakeOn", false)
	model:SetAttribute("IndicatorLit", false)
end
function Equipment.driverChanged(record: any)
	local e = record.equipment
	if not e then
		return
	end
	e.Belt, e.Signal = false, 0
	record.car.model:SetAttribute("BeltOn", false)
	record.car.model:SetAttribute("TurnSignal", 0)
end
function Equipment.handle(record: any, action: string, now: number): boolean
	local e = record.equipment
	if not e or now < (e.Next[action] or 0) then
		return false
	end
	if action == "Horn" then
		e.Next.Horn = now + 1.8
		local model = record.car.model
		model:SetAttribute(
			if model:GetAttribute("VehicleKind") == "Tram" then "TramBellAt" else "HornAt",
			workspace:GetServerTimeNow()
		)
		return true
	elseif action == "Lights" then
		e.Lights = not e.Lights
	elseif action == "Belt" then
		e.Belt = not e.Belt
	elseif action == "SignalLeft" or action == "SignalRight" then
		local side = if action == "SignalLeft" then -1 else 1
		e.Signal = if e.Signal == side then 0 else side
		e.SignalAt, e.Heading, e.Turned = now, record.car.chassis.CFrame.LookVector, false
	else
		return false
	end
	e.Next[action] = now + 0.15
	local m = record.car.model
	m:SetAttribute("LightsOn", e.Lights)
	m:SetAttribute("BeltOn", e.Belt)
	m:SetAttribute("TurnSignal", e.Signal)
	return true
end
function Equipment.tick(record: any, now: number)
	local e = record.equipment
	if not e then
		return
	end
	local root, model = record.car.chassis, record.car.model
	if e.Signal ~= 0 then
		if e.Heading and e.Heading:Dot(root.CFrame.LookVector) < 0.82 then
			e.Turned = true
		end
		if
			now - (e.SignalAt or now) > 30
			or (e.Turned and math.abs(record.steer) < 0.1 and now - (e.SignalAt or now) > 1)
		then
			e.Signal = 0
			model:SetAttribute("TurnSignal", 0)
		end
	end
	local blink = e.Signal ~= 0 and math.floor(now * 2.5) % 2 == 0
	local forward = root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
	local brake = record.car.seat.Occupant ~= nil and record.throttle * forward < -0.3
	if model:GetAttribute("BrakeOn") ~= brake then
		model:SetAttribute("BrakeOn", brake)
	end
	if model:GetAttribute("IndicatorLit") ~= blink then
		model:SetAttribute("IndicatorLit", blink)
	end
	for _, row in e.Lamps do
		local lit = if row.Kind == "EquipmentHead"
			then e.Lights
			elseif row.Kind == "EquipmentBrake" then brake
			else blink
				and (
					(row.Kind == "EquipmentLeft" and e.Signal == -1)
					or (row.Kind == "EquipmentRight" and e.Signal == 1)
				)
		if row.On == lit then
			continue
		end
		row.On = lit
		row.Part.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		row.Part.Color = if lit then row.Color else row.Color:Lerp(Color3.new(0, 0, 0), 0.65)
		if row.Light then
			row.Light.Enabled = lit
		end
	end
end
return Equipment
