--!strict

-- Edit-only engine check. Clones avoid stale require caches after source changes.
assert(not game:GetService("RunService"):IsRunning(), "Stop Play first")
local folder = Instance.new("Folder")
folder.Name = "HandlingMathCheck"
folder.Parent = game:GetService("ServerStorage")
game.ReplicatedStorage.Shared.vehicle.VehicleConfig:Clone().Parent = folder
game.ReplicatedStorage.Shared.vehicle.VehicleSteering:Clone().Parent = folder
local ok, result = pcall(function()
	local config = require(folder.VehicleConfig)
	local steering = require(folder.VehicleSteering)
	local rows = {}
	local previous = 46
	for kmh = 0, 150 do
		local speed = kmh / (config.MetersPerStud * 3.6)
		local angle = steering.limit(speed, config)
		assert(angle <= previous + 1e-9 and angle > 0, "Non-monotonic speed envelope")
		assert(math.abs(angle - steering.limit(-speed, config)) < 1e-10, "Reverse mismatch")
		previous = angle
	end
	for _, kmh in { 0, 5, 10, 20, 40, 60, 70, 100 } do
		local speed = kmh / (config.MetersPerStud * 3.6)
		local angle = steering.limit(speed, config)
		table.insert(rows, {
			kmh = kmh,
			central = angle,
			outer = steering.wheelAngle(angle, -1, config),
			inner = steering.wheelAngle(angle, 1, config),
		})
		for index = -10, 10 do
			local intent = index / 10
			local back =
				steering.intentForAngle(steering.angle(intent, speed, config), speed, config)
			assert(math.abs(back - intent) < 1e-9, "Angle/intent inverse mismatch")
		end
	end
	local response = {}
	for _, hz in { 30, 60, 120 } do
		local value = 0
		for _ = 1, hz do
			value = steering.response(value, 1, 20 / 1.008, 1 / hz, config)
		end
		table.insert(response, value)
	end
	assert(math.abs(response[1] - response[3]) < 1e-10, "Frame-rate response mismatch")
	assert(
		steering.angle(steering.response(0, 1, 60 / 1.008, 1 / 60, config), 60 / 1.008, config) > 0,
		"First physical step must respond"
	)
	return { rows = rows, frameRateResponse = response, checks = "passed" }
end)
folder:Destroy()
assert(ok, tostring(result))
return game:GetService("HttpService"):JSONEncode(result)
