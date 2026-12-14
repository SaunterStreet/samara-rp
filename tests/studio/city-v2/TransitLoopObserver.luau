--!strict
-- Temporary passive Studio observer. It never drives, resets or repairs a vehicle.
local Observer = {}
function Observer.start(): any
	local run = game:GetService("RunService")
	assert(
		run:IsStudio() and run:IsServer() and run:IsRunning() and game.GameId == 0,
		"Isolated Play server only"
	)
	local Routes = require(game.ReplicatedStorage.Shared.world.TransitRoutes)
	local start = os.clock()
	local state: any = { Records = {}, Elapsed = 0, Done = false, Failed = false }
	local timer, connection = 0, nil
	connection = run.Heartbeat:Connect(function(dt)
		timer += dt
		if timer < 0.2 or state.Done then
			return
		end
		timer = 0
		state.Elapsed = os.clock() - start
		local fleet = workspace:FindFirstChild("CityV2")
		fleet = fleet and fleet:FindFirstChild("NPCTransit")
		if not fleet then
			return
		end
		local count, passed = 0, 0
		for _, model in fleet:GetChildren() do
			local kind = model:GetAttribute("VehicleKind")
			local root = model:FindFirstChild("Chassis")
			if model:GetAttribute("NPCTransit") ~= true or not root or not root:IsA("BasePart") then
				continue
			end
			count += 1
			local route = Routes.get(kind)
			local record = state.Records[model.Name]
			if not record then
				record = {
					Kind = kind,
					Distance = 0,
					Length = route.Length,
					Loops = 0,
					MaxError = 0,
					Stops = {},
					DwellCount = 0,
					Aborts = {},
					Backwards = 0,
					LastStatus = "",
				}
				state.Records[model.Name] = record
			end
			local projection = Routes.project(route, root.Position, record.Progress, 100)
			if projection then
				if record.Progress then
					local delta = Routes.delta(route, record.Progress, projection.Progress)
					if math.abs(delta) > 60 then
						record.InvalidJump = true
						state.Failed = true
					else
						record.Distance += delta
						if delta < -0.05 then
							record.Backwards -= delta
						end
					end
				end
				record.Progress = projection.Progress
				record.MaxError = math.max(record.MaxError, projection.Distance)
			end
			record.Loops = math.max(0, math.floor(record.Distance / route.Length))
			record.Position = { root.Position.X, root.Position.Y, root.Position.Z }
			record.Status = model:GetAttribute("TransitStatus")
			record.NextStop = model:GetAttribute("TransitNextStop")
			if record.Status == "Aborted" and record.LastStatus ~= "Aborted" then
				table.insert(record.Aborts, {
					At = state.Elapsed,
					Reason = model:GetAttribute("TransitAbortReason"),
					Position = record.Position,
				})
				state.Failed = true
			end
			if record.Status == "Dwell" and record.LastStatus ~= "Dwell" then
				local id = model:GetAttribute("TransitCurrentStop")
				if type(id) == "string" then
					record.Stops[id] = true
				end
				record.DwellCount += 1
			end
			record.LastStatus = record.Status
			local stopCount = 0
			for _ in record.Stops do
				stopCount += 1
			end
			record.UniqueStops = stopCount
			if
				record.Loops >= 2
				and stopCount == 11
				and #record.Aborts == 0
				and not record.InvalidJump
			then
				passed += 1
			end
		end
		state.FleetCount, state.PassedCount = count, passed
		if count == 8 and passed == 8 then
			state.Done = true
			(connection :: RBXScriptConnection):Disconnect()
		end
	end)
	function state.stop()
		if connection then
			connection:Disconnect()
		end
	end
	return state
end
return Observer
