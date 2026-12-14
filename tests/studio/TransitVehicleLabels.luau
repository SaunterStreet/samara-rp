--!strict
-- Read-only Play inspection of an actual scheduled vehicle already out on a shift.
return function(model: Model): any
	local shared = game:GetService("ReplicatedStorage").Shared.world
	local id = model:GetAttribute("TransitLineId")
	assert(type(id) == "string", "Expected a live scheduled vehicle")
	local line = require(shared.CityRegistry).active().Transit.Lines[id]
	assert(line and model:GetAttribute("VehicleKind") == line.Kind, "Wrong scheduled vehicle kind")
	local title = require(shared.TransitLineRegistry).title(line)
	local driver, passengers = 0, 0
	for _, child in model:GetDescendants() do
		if child:IsA("ProximityPrompt") then
			if child.Name == "EnterServiceDriver" then
				assert(child.ObjectText == title, "Wrong driver prompt: " .. child.ObjectText)
				driver += 1
			elseif child.Name == "EnterServicePassenger" then
				assert(child.ObjectText == title, "Wrong passenger prompt: " .. child.ObjectText)
				passengers += 1
			end
		end
	end
	assert(driver == 1 and passengers >= 1, "Missing real seat prompts")
	local board = model.DestinationBoard
	assert(
		board.Massless and not board.CanCollide and not board.CanQuery and not board.CanTouch,
		"The destination board affects physics or raycasts"
	)
	local surface = board.LineDisplay
	assert(
		surface.Face == Enum.NormalId.Front and not surface.AlwaysOnTop,
		"Display must be mounted on the front surface"
	)
	assert(surface.Number.Text == "№" .. line.Number, "Wrong physical line number")
	assert(
		surface.From.Text == line.From and surface.To.Text == line.To,
		"Wrong physical line termini"
	)
	assert(
		board.CFrame.LookVector:Dot(model.Chassis.CFrame.LookVector) > 0.999,
		"Physical route board faces away from the street"
	)
	return { line = id, title = title, driver = driver, passengers = passengers }
end
